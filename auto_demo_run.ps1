# Auto API demo: login -> list -> create -> get -> put -> delete
$proj = 'C:\Users\Eduardo\Documents\FoodPlease'
$envPath = Join-Path $proj 'postman_environment.json'
$outPath = Join-Path $proj 'auto_demo_results.json'
if (-not (Test-Path $envPath)) { Write-Host "ENV not found: $envPath"; exit 1 }
$j = Get-Content $envPath -Raw | ConvertFrom-Json
$baseEntry = $j.values | Where-Object { $_.key -eq 'baseUrl' }
$base = if ($baseEntry) { $baseEntry.value } else { 'http://127.0.0.1:5000' }
Write-Host "Using baseUrl: $base"
$results = [ordered]@{
    timestamp = (Get-Date).ToString('o')
    baseUrl = $base
    steps = @()
}
function Add-Step($name, $ok, $statusCode, $body){ $results.steps += @{ name=$name; ok=$ok; statusCode=$statusCode; body=$body } }

# Helper for requests
function Safe-Request($method, $url, $bodyObj,$headers){
    try{
        if ($bodyObj) { $body = $bodyObj | ConvertTo-Json -Depth 10 } else { $body = $null }
        $opts = @{ Uri = $url; Method = $method; TimeoutSec = 15 }
        if ($body) { $opts['Body'] = $body; $opts['ContentType']='application/json' }
        if ($headers) { $opts['Headers']=$headers }
        $resp = Invoke-RestMethod @opts -ErrorAction Stop
        return @{ success=$true; code=200; body=$resp }
    } catch {
        $errMsg = $_.Exception.Message
        $code = $null
        try{ if ($_.Exception.Response) { $code = $_.Exception.Response.StatusCode.Value__ } } catch {}
        return @{ success=$false; code=$code; error=$errMsg }
    }
}

# Return body when present, otherwise error string (for logging)
function BodyOrError($resp){
    if ($null -ne $resp.body) { return $resp.body }
    if ($null -ne $resp.error) { return $resp.error }
    return $null
}

# Log step to console in real time (short summary)
function Log-Step($name, $resp){
    Write-Host "--- Paso: $name ---" -ForegroundColor Cyan
    if ($null -eq $resp) { Write-Host "skipped" -ForegroundColor Yellow; Write-Host "---------------------`n"; return }
    if ($resp.success){
        Write-Host "OK - status: $($resp.code)" -ForegroundColor Green
        # Print a short body summary (safely)
        $bodyText = ''
        try {
            if ($resp.body -is [string]) { $bodyText = $resp.body }
            else { $bodyText = ($resp.body | ConvertTo-Json -Depth 2) }
        } catch { $bodyText = ($resp.body -as [string]) }
        if ($null -ne $bodyText) {
            if ($bodyText.Length -gt 800) { $bodyText = $bodyText.Substring(0,800) + '... (truncated)'}
            Write-Host $bodyText
        }
    } else {
        Write-Host "FAIL - status: $($resp.code)" -ForegroundColor Red
        Write-Host ($resp.error -as [string])
    }
    Write-Host "---------------------`n"
}

# 1) Login
$loginUrl = ($base.TrimEnd('/') + '/auth/login')
$loginBody = @{ username='admin'; password='password' }
$loginResp = Safe-Request -method 'Post' -url $loginUrl -bodyObj $loginBody -headers $null
Add-Step 'login' $loginResp.success $loginResp.code (BodyOrError $loginResp)
Log-Step 'login' $loginResp
$token = $null
if ($loginResp.success -and $loginResp.body.access_token){ $token = $loginResp.body.access_token }

# 2) GET /comidas (list)
$listUrl = ($base.TrimEnd('/') + '/comidas')
$hdr = if ($token) { @{ Authorization = "Bearer $token" } } else { $null }
$listResp = Safe-Request -method 'Get' -url $listUrl -bodyObj $null -headers $hdr
Add-Step 'list' $listResp.success $listResp.code (BodyOrError $listResp)
Log-Step 'list' $listResp

# 3) POST /comidas (create)
$createId = $null
$createBody = @{ name='Papas Fritas Auto'; price=3.5 }
$createResp = Safe-Request -method 'Post' -url $listUrl -bodyObj $createBody -headers $hdr
Add-Step 'create' $createResp.success $createResp.code (BodyOrError $createResp)
Log-Step 'create' $createResp
if ($createResp.success -and $createResp.body.id){ $createId = $createResp.body.id }

# 4) GET /comidas/{id}
if ($createId){
    $getUrl = ($base.TrimEnd('/') + "/comidas/$createId")
    $getResp = Safe-Request -method 'Get' -url $getUrl -bodyObj $null -headers $hdr
    Add-Step 'get' $getResp.success $getResp.code (BodyOrError $getResp)
    Log-Step 'get' $getResp
} else { Add-Step 'get' $false $null 'skipped - no id'; Log-Step 'get' $null }

# 5) PUT /comidas/{id}
if ($createId){
    $putUrl = ($base.TrimEnd('/') + "/comidas/$createId")
    $putBody = @{ price = 4.0 }
    $putResp = Safe-Request -method 'Put' -url $putUrl -bodyObj $putBody -headers $hdr
    Add-Step 'put' $putResp.success $putResp.code (BodyOrError $putResp)
    Log-Step 'put' $putResp
} else { Add-Step 'put' $false $null 'skipped - no id'; Log-Step 'put' $null }

# 6) DELETE /comidas/{id}
if ($createId){
    $delUrl = ($base.TrimEnd('/') + "/comidas/$createId")
    $delResp = Safe-Request -method 'Delete' -url $delUrl -bodyObj $null -headers $hdr
    Add-Step 'delete' $delResp.success $delResp.code (BodyOrError $delResp)
    Log-Step 'delete' $delResp
    # verify delete
    $verifyResp = Safe-Request -method 'Get' -url $delUrl -bodyObj $null -headers $hdr
    Add-Step 'verify_delete' $verifyResp.success $verifyResp.code (BodyOrError $verifyResp)
    Log-Step 'verify_delete' $verifyResp
} else { Add-Step 'delete' $false $null 'skipped - no id'; Add-Step 'verify_delete' $false $null 'skipped - no id'; Log-Step 'delete' $null; Log-Step 'verify_delete' $null }

# Save results
$resultsJson = $results | ConvertTo-Json -Depth 10
Set-Content -Path $outPath -Value $resultsJson
Write-Host "Wrote results to $outPath"

# Update environment: access_token and last_id
if ($token){
    $tokenEntry = $j.values | Where-Object { $_.key -eq 'access_token' }
    if ($tokenEntry){ $tokenEntry.value = $token } else { $j.values += @{ key='access_token'; value=$token; enabled=$true } }
}
if ($createId){
    $idEntry = $j.values | Where-Object { $_.key -eq 'last_id' }
    if ($idEntry){ $idEntry.value = $createId } else { $j.values += @{ key='last_id'; value=$createId; enabled=$true } }
}
$j | ConvertTo-Json -Depth 10 | Set-Content $envPath
Write-Host "Updated $envPath (access_token and last_id if available)"
