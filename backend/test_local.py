"""Local unit tests for FrostGuard detector and Lambda handler."""

import base64
import json

from detector import analyze
from lambda_function import lambda_handler


def _flag_ids(result: dict) -> set[str]:
    return {flag["id"] for flag in result["flags"]}


def _invoke(body, is_base64: bool = False) -> tuple[int, dict]:
    event = {"body": body, "isBase64Encoded": is_base64}
    resp = lambda_handler(event, None)
    assert resp["headers"]["Content-Type"] == "application/json"
    assert "Access-Control-Allow-Origin" not in resp["headers"]
    return resp["statusCode"], json.loads(resp["body"])


def run_tests() -> None:
    # --- Core 5 test cases (exact verdict, score, and flag-ID set) ---
    case1 = analyze("https://www.amazon.in/gp/goldbox")
    assert case1["verdict"] == "Low Risk"
    assert case1["score"] == 0
    assert _flag_ids(case1) == set()
    assert case1["extracted_urls"] == ["hxxps://www[.]amazon[.]in/gp/goldbox"]
    assert case1["disclaimer"] == "Heuristic check, not a guarantee."

    case2 = analyze("Hey, I ordered the winter jacket from the official store, arrives Tuesday.")
    assert case2["verdict"] == "Low Risk"
    assert case2["score"] == 0
    assert _flag_ids(case2) == set()
    assert case2["extracted_urls"] == []

    case3 = analyze("http://flipkart-winter-90off.xyz/checkout")
    assert case3["verdict"] == "Dangerous"
    assert case3["score"] == 75
    assert _flag_ids(case3) == {
        "insecure_http",
        "brand_spoof",
        "suspicious_tld",
        "winter_sale_lure",
    }

    case4 = analyze(
        "URGENT! You won a $250 Amazon gift card for Winter Fest. Redeem now: https://bit.ly/3xFakeGift"
    )
    assert case4["verdict"] == "Dangerous"
    assert case4["score"] == 65
    assert _flag_ids(case4) == {"url_shortener", "giftcard_lure", "urgency_pressure"}

    case5 = analyze("http://winterdeals-outlet.com/offers")
    assert case5["verdict"] == "Suspicious"
    assert case5["score"] == 30
    assert _flag_ids(case5) == {"insecure_http", "hyphenated_deal_domain"}

    # --- Additional edge-case checks ---
    # 1. Subdomain suffix spoof is NOT official
    evil_sub = analyze("https://amazon.in.evil.xyz/x")
    assert evil_sub["verdict"] == "Suspicious"
    assert evil_sub["score"] == 45
    assert _flag_ids(evil_sub) == {"brand_spoof", "suspicious_tld"}

    # 2. Exact/suffix shortener check ("orbit.ly" is not "bit.ly")
    orbit = analyze("https://orbit.ly/x")
    assert "url_shortener" not in _flag_ids(orbit)
    assert orbit["score"] == 0

    # 3. Bare domain without scheme does NOT fire insecure_http, and leetspeak 0->o matches brand
    bare = analyze("amaz0n-sale.xyz")
    assert "insecure_http" not in _flag_ids(bare)
    assert _flag_ids(bare) == {"brand_spoof", "suspicious_tld", "hyphenated_deal_domain"}
    assert bare["score"] == 60
    assert bare["verdict"] == "Dangerous"
    assert bare["extracted_urls"] == ["amaz0n-sale[.]xyz"]

    # 4. Trailing punctuation stripped from extracted URLs
    trailing = analyze("Claim free gift card: https://bit.ly/3xFakeGift.")
    assert trailing["extracted_urls"] == ["hxxps://bit[.]ly/3xFakeGift"]
    assert _flag_ids(trailing) == {"url_shortener", "giftcard_lure"}

    # 5. Lone "gift card" without lure word does not false-positive
    lone_gc = analyze("I bought a gift card for my friend yesterday.")
    assert _flag_ids(lone_gc) == set()
    assert lone_gc["score"] == 0

    # 6. @ check uses urlparse().username, not path substring; www ignored in >5 label count
    at_path = analyze("https://www.amazon.in/@winter-deals")
    assert "at_or_deep_subdomain" not in _flag_ids(at_path)
    at_user = analyze("https://amazon@evil.com/login")
    assert "at_or_deep_subdomain" in _flag_ids(at_user)

    # 7. IPv4 and IPv6 detection
    ipv4 = analyze("http://198.51.100.2/login")
    assert "ip_address_host" in _flag_ids(ipv4)
    ipv6 = analyze("https://[2001:db8::1]/login")
    assert "ip_address_host" in _flag_ids(ipv6)

    # 8. Lambda handler validation & resilience
    status, data = _invoke(json.dumps({"input": ""}))
    assert status == 400 and "error" in data

    status, data = _invoke(json.dumps({"input": "   "}))
    assert status == 400 and "error" in data

    status, data = _invoke(json.dumps({"input": "a" * 2001}))
    assert status == 400 and "error" in data

    status, data = _invoke(json.dumps({"input": 12345}))
    assert status == 400 and "error" in data

    status, data = _invoke(json.dumps({"input": "https://amazon.in", "input_type": "xml"}))
    assert status == 400 and "error" in data

    status, data = _invoke("not-json")
    assert status == 400 and "error" in data

    resp_empty = lambda_handler({}, None)
    assert resp_empty["statusCode"] == 400

    resp_none_body = lambda_handler({"body": None}, None)
    assert resp_none_body["statusCode"] == 400

    encoded = base64.b64encode(
        json.dumps({"input": "https://www.amazon.in/gp/goldbox"}).encode("utf-8")
    ).decode("ascii")
    status, data = _invoke(encoded, is_base64=True)
    assert status == 200
    assert data["verdict"] == "Low Risk"

    print("All FrostGuard tests passed!")


if __name__ == "__main__":
    run_tests()
