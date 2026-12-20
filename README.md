# FrostGuard

## Overview

**FrostGuard** is a lightweight, serverless web tool built for **AWS Winter Hacks 2026** that helps shoppers spot fake winter-sale links, phishing URLs, and scam gift-card messages before they click or pay. Paste any suspicious URL or message into a simple single-page UI, and the backend evaluates rule-based URL and text heuristics to return a risk verdict (`Low Risk`, `Suspicious`, or `Dangerous`), a `0–100` score, specific red flags, defanged URLs, and an actionable safety tip.

**AWS Services Used:**
- **AWS Lambda** (Python 3.12 stdlib heuristic engine)
- **Amazon API Gateway (HTTP API)** (`POST /analyze` with CORS and throttling)
- **Amazon S3 (Static Website Hosting)** (HTML/CSS/JS frontend)
- **Amazon CloudWatch Logs (default)** (logs only anonymized `verdict` and `score`)

## Live Demo

- **Web App:** `http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`
- **API Endpoint:** `http://localhost:4566/restapis/dps98cz6ck/prod/_user_request_/analyze`
- **Demo Video:** `YOUTUBE_URL`

> *Deployed using **LocalStack** (listed under AWS Open-Source Tools in Hackathon Section 4B) running real AWS Lambda, API Gateway, S3 static hosting, IAM, and CloudWatch Logs containers via the AWS CLI (`--endpoint-url http://localhost:4566`, region `ap-south-1`).*

## Architecture

```mermaid
flowchart LR
    Browser["Shopper Browser"] -->|"GET static assets"| S3["Amazon S3 (Static Website)"]
    Browser -->|"POST /analyze (JSON)"| APIGW["Amazon API Gateway (HTTP API)"]
    APIGW -->|"Proxy Event v2"| Lambda["AWS Lambda (Python 3.12)"]
    Lambda -->|"Verdict + Score only"| CW["Amazon CloudWatch Logs"]
```

## How It Works

FrostGuard extracts URLs from messages (or parses bare/scheme URLs directly), normalizes leetspeak (`0->o`, `1->l`, `3->e`) in non-official hostnames, runs exact-or-suffix domain checks (`host == d or host.endswith("." + d)`), and evaluates regex keyword rules across both message text and URL tokens.

| Rule ID | Heuristic | Points |
|---|---|---:|
| `ip_address_host` | Raw IPv4/IPv6 address used as hostname | +35 |
| `punycode_homograph` | Punycode (`xn--`) domain label | +35 |
| `at_or_deep_subdomain` | `@` userinfo in URL or `> 5` non-`www` host labels | +25 |
| `brand_spoof` | Brand keyword in non-official domain (with leetspeak normalization) | +25 |
| `url_shortener` | Known URL shortener (`bit.ly`, `tinyurl.com`, `rb.gy`, `t.co`, `is.gd`, etc.) | +20 |
| `suspicious_tld` | High-risk TLD (`.xyz`, `.top`, `.click`, `.loan`, `.buzz`, `.icu`, `.vip`, `.tk`, `.ml`, `.ga`, `.cf`, `.gq`) | +20 |
| `hyphenated_deal_domain` | Non-official hyphenated domain with sale/deal terms | +15 |
| `insecure_http` | Unencrypted `http://` scheme (not triggered on bare domains) | +15 |
| `giftcard_lure` | `gift card` paired with lure word (`won`, `free`, `claim`, `redeem`, `winner`, `voucher`) | +25 |
| `urgency_pressure` | Urgency/verification pressure (`urgent`, `act now`, `account suspended`, `confirm otp`, etc.) | +20 |
| `winter_sale_lure` | Extreme discount/giveaway lure (`[789]0%? off`, `winter clearance`, `flash sale`, etc.) | +15 |

**Risk Score Formula:** `min(100, sum(triggered_points))`
- **`0–19`** → `Low Risk`
- **`20–59`** → `Suspicious`
- **`60–100`** → `Dangerous`

## API Contract

**Request:** `POST /analyze`
```json
{
  "input": "URGENT! You won a $250 Amazon gift card for Winter Fest. Redeem now: https://bit.ly/3xFakeGift",
  "input_type": "auto"
}
```

**Response (`200 OK`):**
```json
{
  "verdict": "Dangerous",
  "score": 65,
  "detected_type": "message",
  "extracted_urls": ["hxxps://bit[.]ly/3xFakeGift"],
  "flags": [
    { "id": "url_shortener", "label": "Uses a URL shortener that hides the final destination", "severity": "medium", "points": 20 },
    { "id": "giftcard_lure", "label": "Gift card prize or claim lure detected", "severity": "high", "points": 25 },
    { "id": "urgency_pressure", "label": "Urgency or account verification pressure detected", "severity": "medium", "points": 20 }
  ],
  "safety_tip": "High scam risk—do not click the link, share OTPs, or enter payment details.",
  "disclaimer": "Heuristic check, not a guarantee.",
  "analyzed_at": "2026-12-20T10:00:00Z"
}
```

