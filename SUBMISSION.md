# FrostGuard — Hackathon Submission

## Project Name
**FrostGuard**

## Tagline
Spot fake winter-sale links, phishing URLs, and gift-card scams before you click. Powered by zero-dependency Python heuristics on AWS Lambda, API Gateway, and Amazon S3.

## Links
- **Live Site:** `http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`
- **API Endpoint:** `http://localhost:4566/restapis/dps98cz6ck/prod/_user_request_/analyze`
- **Demo Video:** `YOUTUBE_URL`

## Description
Every winter shopping season, shoppers are flooded with fake flash-sale links, lookalike brand domains, and urgent gift-card scam messages across SMS, WhatsApp, and social feeds. Many people click before checking because enterprise threat tools are slow, technical, or locked behind paid plans.

FrostGuard solves this with an instant, zero-login scam triage tool built on serverless AWS infrastructure. Users paste a suspicious URL or message into a static single-page web app hosted on Amazon S3. The browser sends the text to Amazon API Gateway (HTTP API) with rate throttling and CORS protection, which invokes a lightweight Python 3.12 AWS Lambda function using only standard-library regex and URL heuristics. Within milliseconds, FrostGuard returns a clear risk verdict (Low Risk, Suspicious, or Dangerous), a 0–100 score, specific red-flag explanations, defanged non-clickable URLs, and a practical safety tip.

By keeping the entire pipeline stateless, Free Tier compatible, and privacy-first — never logging raw user messages to Amazon CloudWatch Logs — FrostGuard gives everyday shoppers fast, safe clarity before they click or pay.

## Built With
- **LocalStack (AWS Open-Source Cloud Emulator in Docker)**
- Python 3.12 (standard library only)
- AWS Lambda
- Amazon API Gateway
- Amazon S3 (Static Website Hosting)
- Amazon CloudWatch Logs
- HTML5, CSS3, Vanilla JavaScript

## Challenges Faced
- Avoiding false positives on legitimate messages containing phrases like "gift card" or path characters like `@` while still catching obfuscated domains (`amaz0n-sale.xyz`, `amazon.in.evil.xyz`, and trailing punctuation in pasted URLs).
- Configuring S3 static website hosting (`http://`) alongside API Gateway HTTP API CORS without adding unnecessary preflight routes or exposing raw links in the browser.

## What I Learned
- How clean, deterministic Python stdlib heuristics (`urllib.parse`, `ipaddress`, compiled regexes) can deliver sub-second scam detection with zero third-party dependencies or external API costs.
- How to harden a serverless endpoint end-to-end with defensive event parsing, API Gateway throttling, privacy-safe CloudWatch logging, and `textContent`-only DOM rendering.

## What's Next
- Serve the frontend over HTTPS using Amazon CloudFront in front of S3.
- Add optional domain-age/WHOIS enrichment and an anonymized DynamoDB check counter.
- Support multi-language scam keywords for regional holiday sales.

## AI Tools Disclosure
- **Antigravity:** Scaffolding and code generation.
- **Claude by Anthropic:** Blueprint review, bug-finding, deploy guidance, and write-up help.
- **All code was reviewed and tested by me.**
