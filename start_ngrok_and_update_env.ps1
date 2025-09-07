# Start ngrok, update postman_environment.json with public URL and a fresh token
$project = 'C:\Users\Eduardo\Documents\FoodPlease'
$ngrok = 'ngrok'
Write-Host "Starting ngrok http 5000..."
$proc = Start-Process -FilePath $ngrok -ArgumentList 'http 5000' -WorkingDirectory $project -NoNewWindow -PassThru
$api = 'http://127.0.0.1:4040/api/tunnels'
$tunnels = $null
for ($i=0; $i -lt 30; $i++){
    try{
        $tunnels = Invoke-RestMethod -Uri $api -TimeoutSec 2
        if ($tunnels -and $tunnels.tunnels){ break }
    } catch {}
    Start-Sleep -Seconds 1
}
if (-not $tunnels -or -not $tunnels.tunnels){ Write-Host 'ngrok API did not return tunnels in time.'; exit 1 }
$pub = $tunnels.tunnels | Where-Object { $_.proto -eq 'https' } | Select-Object -First 1
if (-not $pub){ Write-Host 'No https tunnel found'; exit 1 }
$publicUrl = $pub.public_url
Write-Host "ngrok public url: $publicUrl"

# Obtain fresh token from local backend
try{
    $loginBody = @{ username = 'admin'; password = 'password' } | ConvertTo-Json
    $loginResp = Invoke-RestMethod -Uri 'http://127.0.0.1:5000/auth/login' -Method Post -Body $loginBody -ContentType 'application/json' -TimeoutSec 5
    $token = $loginResp.access_token
    Write-Host "Obtained token length: $($token.Length)"
} catch { Write-Host 'Failed to obtain token from local backend:' $_.Exception.Message; $token = '' }

# Update postman_environment.json
$envPath = Join-Path $project 'postman_environment.json'
if (-not (Test-Path $envPath)){ Write-Host 'postman_environment.json not found'; exit 1 }
$j = Get-Content $envPath -Raw | ConvertFrom-Json
foreach ($v in $j.values){
    if ($v.key -eq 'baseUrl') { $v.value = $publicUrl }
    if ($v.key -eq 'access_token' -and $token) { $v.value = $token }
}
$j | ConvertTo-Json -Depth 10 | Set-Content $envPath
Write-Host 'Updated postman_environment.json with new baseUrl and access_token (if obtained)'

# Test public endpoint
if ($token){
    try{
        $resp = Invoke-RestMethod -Uri ($publicUrl.TrimEnd('/') + '/comidas') -Method Get -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 5
        Write-Host 'Public /comidas response:' ($resp | ConvertTo-Json -Depth 3)
    } catch { Write-Host 'Public /comidas failed:' $_.Exception.Message }
} else {
    Write-Host 'Skipping public /comidas test because token missing.'
}
Write-Host "ngrok PID: $($proc.Id)"
