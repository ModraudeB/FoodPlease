$envPath = "C:\Users\Eduardo\Documents\FoodPlease\postman_environment.json"
if(-not (Test-Path $envPath)){
    Write-Host "ENV not found: $envPath"
    exit 1
}
$json = Get-Content $envPath -Raw | ConvertFrom-Json
$base = ($json.values | Where-Object { $_.key -eq 'baseUrl' }).value
$token = ($json.values | Where-Object { $_.key -eq 'access_token' }).value
Write-Host "baseUrl: $base"
Write-Host "access_token present: " + (![string]::IsNullOrWhiteSpace($token))
Write-Host "---- Local: GET http://127.0.0.1:5000/comidas ----"
try{
    $resp = Invoke-RestMethod -Uri 'http://127.0.0.1:5000/comidas' -Method Get -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 10
    Write-Host "Local response (JSON):"
    $resp | ConvertTo-Json -Depth 4 | Write-Host
} catch {
    Write-Host "Local request failed: " $_.Exception.Message
    if ($_.Exception.Response) {
        try {
            $s = $_.Exception.Response.GetResponseStream()
            $reader = New-Object System.IO.StreamReader($s)
            $body = $reader.ReadToEnd()
            Write-Host "Local error body:" $body
        } catch {}
    }
}
if (![string]::IsNullOrWhiteSpace($base)) {
    Write-Host "---- Public: GET $base/comidas ----"
    try{
        $resp2 = Invoke-RestMethod -Uri ($base.TrimEnd('/') + '/comidas') -Method Get -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 10
        Write-Host "Public response (JSON):"
        $resp2 | ConvertTo-Json -Depth 4 | Write-Host
    } catch {
        Write-Host "Public request failed: " $_.Exception.Message
        if ($_.Exception.Response) {
            try {
                $s2 = $_.Exception.Response.GetResponseStream()
                $reader2 = New-Object System.IO.StreamReader($s2)
                $body2 = $reader2.ReadToEnd()
                Write-Host "Public error body:" $body2
            } catch {}
        }
    }
} else {
    Write-Host "No baseUrl set in environment; skipping public test."
}
