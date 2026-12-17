"""Core URL/message heuristic analyzer and IOC defanging for FrostGuard."""

from datetime import datetime, timezone
import ipaddress
import re
from urllib.parse import urlparse

from rules import (
    BRAND_PATTERN,
    DISCLAIMER_TEXT,
    GIFT_CARD_LURE_PATTERN,
    GIFT_CARD_PATTERN,
    HYPHEN_DEAL_WORD_PATTERN,
    LEETSPEAK_TABLE,
    OFFICIAL_DOMAINS,
    RULE_DEFS,
    SUSPICIOUS_TLDS,
    URGENCY_PRESSURE_PATTERN,
    URL_SHORTENERS,
    VERDICT_TIPS,
    WINTER_SALE_LURE_PATTERN,
)

TRAILING_URL_PUNCTUATION = '.,!)]"'
HTTP_URL_PATTERN = re.compile(r"https?://[^\s]+", re.IGNORECASE)
BARE_URL_PATTERN = re.compile(
    r"(?<![/@\w.])(?:[a-z0-9-]+\.)+[a-z]{2,24}(?:/[^\s]*)?",
    re.IGNORECASE,
)


def matches_domain_suffix(hostname: str, candidates: tuple[str, ...]) -> bool:
    """Return True if hostname equals a candidate or is a subdomain of one."""
    return any(hostname == d or hostname.endswith("." + d) for d in candidates)


def _strip_trailing_punctuation(url: str) -> str:
    return url.rstrip(TRAILING_URL_PUNCTUATION)


def _parse_url(raw_url: str):
    # Prepend "//" only for parsing scheme-less bare domains so urlparse populates hostname.
    target = raw_url if "://" in raw_url else f"//{raw_url}"
    return urlparse(target)


def defang_url(raw_url: str) -> str:
    """Defang scheme and hostname dots so no clickable link reaches the client."""
    cleaned = _strip_trailing_punctuation(raw_url.strip())
    parsed = _parse_url(cleaned)
    hostname = parsed.hostname or ""

    result = re.sub(r"^https://", "hxxps://", cleaned, flags=re.IGNORECASE)
    result = re.sub(r"^http://", "hxxp://", result, flags=re.IGNORECASE)

    if hostname and "." in hostname:
        defanged_host = hostname.replace(".", "[.]")
        result = result.replace(hostname, defanged_host, 1)

    return result


def extract_urls(text: str, input_type: str = "auto") -> tuple[list[str], str]:
    """Extract normalized URL candidates and infer whether input is url or message."""
    stripped = text.strip()
    is_single_token = not re.search(r"\s", stripped)

    if input_type == "url" or (
        input_type == "auto"
        and is_single_token
        and ("://" in stripped or "." in stripped)
    ):
        cleaned = _strip_trailing_punctuation(stripped)
        return ([cleaned] if cleaned else []), "url"

    found: list[str] = []
    seen: set[str] = set()
    occupied_spans: list[tuple[int, int]] = []

    for match in HTTP_URL_PATTERN.finditer(stripped):
        occupied_spans.append(match.span())
        candidate = _strip_trailing_punctuation(match.group(0))
        if candidate and candidate not in seen:
            seen.add(candidate)
            found.append(candidate)

    for match in BARE_URL_PATTERN.finditer(stripped):
        start, end = match.span()
        if any(s <= start and end <= e for s, e in occupied_spans):
            continue
        candidate = _strip_trailing_punctuation(match.group(0))
        if candidate and candidate not in seen:
            seen.add(candidate)
            found.append(candidate)

    return found, "message"


def _make_flag(rule_id: str) -> dict[str, object]:
    spec = RULE_DEFS[rule_id]
    return {
        "id": rule_id,
        "label": spec["label"],
        "severity": spec["severity"],
        "points": spec["points"],
    }


