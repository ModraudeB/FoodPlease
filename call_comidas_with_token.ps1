try{
    $login = Invoke-RestMethod -Uri 'http://127.0.0.1:5000/auth/login' -Method Post -Body (ConvertTo-Json @{ username='admin'; password='password'}) -ContentType 'application/json' -TimeoutSec 5
    Write-Host "got token len: $($login.access_token.Length)"
    $resp = Invoke-RestMethod -Uri 'http://127.0.0.1:5000/comidas' -Method Get -Headers @{ Authorization = "Bearer $($login.access_token)" } -TimeoutSec 5
    Write-Host "comidas response:" ($resp | ConvertTo-Json -Depth 3)
} catch { Write-Host 'error:' $_.Exception.Message }
