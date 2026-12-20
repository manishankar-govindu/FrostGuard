# FrostGuard — Demo Video Script (< 2:50)

## Pre-Recording Checklist
- [ ] Ensure Docker Desktop and the `frostguard-localstack` container are running.
- [ ] Test the live S3 site (`http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`) in a **private/incognito window** with all 3 sample buttons before recording.
- [ ] Open windows/tabs ready to show:
  1. Live FrostGuard site on S3 (`http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`)
  2. PowerShell terminal showing `docker ps` + `aws --endpoint-url http://localhost:4566` resources (`lambda`, `apigateway`, `s3`) and `smoke_test_live.py` passing
- [ ] Set browser zoom to **125%** for crisp readability on video.
- [ ] Close notifications/bookmarks bar and check mic audio.

---

## Timed Script (Total: 2:50)

### `0:00 – 0:20` | The Problem
- **On-screen action:** Start on the live FrostGuard S3 page (`http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`) showing the title and input box.
- **Spoken line:** "Every winter sale season, shoppers get hit by fake flash-sale links, lookalike brand domains, and urgent gift-card scam messages on SMS and WhatsApp. Most people don't have time to inspect a URL before clicking—so I built FrostGuard, a fast, free, serverless scam checker on AWS."

### `0:20 – 0:50` | AWS Architecture (LocalStack + AWS CLI)
- **On-screen action:** Switch to PowerShell showing `frostguard-localstack` in `docker ps`, the deployed S3 static website, API Gateway `FrostGuardAPI`, and Python 3.12 Lambda `FrostGuardAnalyzer` (plus `smoke_test_live.py` passing).
- **Spoken line:** "FrostGuard uses real AWS services deployed with the AWS CLI onto LocalStack, an official AWS open-source tool. The static HTML, CSS, and JavaScript frontend is hosted on Amazon S3. Requests go through Amazon API Gateway with CORS and rate throttling into a Python 3.12 AWS Lambda function that evaluates URL and text heuristics using only Python's standard library."

### `0:50 – 2:20` | Live Demo (3 Samples on S3)
- **On-screen action:** Switch back to the live S3 tab.
  1. Click **Safe Link** (`https://www.amazon.in/gp/goldbox`) → click **Analyze Risk** → point to `Low Risk`, score `0 / 100`.
  2. Click **Fake Winter-Sale URL** (`http://flipkart-winter-90off.xyz/checkout`) → click **Analyze Risk** → point to `Dangerous`, score `75 / 100`, and the 4 red flags (`insecure_http`, `brand_spoof`, `suspicious_tld`, `winter_sale_lure`).
  3. Click **Gift-Card Scam Message** (`URGENT! You won a $250 Amazon gift card... https://bit.ly/3xFakeGift`) → click **Analyze Risk** → point to `Dangerous`, score `65 / 100`, and flags (`url_shortener`, `giftcard_lure`, `urgency_pressure`).
- **Spoken line:** "Let's test it live on S3. First, an official shopping link: FrostGuard verifies the exact domain suffix and returns Low Risk, score 0. Next, a fake winter-sale link—even as a bare URL, it catches the unencrypted HTTP, lookalike Flipkart domain, high-risk .xyz extension, and 90-off lure for a Dangerous 75. Finally, a gift-card scam message: it extracts the bit.ly shortener, gift-card prize lure, and urgency pressure, scoring Dangerous 65."

### `2:20 – 2:45` | Defanged Links, Safety Tip & Limitations
- **On-screen action:** Hover/point at the **Extracted URLs (defanged)** (`hxxps://bit[.]ly/3xFakeGift`), the **safety tip**, and the **heuristic tool** note under the verdict.
- **Spoken line:** "Notice two safety details: the backend defangs every extracted URL using hxxps and bracketed dots so nothing is accidentally clickable, and Lambda never logs raw user input—only the verdict and score. FrostGuard also reminds users it is a heuristic check, not a guarantee, since novel scams can bypass static rules."

### `2:45 – 2:50` | Close
- **On-screen action:** Stay on the clean FrostGuard result card.
- **Spoken line:** "That's FrostGuard—lightweight, privacy-first scam triage built on AWS. Thanks for watching!"
