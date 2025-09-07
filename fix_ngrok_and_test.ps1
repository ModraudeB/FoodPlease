# Check public swagger; if fails, restart ngrok with host-header=localhost and retry. Update postman_environment.json if public_url changes.
$proj = 'C:\Users\Eduardo\Documents\FoodPlease'
$envPath = Join-Path $proj 'postman_environment.json'
if (-not (Test-Path $envPath)) { Write-Host "ENV not found: $envPath"; exit 1 }
$j = Get-Content $envPath -Raw | ConvertFrom-Json
$baseEntry = $j.values | Where-Object { $_.key -eq 'baseUrl' }
$base = if ($baseEntry) { $baseEntry.value } else { '' }
Write-Host "Current baseUrl: $base"
function Test-PublicSwagger($url){
    try{
        $s = Invoke-RestMethod -Uri ($url.TrimEnd('/') + '/swagger.json') -TimeoutSec 5
        Write-Host "PUBLIC_OK"
        return $true
    } catch {
        Write-Host "PUBLIC_FAIL: " $_.Exception.Message
        return $false
    }
}
if ($base -and (Test-PublicSwagger $base)) { Write-Host 'Public swagger already OK; no change.'; exit 0 }
Write-Host 'Public swagger failed or baseUrl empty — restarting ngrok with --host-header=localhost'
# Stop existing ngrok
Get-Process -Name ngrok -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "Stopping ngrok PID: $($_.Id)"; Stop-Process -Id $_.Id -Force }
Start-Sleep -Seconds 1
# Start ngrok
$p = Start-Process -FilePath 'ngrok' -ArgumentList 'http 5000 --host-header=localhost' -WorkingDirectory $proj -PassThru
Write-Host "Started ngrok PID: $($p.Id)"
# Poll API
$api = 'http://127.0.0.1:4040/api/tunnels'
$tunnels = $null
for ($i=0; $i -lt 20; $i++){
    try{
        $tunnels = Invoke-RestMethod -Uri $api -TimeoutSec 2
        if ($tunnels -and $tunnels.tunnels){ break }
    } catch {}
    Start-Sleep -Seconds 1
}
if (-not $tunnels -or -not $tunnels.tunnels){ Write-Host 'ngrok API did not return tunnels in time.'; exit 2 }
$https = $tunnels.tunnels | Where-Object { $_.proto -eq 'https' } | Select-Object -First 1
if (-not $https){ Write-Host 'No https tunnel found'; exit 3 }
$newPublic = $https.public_url
Write-Host "ngrok public: $newPublic"
# Update env if changed
if (-not $base -or $base -ne $newPublic){
    if ($baseEntry) { $baseEntry.value = $newPublic } else { $j.values += @{ key='baseUrl'; value=$newPublic; enabled=$true } }
    $j | ConvertTo-Json -Depth 10 | Set-Content $envPath
    Write-Host "Updated postman_environment.json baseUrl => $newPublic"
} else { Write-Host 'baseUrl unchanged.' }
# Test public swagger now
if (Test-PublicSwagger $newPublic){ Write-Host 'SUCCESS: public swagger reachable.'; exit 0 } else { Write-Host 'FAIL: public swagger still not reachable.'; exit 4 }
