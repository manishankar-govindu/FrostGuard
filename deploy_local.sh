#!/usr/bin/env bash
set -euo pipefail

export AWS_ACCESS_KEY_ID="test"
export AWS_SECRET_ACCESS_KEY="test"
export AWS_DEFAULT_REGION="ap-south-1"

ENDPOINT="http://localhost:4566"
REGION="ap-south-1"
BUCKET_NAME="frostguard-winter-2026"
SITE_URL="http://${BUCKET_NAME}.s3-website.localhost.localstack.cloud:4566"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Waiting for LocalStack at ${ENDPOINT}..."
READY=0
for _ in $(seq 1 30); do
  if curl -sf "${ENDPOINT}/_localstack/health" | grep -q '"lambda": "available"'; then
    READY=1
    break
  fi
  sleep 2
done
if [ "$READY" -ne 1 ]; then
  echo "LocalStack did not become ready at ${ENDPOINT} within 60 seconds." >&2
  exit 1
fi

ZIP_PATH="${REPO_ROOT}/frostguard-lambda.zip"
rm -f "${ZIP_PATH}"
python3 - <<PY
import pathlib, zipfile
repo = pathlib.Path("${REPO_ROOT}")
with zipfile.ZipFile("${ZIP_PATH}", "w", zipfile.ZIP_DEFLATED) as zf:
    for name in ("lambda_function.py", "detector.py", "rules.py"):
        zf.write(repo / "backend" / name, arcname=name)
PY

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

cat > "${TMP_DIR}/trust-policy.json" <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Service": "lambda.amazonaws.com" },
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

ROLE_NAME="frostguard-lambda-role"
ROLE_ARN="arn:aws:iam::000000000000:role/${ROLE_NAME}"
if ! aws --endpoint-url "${ENDPOINT}" iam get-role --role-name "${ROLE_NAME}" >/dev/null 2>&1; then
  aws --endpoint-url "${ENDPOINT}" iam create-role \
    --role-name "${ROLE_NAME}" \
    --assume-role-policy-document "file://${TMP_DIR}/trust-policy.json" >/dev/null
fi
aws --endpoint-url "${ENDPOINT}" iam attach-role-policy \
  --role-name "${ROLE_NAME}" \
  --policy-arn "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole" >/dev/null

cat > "${TMP_DIR}/lambda-env.json" <<EOF
{"Variables": {"ALLOWED_ORIGIN": "${SITE_URL}"}}
EOF

FUNC_NAME="FrostGuardAnalyzer"
if ! aws --endpoint-url "${ENDPOINT}" lambda get-function --function-name "${FUNC_NAME}" >/dev/null 2>&1; then
  aws --endpoint-url "${ENDPOINT}" lambda create-function \
    --function-name "${FUNC_NAME}" \
    --runtime python3.12 \
    --role "${ROLE_ARN}" \
    --handler lambda_function.lambda_handler \
    --zip-file "fileb://${ZIP_PATH}" \
    --timeout 5 \
    --memory-size 128 \
    --environment "file://${TMP_DIR}/lambda-env.json" >/dev/null
  aws --endpoint-url "${ENDPOINT}" lambda wait function-active-v2 --function-name "${FUNC_NAME}"
else
  aws --endpoint-url "${ENDPOINT}" lambda update-function-code \
    --function-name "${FUNC_NAME}" \
    --zip-file "fileb://${ZIP_PATH}" >/dev/null
  aws --endpoint-url "${ENDPOINT}" lambda wait function-updated-v2 --function-name "${FUNC_NAME}"
  aws --endpoint-url "${ENDPOINT}" lambda update-function-configuration \
    --function-name "${FUNC_NAME}" \
    --timeout 5 \
    --memory-size 128 \
    --environment "file://${TMP_DIR}/lambda-env.json" >/dev/null
  aws --endpoint-url "${ENDPOINT}" lambda wait function-updated-v2 --function-name "${FUNC_NAME}"
fi

API_ID="$(aws --endpoint-url "${ENDPOINT}" apigateway get-rest-apis --query "items[?name=='FrostGuardAPI'].id | [0]" --output text)"
if [ -z "${API_ID}" ] || [ "${API_ID}" = "None" ]; then
  API_ID="$(aws --endpoint-url "${ENDPOINT}" apigateway create-rest-api --name "FrostGuardAPI" --query "id" --output text)"
fi

ROOT_ID="$(aws --endpoint-url "${ENDPOINT}" apigateway get-resources --rest-api-id "${API_ID}" --query "items[?path=='/'].id | [0]" --output text)"
RES_ID="$(aws --endpoint-url "${ENDPOINT}" apigateway get-resources --rest-api-id "${API_ID}" --query "items[?path=='/analyze'].id | [0]" --output text)"
if [ -z "${RES_ID}" ] || [ "${RES_ID}" = "None" ]; then
  RES_ID="$(aws --endpoint-url "${ENDPOINT}" apigateway create-resource --rest-api-id "${API_ID}" --parent-id "${ROOT_ID}" --path-part "analyze" --query "id" --output text)"
fi

