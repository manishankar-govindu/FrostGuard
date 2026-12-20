# FrostGuard — Demo Video Script (< 2:50)

## Pre-Recording Checklist
- [ ] Run `docker compose up -d` and `.\deploy_local.ps1` (or `./deploy_local.sh`), then confirm `python smoke_test_live.py <api-url>` passes.
- [ ] Set **terminal font zoomed** (large and readable) and ensure **no secrets or AWS keys are on screen**.
- [ ] Open windows ready to show:
  1. Live FrostGuard site on LocalStack S3 (`http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`) in a private/incognito window (zoom 125%).
  2. PowerShell terminal ready for `docker ps` and the AWS CLI inspection commands.
- [x] After uploading the video to YouTube, run a **private-window test of the YouTube link** (`https://youtu.be/d0m3SPaKKrg`) to verify it plays without sign-in.

---

## Timed Script (Total: 2:50)

### `0:00 – 0:15` | The Problem
- **On-screen action:** Start on the FrostGuard page (`http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`) showing the title and input box.
- **Spoken line:** "Every winter sale season, shoppers get flooded with fake flash-sale links, lookalike domains, and urgent gift-card scams. FrostGuard is a fast, privacy-first tool that flags scam red flags before you click."

### `0:15 – 0:35` | LocalStack Transparency & Docker
- **On-screen action:** Switch to the zoomed terminal and run `docker ps` showing `frostguard-localstack` (`localstack/localstack:3.8.1`).
- **Spoken line:** "These are AWS services emulated locally with LocalStack, because my real AWS account verification was blocked. LocalStack is an official AWS open-source tool, and the exact same Lambda zip deploys unchanged to real AWS."

### `0:35 – 1:05` | AWS Services via AWS CLI
- **On-screen action:** In the zoomed terminal (no keys visible), run:
  - `aws --endpoint-url http://localhost:4566 lambda list-functions`
  - `aws --endpoint-url http://localhost:4566 apigateway get-rest-apis`
  - `aws --endpoint-url http://localhost:4566 s3 ls`
- **Spoken line:** "Here are the live local resources deployed via AWS CLI: a Python 3.12 AWS Lambda function called FrostGuardAnalyzer, an Amazon API Gateway REST API v1 on stage prod with CORS and throttling, and an Amazon S3 bucket hosting our static frontend."

### `1:05 – 2:20` | Live Demo of 3 Samples on the S3 Website
- **On-screen action:** Switch back to the S3 website in the browser:
  1. Click **Safe Link** (`https://www.amazon.in/gp/goldbox`) → **Analyze Risk** → point to `Low Risk`, score `0 / 100`.
  2. Click **Fake Winter-Sale URL** (`http://flipkart-winter-90off.xyz/checkout`) → **Analyze Risk** → point to `Dangerous`, score `75 / 100`, and the 4 red flags.
  3. Click **Gift-Card Scam Message** (`URGENT! You won a $250 Amazon gift card... https://bit.ly/3xFakeGift`) → **Analyze Risk** → point to `Dangerous`, score `65 / 100`, and flags.
- **Spoken line:** "Let's test three real-world inputs. First, an official Amazon link returns Low Risk, score 0. Second, a fake winter-sale URL catches unencrypted HTTP, a spoofed Flipkart domain, a risky .xyz TLD, and the 90-off lure for a Dangerous 75. Third, a gift-card scam message flags the bit.ly shortener, gift-card lure, and urgency pressure for Dangerous 65."

### `2:20 – 2:45` | Defanged Links, Safety Tip & Limitations
- **On-screen action:** Point to the **Extracted URLs (defanged)** (`hxxps://bit[.]ly/3xFakeGift`), the **safety tip**, and the **heuristic tool** note under the verdict.
- **Spoken line:** "Notice the backend defangs every extracted URL using hxxps and bracketed dots so nothing is clickable, and Lambda logs only the verdict and score—never raw user text. FrostGuard also notes clearly that it is a heuristic check, not a guarantee, since static rules can miss novel scams."

### `2:45 – 2:50` | Close
- **On-screen action:** Stay on the clean FrostGuard result card.
- **Spoken line:** "That's FrostGuard—reproducible locally in 3 commands and ready for AWS Free Tier. Thanks for watching!"