def _evaluate_url(raw_url: str) -> tuple[list[str], str]:
    """Return triggered URL rule IDs and a normalized text slice for keyword matching."""
    parsed = _parse_url(raw_url)
    hostname = (parsed.hostname or "").lower().rstrip(".")
    flag_ids: list[str] = []

    if parsed.scheme.lower() == "http":
        flag_ids.append("insecure_http")

    if hostname:
        host_for_ip = hostname.strip("[]")
        is_ip = False
        try:
            ipaddress.ip_address(host_for_ip)
            is_ip = True
        except ValueError:
            is_ip = False

        if is_ip:
            flag_ids.append("ip_address_host")

        labels = [lbl for lbl in hostname.split(".") if lbl]
        if any(lbl.startswith("xn--") for lbl in labels):
            flag_ids.append("punycode_homograph")

        non_www_labels = labels[1:] if labels and labels[0] == "www" else labels
        # Without a public-suffix list (e.g. .co.uk vs .com), treat >5 non-www host labels as deep subdomain obfuscation.
        if parsed.username is not None or len(non_www_labels) > 5:
            flag_ids.append("at_or_deep_subdomain")

        is_official = matches_domain_suffix(hostname, OFFICIAL_DOMAINS)

        if not is_official:
            normalized_host = hostname.translate(LEETSPEAK_TABLE)
            host_tokens = re.sub(r"[-._]+", " ", normalized_host)
            if BRAND_PATTERN.search(host_tokens):
                flag_ids.append("brand_spoof")

            if "-" in hostname and HYPHEN_DEAL_WORD_PATTERN.search(
                re.sub(r"[-._]+", " ", hostname)
            ):
                flag_ids.append("hyphenated_deal_domain")

        if matches_domain_suffix(hostname, URL_SHORTENERS):
            flag_ids.append("url_shortener")

        if not is_ip and matches_domain_suffix(hostname, SUSPICIOUS_TLDS):
            flag_ids.append("suspicious_tld")

    url_text = re.sub(
        r"[-_/]+",
        " ",
        f"{hostname} {parsed.path or ''} {parsed.query or ''}",
    )
    return flag_ids, url_text


def _evaluate_keywords(text_for_keywords: str) -> list[str]:
    flag_ids: list[str] = []

    if GIFT_CARD_PATTERN.search(text_for_keywords) and GIFT_CARD_LURE_PATTERN.search(
        text_for_keywords
    ):
        flag_ids.append("giftcard_lure")

    if URGENCY_PRESSURE_PATTERN.search(text_for_keywords):
        flag_ids.append("urgency_pressure")

    if WINTER_SALE_LURE_PATTERN.search(text_for_keywords):
        flag_ids.append("winter_sale_lure")

    return flag_ids


def _score_to_verdict(score: int) -> str:
    if score >= 60:
        return "Dangerous"
    if score >= 20:
        return "Suspicious"
    return "Low Risk"


def analyze(raw_input: str, input_type: str = "auto") -> dict[str, object]:
    """Analyze a URL or message and return risk verdict, score, flags, and defanged URLs."""
    urls, detected_type = extract_urls(raw_input, input_type=input_type)

    best_url_flags: list[str] = []
    best_url_score = -1
    url_keyword_slices: list[str] = []

    for url in urls:
        u_flags, u_text = _evaluate_url(url)
        url_keyword_slices.append(u_text)
        u_score = sum(int(RULE_DEFS[fid]["points"]) for fid in u_flags)
        if u_score > best_url_score:
            best_url_score = u_score
            best_url_flags = u_flags

    normalized_message = re.sub(r"[-_/]+", " ", raw_input) if detected_type == "message" else ""
    combined_keyword_text = " ".join(
        part for part in [normalized_message, *url_keyword_slices] if part
    )
    keyword_flags = _evaluate_keywords(combined_keyword_text)

    ordered_flag_ids: list[str] = []
    for fid in [*best_url_flags, *keyword_flags]:
        if fid not in ordered_flag_ids:
            ordered_flag_ids.append(fid)

    flags = [_make_flag(fid) for fid in ordered_flag_ids]
    score = min(100, sum(int(flag["points"]) for flag in flags))
    verdict = _score_to_verdict(score)

    return {
        "verdict": verdict,
        "score": score,
        "detected_type": detected_type,
        "extracted_urls": [defang_url(url) for url in urls],
        "flags": flags,
        "safety_tip": VERDICT_TIPS[verdict],
        "disclaimer": DISCLAIMER_TEXT,
        "analyzed_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    }