LAMBDA_URI="arn:aws:apigateway:${REGION}:lambda:path/2015-03-31/functions/arn:aws:lambda:${REGION}:000000000000:function:${FUNC_NAME}/invocations"
aws --endpoint-url "${ENDPOINT}" apigateway put-method --rest-api-id "${API_ID}" --resource-id "${RES_ID}" --http-method POST --authorization-type NONE >/dev/null
aws --endpoint-url "${ENDPOINT}" apigateway put-integration --rest-api-id "${API_ID}" --resource-id "${RES_ID}" --http-method POST --type AWS_PROXY --integration-http-method POST --uri "${LAMBDA_URI}" >/dev/null

aws --endpoint-url "${ENDPOINT}" lambda add-permission \
  --function-name "${FUNC_NAME}" \
  --statement-id "apigw-invoke" \
  --action "lambda:InvokeFunction" \
  --principal "apigateway.amazonaws.com" \
  --source-arn "arn:aws:execute-api:${REGION}:000000000000:${API_ID}/*/POST/analyze" >/dev/null 2>&1 || true

cat > "${TMP_DIR}/opt-method-resp.json" <<'EOF'
{
  "method.response.header.Access-Control-Allow-Headers": false,
  "method.response.header.Access-Control-Allow-Methods": false,
  "method.response.header.Access-Control-Allow-Origin": false
}
EOF
echo '{"application/json": "{\"statusCode\": 200}"}' > "${TMP_DIR}/opt-req-tpl.json"
cat > "${TMP_DIR}/opt-int-resp.json" <<EOF
{
  "method.response.header.Access-Control-Allow-Headers": "'Content-Type'",
  "method.response.header.Access-Control-Allow-Methods": "'POST,OPTIONS'",
  "method.response.header.Access-Control-Allow-Origin": "'${SITE_URL}'"
}
EOF

aws --endpoint-url "${ENDPOINT}" apigateway put-method --rest-api-id "${API_ID}" --resource-id "${RES_ID}" --http-method OPTIONS --authorization-type NONE >/dev/null
aws --endpoint-url "${ENDPOINT}" apigateway put-method-response --rest-api-id "${API_ID}" --resource-id "${RES_ID}" --http-method OPTIONS --status-code 200 --response-parameters "file://${TMP_DIR}/opt-method-resp.json" >/dev/null
aws --endpoint-url "${ENDPOINT}" apigateway put-integration --rest-api-id "${API_ID}" --resource-id "${RES_ID}" --http-method OPTIONS --type MOCK --request-templates "file://${TMP_DIR}/opt-req-tpl.json" >/dev/null
aws --endpoint-url "${ENDPOINT}" apigateway put-integration-response --rest-api-id "${API_ID}" --resource-id "${RES_ID}" --http-method OPTIONS --status-code 200 --response-parameters "file://${TMP_DIR}/opt-int-resp.json" >/dev/null

aws --endpoint-url "${ENDPOINT}" apigateway create-deployment --rest-api-id "${API_ID}" --stage-name prod >/dev/null
aws --endpoint-url "${ENDPOINT}" apigateway update-stage --rest-api-id "${API_ID}" --stage-name prod --patch-operations "op=replace,path=/*/*/throttling/rateLimit,value=5" "op=replace,path=/*/*/throttling/burstLimit,value=10" >/dev/null

API_URL="${ENDPOINT}/restapis/${API_ID}/prod/_user_request_/analyze"

if ! aws --endpoint-url "${ENDPOINT}" s3api head-bucket --bucket "${BUCKET_NAME}" >/dev/null 2>&1; then
  aws --endpoint-url "${ENDPOINT}" s3api create-bucket --bucket "${BUCKET_NAME}" --create-bucket-configuration "LocationConstraint=${REGION}" >/dev/null
fi
aws --endpoint-url "${ENDPOINT}" s3api put-public-access-block --bucket "${BUCKET_NAME}" --public-access-block-configuration "BlockPublicAcls=false,IgnorePublicAcls=false,BlockPublicPolicy=false,RestrictPublicBuckets=false" >/dev/null

cat > "${TMP_DIR}/s3-policy.json" <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::${BUCKET_NAME}/*"
    }
  ]
}
EOF
aws --endpoint-url "${ENDPOINT}" s3api put-bucket-policy --bucket "${BUCKET_NAME}" --policy "file://${TMP_DIR}/s3-policy.json" >/dev/null
aws --endpoint-url "${ENDPOINT}" s3 website "s3://${BUCKET_NAME}/" --index-document "index.html" >/dev/null

python3 - <<PY
import pathlib, re
src = pathlib.Path("${REPO_ROOT}/frontend/app.js").read_text(encoding="utf-8")
updated = re.sub(r'const API_URL = "[^"]+";', 'const API_URL = "${API_URL}";', src, count=1)
pathlib.Path("${TMP_DIR}/app.js").write_text(updated, encoding="utf-8")
PY

aws --endpoint-url "${ENDPOINT}" s3 cp "${REPO_ROOT}/frontend/index.html" "s3://${BUCKET_NAME}/index.html" --content-type "text/html" >/dev/null
aws --endpoint-url "${ENDPOINT}" s3 cp "${REPO_ROOT}/frontend/styles.css" "s3://${BUCKET_NAME}/styles.css" --content-type "text/css" >/dev/null
aws --endpoint-url "${ENDPOINT}" s3 cp "${TMP_DIR}/app.js" "s3://${BUCKET_NAME}/app.js" --content-type "application/javascript" >/dev/null

echo ""
echo "LocalStack deployment complete!"
echo "Website URL: ${SITE_URL}"
echo "API URL:     ${API_URL}"
