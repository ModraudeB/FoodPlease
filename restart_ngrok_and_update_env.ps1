# Restart ngrok, update postman_environment.json safely, and test public endpoints
$project = 'C:\Users\Eduardo\Documents\FoodPlease'
$envPath = Join-Path $project 'postman_environment.json'
if (-not (Test-Path $envPath)) { Write-Host "postman_environment.json not found at $envPath"; exit 1 }
# Backup current env
Copy-Item -Path $envPath -Destination ($envPath + '.bak') -Force
Write-Host "Backed up environment to $envPath.bak"

# Stop existing ngrok processes if any
$existing = Get-Process -Name ngrok -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host "Stopping existing ngrok processes: $($existing.Id -join ', ')"
    $existing | Stop-Process -Force
    Start-Sleep -Milliseconds 500
}

# Start ngrok
Write-Host "Starting ngrok http 5000..."
$proc = Start-Process -FilePath 'ngrok' -ArgumentList 'http 5000' -WorkingDirectory $project -NoNewWindow -PassThru

# Poll ngrok API for tunnels
$api = 'http://127.0.0.1:4040/api/tunnels'
$tunnels = $null
for ($i=0; $i -lt 30; $i++){
    try{
        $tunnels = Invoke-RestMethod -Uri $api -TimeoutSec 2
        if ($tunnels -and $tunnels.tunnels){ break }
    } catch {}
    Start-Sleep -Seconds 1
}
if (-not $tunnels -or -not $tunnels.tunnels){ Write-Host 'ngrok API did not return tunnels in time.'; exit 2 }
$pub = $tunnels.tunnels | Where-Object { $_.proto -eq 'https' } | Select-Object -First 1
if (-not $pub){ Write-Host 'No https tunnel found'; exit 3 }
$publicUrl = $pub.public_url
Write-Host "ngrok public url: $publicUrl"

# Obtain fresh token from local backend
$token = ''
try{
    $loginBody = @{ username = 'admin'; password = 'password' } | ConvertTo-Json
    $loginResp = Invoke-RestMethod -Uri 'http://127.0.0.1:5000/auth/login' -Method Post -Body $loginBody -ContentType 'application/json' -TimeoutSec 5
    $token = $loginResp.access_token
    Write-Host "Obtained token length: $($token.Length)"
} catch { Write-Host 'Failed to obtain token from local backend:' $_.Exception.Message }

# Load env and update only baseUrl and access_token (preserve other keys)
$j = Get-Content $envPath -Raw | ConvertFrom-Json
$foundBase = $false; $foundToken = $false
foreach ($v in $j.values){
    if ($v.key -eq 'baseUrl') { $v.value = $publicUrl; $foundBase = $true }
    if ($v.key -eq 'access_token' -and $token) { $v.value = $token; $foundToken = $true }
}
if (-not $foundBase){ $j.values += @{ key='baseUrl'; value=$publicUrl; enabled=$true } }
if (-not $foundToken -and $token){ $j.values += @{ key='access_token'; value=$token; enabled=$true } }
$j | ConvertTo-Json -Depth 10 | Set-Content $envPath
Write-Host 'Updated postman_environment.json with new baseUrl and access_token (if obtained)'

# Test public endpoints
try{
    $sw = Invoke-RestMethod -Uri ($publicUrl.TrimEnd('/') + '/swagger.json') -Method Get -TimeoutSec 5
    Write-Host "Public swagger OK (keys):" ($sw | Get-Member -MemberType NoteProperty | Select-Object -ExpandProperty Name -First 5) -NoNewline; Write-Host
} catch { Write-Host 'Public swagger failed:' $_.Exception.Message }

if ($token){
    try{
        $resp = Invoke-RestMethod -Uri ($publicUrl.TrimEnd('/') + '/comidas') -Method Get -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 5
        if ($resp -is [string]){
            Write-Host 'Public /comidas returned string output (likely HTML). Showing first 512 chars:'
            Write-Host ($resp.Substring(0,[Math]::Min(512,$resp.Length)))
        } else {
            Write-Host 'Public /comidas JSON response:' ($resp | ConvertTo-Json -Depth 4)
        }
    } catch { Write-Host 'Public /comidas failed:' $_.Exception.Message }
} else {
    Write-Host 'Skipping public /comidas test because token missing.'
}

Write-Host "ngrok PID: $($proc.Id)"
