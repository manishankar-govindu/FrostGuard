# FrostGuard — Hackathon Submission

## Project Name
**FrostGuard**

## Tagline
Spot fake winter-sale links, phishing URLs, and gift-card scams before you click. Built with Python 3.12 heuristics, AWS Lambda, API Gateway REST API (v1), Amazon S3, and LocalStack.

## Deployment Status
Real-AWS deployment was blocked by account verification (`SubscriptionRequiredException` on `lambda:CreateFunction`). The backend is deployed on **LocalStack 3.8.1 Community** (AWS open-source tooling) in `ap-south-1` using standard AWS CLI commands. The same Lambda zip works unchanged on real AWS.

## Local AWS Emulation (LocalStack)
- **Local S3 Website:** `http://frostguard-winter-2026.s3-website.localhost.localstack.cloud:4566`
- **Local API Gateway Endpoint (REST API v1, stage `prod`):** `http://localhost:4566/restapis/<api-id>/prod/_user_request_/analyze`
- **Demo Video:** `YOUTUBE_URL`

## Description
Every winter shopping season, shoppers are flooded with fake flash-sale links, lookalike brand domains, and urgent gift-card scam messages across SMS, WhatsApp, and social feeds. Many people click before checking because enterprise threat tools are slow, technical, or locked behind paid plans.

FrostGuard solves this with an instant, zero-login scam triage tool built on serverless AWS architecture and emulated locally with LocalStack (Docker). Users paste a suspicious URL or message into a static single-page web app hosted on Amazon S3. The browser calls an Amazon API Gateway REST API (v1, `AWS_PROXY` integration, stage `prod`) with rate throttling and CORS protection, which invokes a lightweight Python 3.12 AWS Lambda function using only standard-library regex and URL heuristics. Within milliseconds, FrostGuard returns a clear risk verdict (Low Risk, Suspicious, or Dangerous), a 0–100 score, specific red-flag explanations, defanged non-clickable URLs, and a practical safety tip.

By keeping the entire pipeline stateless, Free Tier compatible, and privacy-first — never logging raw user messages to Amazon CloudWatch Logs — FrostGuard gives everyday shoppers fast, safe clarity before they click or pay.

## Built With
- LocalStack 3.8.1 Community & Docker
- Python 3.12 (standard library only)
- AWS Lambda
- Amazon API Gateway (REST API v1, `AWS_PROXY`, stage `prod`)
- Amazon S3 (Static Website Hosting)
- Amazon CloudWatch Logs & AWS IAM
- HTML5, CSS3, Vanilla JavaScript

## Challenges Faced
- Avoiding false positives on legitimate messages containing phrases like "gift card" or path characters like `@` while still catching obfuscated domains (`amaz0n-sale.xyz`, `amazon.in.evil.xyz`, and trailing punctuation in pasted URLs).
- Handling real-AWS account activation blocks (`SubscriptionRequiredException`) cleanly by reproducing the full IAM, Lambda, REST API v1 (`AWS_PROXY` + `OPTIONS` CORS), and S3 static website stack identically in LocalStack 3.8.1 Community.

## What I Learned
- How clean, deterministic Python stdlib heuristics (`urllib.parse`, `ipaddress`, compiled regexes) deliver sub-second scam detection with zero third-party dependencies or external API costs.
- How to automate idempotent AWS CLI deployments across IAM, Lambda, API Gateway REST API v1, and S3 static hosting, and verify everything end-to-end via automated smoke tests.

## What's Next
- Deploy the same Lambda zip to a verified AWS account with Amazon CloudFront (HTTPS) in front of S3.
- Add optional domain-age/WHOIS enrichment and an anonymized DynamoDB check counter.
- Support multi-language scam keywords for regional holiday sales.

## AI Tools Disclosure
- **Antigravity:** Scaffolding and code generation.
- **Claude by Anthropic:** Blueprint review, bug-finding, deploy guidance, and write-up help.
- **LocalStack & Docker:** Local AWS service emulation (`localstack/localstack:3.8.1`).
- **All code was reviewed and tested by me.**

## Organizer Confirmation
`ORGANIZER_REPLY_SCREENSHOT_PLACEHOLDER`
