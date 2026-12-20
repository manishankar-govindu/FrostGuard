# FrostGuard — Demo Video Script (< 2:50)

## Pre-Recording Checklist
- [ ] Replace `PASTE_API_URL_HERE/analyze` in `frontend/app.js` with your deployed `API_URL` and re-upload `app.js` to S3.
- [ ] Test the live S3 site (`LIVE_SITE_URL`) in a **private/incognito window** with all 3 sample buttons before recording.
- [ ] Open browser tabs in order:
  1. Live FrostGuard site on S3 (`LIVE_SITE_URL`)
  2. AWS Lambda Console (`FrostGuardAnalyzer` code/config)
  3. Amazon API Gateway Console (`FrostGuardAPI` routes, CORS, throttling)
  4. Amazon S3 Console (static website hosting bucket)
- [ ] Set browser zoom to **125%** for crisp readability on video.
- [ ] Close notifications/bookmarks bar and check mic audio.

---

## Timed Script (Total: 2:50)

### `0:00 – 0:20` | The Problem
- **On-screen action:** Start on the live FrostGuard S3 page (`LIVE_SITE_URL`) showing the title and input box.
- **Spoken line:** "Every winter sale season, shoppers get hit by fake flash-sale links, lookalike brand domains, and urgent gift-card scam messages on SMS and WhatsApp. Most people don't have time to inspect a URL before clicking—so I built FrostGuard, a fast, free, serverless scam checker on AWS."

### `0:20 – 0:50` | AWS Architecture
- **On-screen action:** Switch cleanly through the 3 AWS Console tabs: **S3** (static website hosting) → **API Gateway** (`POST /analyze` HTTP API, CORS, throttling 5/10) → **AWS Lambda** (`FrostGuardAnalyzer` Python 3.12 handler).
- **Spoken line:** "FrostGuard runs 100% on the AWS Free Tier with zero external paid APIs. The static HTML, CSS, and JavaScript frontend is hosted on Amazon S3. Requests go through an Amazon API Gateway HTTP API with CORS and rate throttling into a Python 3.12 AWS Lambda function that evaluates URL and text heuristics using only Python's standard library."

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
