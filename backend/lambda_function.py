"""AWS Lambda entrypoint for FrostGuard HTTP API v2 integration."""

from __future__ import annotations

import base64
import binascii
import json
import os

from detector import analyze

MAX_INPUT_LENGTH = 2000
ALLOWED_INPUT_TYPES = frozenset({"auto", "url", "message"})


def _json_response(status_code: int, payload: dict[str, object]) -> dict[str, object]:
    headers = {"Content-Type": "application/json"}
    # On AWS HTTP API v2, CORS is handled by API Gateway; ALLOWED_ORIGIN is optional for REST API v1/LocalStack.
    allowed_origin = os.environ.get("ALLOWED_ORIGIN", "").strip()
    if allowed_origin:
        headers["Access-Control-Allow-Origin"] = allowed_origin
    return {
        "statusCode": status_code,
        "headers": headers,
        "body": json.dumps(payload),
    }


def _decode_body(event: dict[str, object]) -> tuple[dict[str, object] | None, str | None]:
    raw_body = event.get("body")
    if not isinstance(raw_body, str) or not raw_body.strip():
        return None, "Request body must be a non-empty JSON object."

    if event.get("isBase64Encoded") is True:
        try:
            raw_body = base64.b64decode(raw_body, validate=True).decode("utf-8")
        except (binascii.Error, ValueError, UnicodeDecodeError):
            return None, "Invalid base64-encoded request body."

    try:
        parsed = json.loads(raw_body)
    except (json.JSONDecodeError, TypeError):
        return None, "Request body must be valid JSON."

    if not isinstance(parsed, dict):
        return None, "JSON body must be an object."

    return parsed, None


def lambda_handler(event, context):
    """Handle API Gateway HTTP API POST /analyze requests safely."""
    try:
        safe_event = event if isinstance(event, dict) else {}
        payload, err = _decode_body(safe_event)
        if err is not None or payload is None:
            return _json_response(400, {"error": err or "Invalid request."})

        raw_input = payload.get("input")
        if not isinstance(raw_input, str):
            return _json_response(400, {"error": "Field 'input' must be a string."})

        if not raw_input.strip():
            return _json_response(400, {"error": "Input cannot be empty."})

        if len(raw_input) > MAX_INPUT_LENGTH:
            return _json_response(
                400,
                {"error": f"Input cannot exceed {MAX_INPUT_LENGTH} characters."},
            )

        input_type = payload.get("input_type", "auto")
        if not isinstance(input_type, str) or input_type not in ALLOWED_INPUT_TYPES:
            return _json_response(
                400,
                {"error": "Field 'input_type' must be 'auto', 'url', or 'message'."},
            )

        result = analyze(raw_input, input_type=input_type)
        # Privacy: log only verdict and score; never log raw user input or event payloads.
        print(json.dumps({"verdict": result["verdict"], "score": result["score"]}))
        return _json_response(200, result)
    except Exception:
        return _json_response(
            500,
            {"error": "Internal server error while analyzing input."},
        )
