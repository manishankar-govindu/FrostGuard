"""Live API Gateway + Lambda smoke test for FrostGuard (stdlib only)."""

from __future__ import annotations

import json
import sys
import urllib.error
import urllib.request

CORE_CASES = [
    ("https://www.amazon.in/gp/goldbox", "Low Risk"),
    (
        "Hey, I ordered the winter jacket from the official store, arrives Tuesday.",
        "Low Risk",
    ),
    ("http://flipkart-winter-90off.xyz/checkout", "Dangerous"),
    (
        "URGENT! You won a $250 Amazon gift card for Winter Fest. Redeem now: https://bit.ly/3xFakeGift",
        "Dangerous",
    ),
    ("http://winterdeals-outlet.com/offers", "Suspicious"),
]


def _normalize_endpoint(raw_url: str) -> str:
    trimmed = raw_url.strip().rstrip("/")
    return trimmed if trimmed.endswith("/analyze") else f"{trimmed}/analyze"


def _post_json(endpoint: str, payload: dict[str, object]) -> tuple[int, dict[str, object]]:
    body = json.dumps(payload).encode("utf-8")
    req = urllib.request.Request(
        endpoint,
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as err:
        raw = err.read().decode("utf-8", errors="replace")
        try:
            parsed = json.loads(raw)
        except json.JSONDecodeError:
            parsed = {"raw": raw}
        return err.code, parsed


def main() -> None:
    if len(sys.argv) != 2:
        print("Usage: python smoke_test_live.py <API_URL>", file=sys.stderr)
        sys.exit(2)

    endpoint = _normalize_endpoint(sys.argv[1])
    print(f"Testing endpoint: {endpoint}")

    for idx, (text, expected_verdict) in enumerate(CORE_CASES, start=1):
        status, data = _post_json(endpoint, {"input": text, "input_type": "auto"})
        if status != 200:
            raise AssertionError(f"Case {idx} failed: expected HTTP 200, got {status}: {data}")

        verdict = data.get("verdict")
        score = data.get("score")
        flag_ids = [f.get("id") for f in data.get("flags", [])]
        print(f"Case {idx}: verdict={verdict!r}, score={score}, flags={flag_ids}")

        if verdict != expected_verdict:
            raise AssertionError(
                f"Case {idx} verdict mismatch: expected {expected_verdict!r}, got {verdict!r}"
            )

    for label, bad_input in [("empty input", ""), ("2001-char input", "a" * 2001)]:
        status, data = _post_json(endpoint, {"input": bad_input, "input_type": "auto"})
        print(f"Validation ({label}): HTTP {status}, body={data}")
        if status != 400:
            raise AssertionError(f"Expected HTTP 400 for {label}, got {status}: {data}")

    print("All live smoke tests passed!")


if __name__ == "__main__":
    main()