**Errors:** `400 Bad Request` (`{"error": "..."}`) for non-JSON, non-string, blank, `>2000` character inputs, or invalid `input_type`; `500 Internal Server Error` returns a generic JSON error without stack traces.

## Test Cases

Run local unit tests (stdlib only):
```powershell
python backend\test_local.py
```

Run live endpoint smoke tests after deploying API Gateway:
```powershell
python smoke_test_live.py http://localhost:4566/restapis/dps98cz6ck/prod/_user_request_/analyze
```

| # | Input | Expected Verdict | Score |
|---|---|---|---:|
| 1 | `https://www.amazon.in/gp/goldbox` | `Low Risk` | 0 |
| 2 | `Hey, I ordered the winter jacket from the official store, arrives Tuesday.` | `Low Risk` | 0 |
| 3 | `http://flipkart-winter-90off.xyz/checkout` | `Dangerous` | 75 |
| 4 | `URGENT! You won a $250 Amazon gift card for Winter Fest. Redeem now: https://bit.ly/3xFakeGift` | `Dangerous` | 65 |
| 5 | `http://winterdeals-outlet.com/offers` | `Suspicious` | 30 |

## Deploy Steps

1. **Package & Deploy AWS Lambda**
   - Run `.\build_zip.ps1` to generate `frostguard-lambda.zip` with `lambda_function.py`, `detector.py`, and `rules.py` at the zip root (excluding `test_local.py` and `__pycache__`).
   - Create Lambda function `FrostGuardAnalyzer` (**Python 3.12**, `x86_64`), upload `frostguard-lambda.zip`, set Handler = `lambda_function.lambda_handler`, Timeout = `5s`, Memory = `128 MB`.
2. **Create Amazon API Gateway (HTTP API)**
   - Create an HTTP API integrated with `FrostGuardAnalyzer` (Payload format `2.0`).
   - Add route `POST /analyze` (do **not** add an `OPTIONS` route).
   - Under **$default** stage throttling, set **Rate: `5`** req/sec and **Burst: `10`**.
   - Copy the Invoke URL (`http://localhost:4566/restapis/dps98cz6ck/prod/_user_request_`).
3. **Host Frontend on Amazon S3**
   - `frontend/app.js` uses `http://localhost:4566/restapis/dps98cz6ck/prod/_user_request_/analyze`.
   - Create an S3 bucket, uncheck *Block all public access*, enable **Static website hosting** (`index.html`), and attach a public `s3:GetObject` bucket policy.
   - Upload `frontend/index.html`, `frontend/styles.css`, and `frontend/app.js`.
4. **Configure CORS on API Gateway**
   - Set `Access-Control-Allow-Origin` to the exact S3 website URL (`http://...`, no trailing slash), `Access-Control-Allow-Methods` to `POST`, and `Access-Control-Allow-Headers` to `Content-Type`.

## Security Notes

- **No `innerHTML`:** `frontend/app.js` renders all dynamic content strictly via `.textContent` and `document.createElement`.
- **Defanged URLs:** The backend defangs all returned URLs (`hxxp://`, `hxxps://`, `[.]`) so no clickable phishing link reaches the UI.
- **Privacy-first logging:** `lambda_function.py` logs only `verdict` and `score` to CloudWatch Logs—never raw user inputs or full events.
- **Input length cap:** Both frontend (`maxlength="2000"`) and backend (`MAX_INPUT_LENGTH = 2000`) enforce strict input limits.

## Limitations

- **Heuristics can miss scams or false-flag:** Rule-based detection without live WHOIS/threat feeds can miss clean-looking novel phishing links or flag legitimate hyphenated HTTP promo domains.
- **S3 static site is HTTP only:** Amazon S3 static website endpoints serve over `http://` (the API Gateway call itself remains `https://`).
- **Not a guarantee:** Results are advisory heuristics; always verify offers directly on official brand apps or websites.

## Cost

Built exclusively on **AWS Free Tier** services (Lambda, API Gateway HTTP API, S3 static hosting, default CloudWatch Logs) with zero external paid APIs or third-party dependencies.

## AI Tools Disclosure

- **Antigravity:** Scaffolding and code generation.
- **Claude by Anthropic:** Blueprint review, bug-finding, deploy guidance, and write-up help.
- **All code was reviewed and tested by me.**
