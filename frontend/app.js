// Replace with your Amazon API Gateway HTTP API Invoke URL before uploading to S3.
const API_URL = "http://localhost:4566/restapis/dps98cz6ck/prod/_user_request_/analyze";

const form = document.getElementById("analyze-form");
const inputEl = document.getElementById("scam-input");
const charCountEl = document.getElementById("char-count");
const analyzeBtn = document.getElementById("analyze-btn");

const errorBox = document.getElementById("error-box");
const errorMessageEl = document.getElementById("error-message");

const resultBox = document.getElementById("result-box");
const verdictBadgeEl = document.getElementById("verdict-badge");
const scoreTextEl = document.getElementById("score-text");
const safetyTipEl = document.getElementById("safety-tip");
const heuristicNoteEl = document.getElementById("heuristic-note");

const urlsSection = document.getElementById("urls-section");
const urlsList = document.getElementById("urls-list");
const flagsSection = document.getElementById("flags-section");
const flagsList = document.getElementById("flags-list");

function updateCharCount() {
  charCountEl.textContent = `${inputEl.value.length} / 2000`;
}

function showError(message) {
  resultBox.classList.add("hidden");
  errorMessageEl.textContent = message;
  errorBox.classList.remove("hidden");
}

function clearList(listEl) {
  while (listEl.firstChild) {
    listEl.removeChild(listEl.firstChild);
  }
}

function applyVerdictBadge(verdict) {
  verdictBadgeEl.className = "badge";
  if (verdict === "Dangerous") {
    verdictBadgeEl.classList.add("badge-danger");
  } else if (verdict === "Suspicious") {
    verdictBadgeEl.classList.add("badge-warn");
  } else {
    verdictBadgeEl.classList.add("badge-low");
  }
  verdictBadgeEl.textContent = verdict;
}

function renderResult(data) {
  errorBox.classList.add("hidden");

  applyVerdictBadge(data.verdict || "Low Risk");
  scoreTextEl.textContent = `Risk Score: ${Number(data.score ?? 0)} / 100`;
  safetyTipEl.textContent = data.safety_tip || "";

  const disclaimer = data.disclaimer || "Heuristic check, not a guarantee.";
  heuristicNoteEl.textContent = `Note: FrostGuard is a heuristic tool. ${disclaimer}`;

  clearList(urlsList);
  const urls = Array.isArray(data.extracted_urls) ? data.extracted_urls : [];
  if (urls.length > 0) {
    urls.forEach((u) => {
      const li = document.createElement("li");
      const code = document.createElement("code");
      code.textContent = String(u);
      li.appendChild(code);
      urlsList.appendChild(li);
    });
    urlsSection.classList.remove("hidden");
  } else {
    urlsSection.classList.add("hidden");
  }

  clearList(flagsList);
  const flags = Array.isArray(data.flags) ? data.flags : [];
  if (flags.length > 0) {
    flags.forEach((flag) => {
      const li = document.createElement("li");
      li.textContent = `${flag.label} (+${flag.points})`;
      flagsList.appendChild(li);
    });
    flagsSection.classList.remove("hidden");
  } else {
    flagsSection.classList.add("hidden");
  }

  resultBox.classList.remove("hidden");
}

function friendlyHttpError(status, bodyError) {
  if (status === 429) {
    return "Too many checks right now. Please wait a few seconds and try again.";
  }
  if (status === 400) {
    return bodyError || "Please enter a valid URL or message (up to 2000 characters).";
  }
  if (status >= 500) {
    return "The analysis service ran into a temporary server issue. Please try again.";
  }
  return bodyError || `Unexpected error (HTTP ${status}).`;
}

document.querySelectorAll(".sample-btn").forEach((btn) => {
  btn.addEventListener("click", () => {
    inputEl.value = btn.getAttribute("data-sample") || "";
    updateCharCount();
    inputEl.focus();
  });
});

inputEl.addEventListener("input", updateCharCount);
updateCharCount();

form.addEventListener("submit", async (event) => {
  event.preventDefault();
  const rawInput = inputEl.value;
  if (!rawInput.trim()) {
    showError("Please enter a URL or message to analyze.");
    return;
  }

  analyzeBtn.disabled = true;
  analyzeBtn.textContent = "Analyzing...";

  try {
    const response = await fetch(API_URL, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ input: rawInput, input_type: "auto" }),
    });

    let payload = {};
    try {
      payload = await response.json();
    } catch {
      payload = {};
    }

    if (!response.ok) {
      showError(friendlyHttpError(response.status, payload.error));
      return;
    }

    renderResult(payload);
  } catch {
    showError("Network error: unable to reach the FrostGuard API. Check your connection or API URL.");
  } finally {
    analyzeBtn.disabled = false;
    analyzeBtn.textContent = "Analyze Risk";
  }
});
