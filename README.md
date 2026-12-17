# FrostGuard

Lightweight, serverless winter-sale scam, phishing URL, and gift-card message analyzer built for **AWS Winter Hacks 2026** on AWS Free Tier.

## Architecture

```mermaid
flowchart LR
    User["Shopper Browser"] -->|"Static HTML/CSS/JS"| S3["Amazon S3 (Static Website)"]
    User -->|"POST /analyze (JSON)"| APIGW["Amazon API Gateway (HTTP API + CORS + Throttling)"]
    APIGW -->|"Proxy Event v2"| Lambda["AWS Lambda (Python 3.12 stdlib)"]
    Lambda -->|"Verdict + Score + Defanged URLs"| User
```

## Project Structure

```text
frostguard/
├── frontend/
│   ├── index.html          # Single-page UI (maxlength=2000, sample buttons)
│   ├── styles.css          # Responsive winter-themed styles
│   └── app.js              # Fetch POST /analyze, textContent-only DOM updates
├── backend/
│   ├── lambda_function.py  # AWS Lambda handler (defensive .get(), privacy-safe logs)
│   ├── detector.py         # URL extraction, exact/suffix domain checks, defanging, scoring
│   ├── rules.py            # Regex patterns, brand allowlist, TLDs, shorteners, weights
│   └── test_local.py       # Local unit tests (stdlib only)
└── README.md
```

## Local Testing

Run the local test suite before packaging:

```bash
python backend/test_local.py
```

## AWS Deployment Guide (Free Tier)

### 1. Package & Deploy AWS Lambda
1. Zip the **contents** of `backend/` so `lambda_function.py`, `detector.py`, and `rules.py` sit at the **zip root** (do **not** nest inside a `backend/` folder), and **exclude** `test_local.py`:
   ```powershell
   Compress-Archive -Path backend\lambda_function.py, backend\detector.py, backend\rules.py -DestinationPath frostguard-lambda.zip -Force
   ```
2. Create a Lambda function (`FrostGuardAnalyzer`, **Python 3.12**, `x86_64`, default execution role).
3. Upload `frostguard-lambda.zip` and verify:
   - **Handler:** `lambda_function.lambda_handler`
   - **Timeout:** `5 sec`
   - **Memory:** `128 MB`

### 2. Configure Amazon API Gateway (HTTP API)
1. Create an **HTTP API** (`FrostGuardAPI`) with a Lambda integration pointing to `FrostGuardAnalyzer` (Payload format `2.0`).
2. Add a single route: **`POST /analyze`** → `FrostGuardAnalyzer`. Do **not** add an `OPTIONS` route (HTTP API handles CORS preflight automatically).
3. Under **Develop → CORS**, set:
   - `Access-Control-Allow-Origin`: your **exact S3 website URL** (e.g. `http://frostguard-winter-2026.s3-website.ap-south-1.amazonaws.com` — use `http://` and **no trailing slash**)
   - `Access-Control-Allow-Methods`: `POST`
   - `Access-Control-Allow-Headers`: `Content-Type`
4. Under **Protect → Throttling** on the `$default` stage, set route/stage throttling to **Rate: `5` requests/sec**, **Burst: `10`**.
5. Copy the Invoke URL (`https://<api-id>.execute-api.<region>.amazonaws.com`).

### 3. Host Frontend on Amazon S3
1. Update `API_URL` in `frontend/app.js` to `<Invoke URL>/analyze`.
2. Create an S3 bucket, uncheck *Block all public access*, enable **Static website hosting** (`index.html`), and attach a public `s3:GetObject` bucket policy for `arn:aws:s3:::<bucket-name>/*`.
3. Upload `frontend/index.html`, `frontend/styles.css`, and `frontend/app.js` to the bucket root.
4. Open the S3 **Bucket website endpoint** (`http://...`) and test.

## Limitations

- **Heuristic-only detection:** FrostGuard uses deterministic URL/text heuristics rather than live threat-intelligence feeds, WHOIS age lookups, or sandboxed page rendering. Novel phishing domains with clean wording can score Low Risk, and unusual legitimate promo URLs (e.g., hyphenated HTTP discount sites) can be false-flagged as Suspicious.
- **No public-suffix list:** Subdomain depth is approximated using non-`www` label count (`> 5` labels) rather than a full Public Suffix List, so multi-level ccTLD domains are handled conservatively.
- **Not a security guarantee:** Results are advisory indicators; users should always verify offers directly on official apps or websites.

## AI Tools Disclosure

- **Antigravity** and **Claude chat** were used during planning, rule refinement, code scaffolding, and verification of the test suite.
