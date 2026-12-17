"""Heuristic rules, regex patterns, domain allowlists, and scoring weights for FrostGuard."""

import re

# Official domains mapped per protected brand (matched strictly as host == d or host.endswith("." + d))
BRAND_OFFICIAL_DOMAINS: dict[str, tuple[str, ...]] = {
    "amazon": ("amazon.in", "amazon.com", "aws.amazon.com"),
    "amzn": ("amazon.in", "amazon.com"),
    "flipkart": ("flipkart.com",),
    "myntra": ("myntra.com",),
    "ajio": ("ajio.com",),
    "meesho": ("meesho.com",),
    "paypal": ("paypal.com",),
    "paytm": ("paytm.com",),
    "phonepe": ("phonepe.com",),
    "sbi": ("onlinesbi.sbi", "sbi.co.in"),
    "hdfc": ("hdfcbank.com",),
    "icici": ("icicibank.com",),
    "apple": ("apple.com",),
    "microsoft": ("microsoft.com",),
    "google": ("google.com",),
}

OFFICIAL_DOMAINS: tuple[str, ...] = tuple(
    sorted({domain for domains in BRAND_OFFICIAL_DOMAINS.values() for domain in domains})
)

# Host-level leetspeak normalization before brand matching (applied to spoof detection, never official allowlist)
LEETSPEAK_TABLE = str.maketrans({"0": "o", "1": "l", "3": "e"})

BRAND_PATTERN = re.compile(
    r"\b(" + "|".join(re.escape(brand) for brand in BRAND_OFFICIAL_DOMAINS) + r")\b",
    re.IGNORECASE,
)

URL_SHORTENERS: tuple[str, ...] = (
    "bit.ly",
    "tinyurl.com",
    "rb.gy",
    "t.co",
    "is.gd",
    "cutt.ly",
    "ow.ly",
)

SUSPICIOUS_TLDS: tuple[str, ...] = (
    "xyz",
    "top",
    "click",
    "loan",
    "buzz",
    "icu",
    "vip",
    "tk",
    "ml",
    "ga",
    "cf",
    "gq",
)

HYPHEN_DEAL_WORD_PATTERN = re.compile(
    r"\b(sale|sales|deal|deals|offer|offers|discount|clearance|outlet|promo)\b",
    re.IGNORECASE,
)

GIFT_CARD_PATTERN = re.compile(r"\bgift\s*cards?\b", re.IGNORECASE)
GIFT_CARD_LURE_PATTERN = re.compile(
    r"\b(won|free|claim|redeem|winner|voucher)\b",
    re.IGNORECASE,
)

URGENCY_PRESSURE_PATTERN = re.compile(
    r"\b(urgent|act\s+now|expires?\s+in|account\s+suspended|verify\s+(?:kyc|account)|confirm\s+otp|delivery\s+fee)\b",
    re.IGNORECASE,
)

WINTER_SALE_LURE_PATTERN = re.compile(
    r"\b(?:[789]0\s*%?\s*off|winter\s+clearance|flash\s+(?:sale|giveaway)|holiday\s+bonus|today\s+only)\b",
    re.IGNORECASE,
)

RULE_DEFS: dict[str, dict[str, object]] = {
    "ip_address_host": {
        "label": "Uses raw IP address instead of a domain name",
        "severity": "high",
        "points": 35,
    },
    "punycode_homograph": {
        "label": "Contains Punycode (xn--) lookalike domain encoding",
        "severity": "high",
        "points": 35,
    },
    "at_or_deep_subdomain": {
        "label": "Uses @ userinfo trick or excessive subdomain nesting",
        "severity": "high",
        "points": 25,
    },
    "brand_spoof": {
        "label": "Possible brand lookalike outside official domains",
        "severity": "high",
        "points": 25,
    },
    "url_shortener": {
        "label": "Uses a URL shortener that hides the final destination",
        "severity": "medium",
        "points": 20,
    },
    "suspicious_tld": {
        "label": "Uses a high-risk top-level domain extension",
        "severity": "medium",
        "points": 20,
    },
    "hyphenated_deal_domain": {
        "label": "Hyphenated domain containing sale or promo terms",
        "severity": "low",
        "points": 15,
    },
    "insecure_http": {
        "label": "Uses unencrypted HTTP instead of HTTPS",
        "severity": "low",
        "points": 15,
    },
    "giftcard_lure": {
        "label": "Gift card prize or claim lure detected",
        "severity": "high",
        "points": 25,
    },
    "urgency_pressure": {
        "label": "Urgency or account verification pressure detected",
        "severity": "medium",
        "points": 20,
    },
    "winter_sale_lure": {
        "label": "Extreme discount or seasonal giveaway lure detected",
        "severity": "low",
        "points": 15,
    },
}

VERDICT_TIPS: dict[str, str] = {
    "Low Risk": "No common scam indicators found, though always verify the domain before paying.",
    "Suspicious": "Proceed with caution—verify the offer directly on the brand's official app or website.",
    "Dangerous": "High scam risk—do not click the link, share OTPs, or enter payment details.",
}

DISCLAIMER_TEXT = "Heuristic check, not a guarantee."
