$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$env:AWS_ACCESS_KEY_ID = "test"
$env:AWS_SECRET_ACCESS_KEY = "test"
$env:AWS_DEFAULT_REGION = "ap-south-1"

$Endpoint = "http://localhost:4566"
$Region = "ap-south-1"
$BucketName = "frostguard-winter-2026"
$SiteUrl = "http://$BucketName.s3-website.localhost.localstack.cloud:4566"
$RepoRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

$AwsCmd = Get-Command aws -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source
if (-not $AwsCmd) {
    $FallbackAws = Join-Path $env:LOCALAPPDATA "Programs\Amazon\AWSCLIV2\aws.exe"
    if (Test-Path $FallbackAws) {
        $AwsCmd = $FallbackAws
    } else {
        throw "AWS CLI ('aws') not found in PATH."
    }
}

function Write-Utf8NoBom([string]$Path, [string]$Text) {
    [System.IO.File]::WriteAllText($Path, $Text, $Utf8NoBom)
}

function Invoke-Aws([string[]]$AwsArgs) {
    $output = & $AwsCmd --endpoint-url $Endpoint @AwsArgs
    if ($LASTEXITCODE -ne 0) {
        throw "AWS CLI failed ($LASTEXITCODE): aws $($AwsArgs -join ' ')"
    }
    return $output
}

function Test-Aws([string[]]$AwsArgs) {
    $prevPref = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $AwsCmd --endpoint-url $Endpoint @AwsArgs 1>$null 2>$null
        return ($LASTEXITCODE -eq 0)
    } finally {
        $ErrorActionPreference = $prevPref
    }
}

Write-Host "Waiting for LocalStack at $Endpoint..."
$ready = $false
for ($i = 0; $i -lt 30; $i++) {
    try {
        $health = Invoke-RestMethod -Uri "http://127.0.0.1:4566/_localstack/health" -TimeoutSec 5
        if ($health.services.lambda -in @("available", "running") -and
            $health.services.apigateway -in @("available", "running") -and
            $health.services.s3 -in @("available", "running")) {
            $ready = $true
            break
        }
    } catch {
        # LocalStack still starting
    }
    Start-Sleep -Seconds 2
}
if (-not $ready) {
    throw "LocalStack did not become ready at $Endpoint within 60 seconds."
}

& (Join-Path $RepoRoot "build_zip.ps1")
$ZipPath = Join-Path $RepoRoot "frostguard-lambda.zip"

$TempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("frostguard-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $TempDir | Out-Null

try {
    $TrustPolicyPath = Join-Path $TempDir "trust-policy.json"
    Write-Utf8NoBom $TrustPolicyPath @'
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
'@

    $RoleName = "frostguard-lambda-role"
    $RoleArn = "arn:aws:iam::000000000000:role/$RoleName"
    if (-not (Test-Aws @("iam", "get-role", "--role-name", $RoleName))) {
        Invoke-Aws @("iam", "create-role", "--role-name", $RoleName, "--assume-role-policy-document", "file://$($TrustPolicyPath -replace '\\','/')") | Out-Null
    }
    Invoke-Aws @("iam", "attach-role-policy", "--role-name", $RoleName, "--policy-arn", "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole") | Out-Null

    $LambdaEnvPath = Join-Path $TempDir "lambda-env.json"
    Write-Utf8NoBom $LambdaEnvPath @"
{
  "Variables": {
    "ALLOWED_ORIGIN": "$SiteUrl"
  }
}
"@

    $FuncName = "FrostGuardAnalyzer"
    if (-not (Test-Aws @("lambda", "get-function", "--function-name", $FuncName))) {
        Invoke-Aws @(
            "lambda", "create-function",
            "--function-name", $FuncName,
            "--runtime", "python3.12",
            "--role", $RoleArn,
            "--handler", "lambda_function.lambda_handler",
            "--zip-file", "fileb://$ZipPath",
            "--timeout", "5",
            "--memory-size", "128",
            "--environment", "file://$($LambdaEnvPath -replace '\\','/')"
        ) | Out-Null
        Invoke-Aws @("lambda", "wait", "function-active-v2", "--function-name", $FuncName) | Out-Null
    } else {
        Invoke-Aws @("lambda", "update-function-code", "--function-name", $FuncName, "--zip-file", "fileb://$ZipPath") | Out-Null
        Invoke-Aws @("lambda", "wait", "function-updated-v2", "--function-name", $FuncName) | Out-Null
        Invoke-Aws @(
            "lambda", "update-function-configuration",
            "--function-name", $FuncName,
            "--timeout", "5",
            "--memory-size", "128",
            "--environment", "file://$($LambdaEnvPath -replace '\\','/')"
        ) | Out-Null
        Invoke-Aws @("lambda", "wait", "function-updated-v2", "--function-name", $FuncName) | Out-Null
    }

    $apis = ((Invoke-Aws @("apigateway", "get-rest-apis", "--output", "json")) -join "`n" | ConvertFrom-Json).items
    $existingApi = $apis | Where-Object { $_.name -eq "FrostGuardAPI" } | Select-Object -First 1
    if ($existingApi) {
        $ApiId = $existingApi.id
    } else {
        $ApiId = ((Invoke-Aws @("apigateway", "create-rest-api", "--name", "FrostGuardAPI", "--output", "json")) -join "`n" | ConvertFrom-Json).id
    }

    $resources = ((Invoke-Aws @("apigateway", "get-resources", "--rest-api-id", $ApiId, "--output", "json")) -join "`n" | ConvertFrom-Json).items
    $RootId = ($resources | Where-Object { $_.path -eq "/" } | Select-Object -First 1).id
    $AnalyzeRes = $resources | Where-Object { $_.path -eq "/analyze" } | Select-Object -First 1
    if ($AnalyzeRes) {
        $ResId = $AnalyzeRes.id
    } else {
        $ResId = ((Invoke-Aws @("apigateway", "create-resource", "--rest-api-id", $ApiId, "--parent-id", $RootId, "--path-part", "analyze", "--output", "json")) -join "`n" | ConvertFrom-Json).id
    }

    $LambdaUri = "arn:aws:apigateway:$Region`:lambda:path/2015-03-31/functions/arn:aws:lambda:$Region`:000000000000:function:$FuncName/invocations"
    Invoke-Aws @("apigateway", "put-method", "--rest-api-id", $ApiId, "--resource-id", $ResId, "--http-method", "POST", "--authorization-type", "NONE") | Out-Null
    Invoke-Aws @("apigateway", "put-integration", "--rest-api-id", $ApiId, "--resource-id", $ResId, "--http-method", "POST", "--type", "AWS_PROXY", "--integration-http-method", "POST", "--uri", $LambdaUri) | Out-Null

    $null = Test-Aws @(
        "lambda", "add-permission",
        "--function-name", $FuncName,
        "--statement-id", "apigw-invoke",
        "--action", "lambda:InvokeFunction",
        "--principal", "apigateway.amazonaws.com",
        "--source-arn", "arn:aws:execute-api:$Region`:000000000000:$ApiId/*/POST/analyze"
    )

    $OptMethodResp = Join-Path $TempDir "opt-method-resp.json"
    Write-Utf8NoBom $OptMethodResp @'
{
  "method.response.header.Access-Control-Allow-Headers": false,
  "method.response.header.Access-Control-Allow-Methods": false,
  "method.response.header.Access-Control-Allow-Origin": false
}
'@

    $OptReqTpl = Join-Path $TempDir "opt-req-tpl.json"
    Write-Utf8NoBom $OptReqTpl '{"application/json": "{\"statusCode\": 200}"}'

    $OptIntResp = Join-Path $TempDir "opt-int-resp.json"
    Write-Utf8NoBom $OptIntResp @"
{
  "method.response.header.Access-Control-Allow-Headers": "'Content-Type'",
  "method.response.header.Access-Control-Allow-Methods": "'POST,OPTIONS'",
  "method.response.header.Access-Control-Allow-Origin": "'$SiteUrl'"
}
"@

    Invoke-Aws @("apigateway", "put-method", "--rest-api-id", $ApiId, "--resource-id", $ResId, "--http-method", "OPTIONS", "--authorization-type", "NONE") | Out-Null
    Invoke-Aws @("apigateway", "put-method-response", "--rest-api-id", $ApiId, "--resource-id", $ResId, "--http-method", "OPTIONS", "--status-code", "200", "--response-parameters", "file://$($OptMethodResp -replace '\\','/')") | Out-Null
    Invoke-Aws @("apigateway", "put-integration", "--rest-api-id", $ApiId, "--resource-id", $ResId, "--http-method", "OPTIONS", "--type", "MOCK", "--request-templates", "file://$($OptReqTpl -replace '\\','/')") | Out-Null
    Invoke-Aws @("apigateway", "put-integration-response", "--rest-api-id", $ApiId, "--resource-id", $ResId, "--http-method", "OPTIONS", "--status-code", "200", "--response-parameters", "file://$($OptIntResp -replace '\\','/')") | Out-Null

    Invoke-Aws @("apigateway", "create-deployment", "--rest-api-id", $ApiId, "--stage-name", "prod") | Out-Null
    Invoke-Aws @("apigateway", "update-stage", "--rest-api-id", $ApiId, "--stage-name", "prod", "--patch-operations", "op=replace,path=/*/*/throttling/rateLimit,value=5", "op=replace,path=/*/*/throttling/burstLimit,value=10") | Out-Null

    $ApiUrl = "$Endpoint/restapis/$ApiId/prod/_user_request_/analyze"

    if (-not (Test-Aws @("s3api", "head-bucket", "--bucket", $BucketName))) {
        Invoke-Aws @("s3api", "create-bucket", "--bucket", $BucketName, "--create-bucket-configuration", "LocationConstraint=$Region") | Out-Null
    }

    Invoke-Aws @("s3api", "put-public-access-block", "--bucket", $BucketName, "--public-access-block-configuration", "BlockPublicAcls=false,IgnorePublicAcls=false,BlockPublicPolicy=false,RestrictPublicBuckets=false") | Out-Null

    $S3PolicyPath = Join-Path $TempDir "s3-policy.json"
    Write-Utf8NoBom $S3PolicyPath @"
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::$BucketName/*"
    }
  ]
}
"@
    Invoke-Aws @("s3api", "put-bucket-policy", "--bucket", $BucketName, "--policy", "file://$($S3PolicyPath -replace '\\','/')") | Out-Null
    Invoke-Aws @("s3", "website", "s3://$BucketName/", "--index-document", "index.html") | Out-Null

    $TempAppJs = Join-Path $TempDir "app.js"
    $AppJsContent = Get-Content -Path (Join-Path $RepoRoot "frontend\app.js") -Raw
    $AppJsContent = $AppJsContent -replace 'const API_URL = "[^"]+";', "const API_URL = `"$ApiUrl`";"
    Write-Utf8NoBom $TempAppJs $AppJsContent

    Invoke-Aws @("s3", "cp", (Join-Path $RepoRoot "frontend\index.html"), "s3://$BucketName/index.html", "--content-type", "text/html") | Out-Null
    Invoke-Aws @("s3", "cp", (Join-Path $RepoRoot "frontend\styles.css"), "s3://$BucketName/styles.css", "--content-type", "text/css") | Out-Null
    Invoke-Aws @("s3", "cp", $TempAppJs, "s3://$BucketName/app.js", "--content-type", "application/javascript") | Out-Null

    Write-Host ""
    Write-Host "LocalStack deployment complete!"
    Write-Host "Website URL: $SiteUrl"
    Write-Host "API URL:     $ApiUrl"
}
finally {
    if (Test-Path $TempDir) {
        Remove-Item -Path $TempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
