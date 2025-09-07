$loginBody = @{ username = 'admin'; password = 'password' } | ConvertTo-Json
try{
    $loginResp = Invoke-RestMethod -Uri 'http://127.0.0.1:5000/auth/login' -Method Post -Body $loginBody -ContentType 'application/json' -TimeoutSec 5
    Write-Host "Login response:" ($loginResp | ConvertTo-Json -Depth 3)
} catch { Write-Host "Login failed:" $_.Exception.Message; exit 1 }
$token = $loginResp.access_token
Write-Host "token length:" $token.Length
try{
    $com = Invoke-RestMethod -Uri 'http://127.0.0.1:5000/comidas' -Method Get -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 5
    Write-Host "comidas response:" ($com | ConvertTo-Json -Depth 3)
} catch { Write-Host "Authorized comidas failed:" $_.Exception.Message }
