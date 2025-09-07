<#
run_demo.ps1
Automatiza los pasos para la demo y te notifica cuándo ejecutar cada petición en Postman.
Uso: ejecutar desde PowerShell (abrir como administrador si ejecutas emulador).
#>

Param(
    [switch]$Auto
)

$root = Split-Path -Parent $MyInvocation.MyCommand.Definition
Write-Host "Demo runner - repo root: $root`n" -ForegroundColor Cyan

# ---------------------------
# Helpers para Postman (NEW)
# ---------------------------
# Resolver rutas de Postman (ambient y colección), soportando el typo en 'enviroment'
$global:PostmanCollectionPath = Join-Path $root 'postman_collection.json'
$envPreferred = Join-Path $root 'postman_environment.json'
$envAlt       = Join-Path $root 'postman_enviroment.json' # soporte por si existe con typo
if (Test-Path $envPreferred) { $global:PostmanEnvPath = $envPreferred }
elseif (Test-Path $envAlt)   { $global:PostmanEnvPath = $envAlt }
else                         { $global:PostmanEnvPath = $envPreferred } # crear con nombre correcto

function Read-Json { param([string]$Path) if (Test-Path $Path) { Get-Content $Path -Raw | ConvertFrom-Json } else { $null } }
function Write-Json { param($Obj,[string]$Path) $Obj | ConvertTo-Json -Depth 100 | Set-Content $Path -Encoding UTF8 }

function Ensure-PostmanEnvironment {
    param([string]$Path)
    $env = Read-Json $Path
    if (-not $env) { $env = [pscustomobject]@{ name='FoodPlease Env'; values=@(); _postman_variable_scope='environment' } }
    $ensureKeys = @('baseUrl','access_token','refresh_token','last_id')
    foreach ($k in $ensureKeys) {
        $existing = $env.values | Where-Object { $_.key -eq $k } | Select-Object -First 1
        if (-not $existing) {
            $env.values += [pscustomobject]@{ key=$k; value=''; type='default'; enabled=$true }
        }
    }
    Write-Json $env $Path
}

function Set-PostmanEnvVars {
    param([string]$Path, [hashtable]$Vars)
    $env = Read-Json $Path
    if (-not $env) { Ensure-PostmanEnvironment -Path $Path; $env = Read-Json $Path }
    foreach ($kv in $Vars.GetEnumerator()) {
        $found = $env.values | Where-Object { $_.key -eq $kv.Key } | Select-Object -First 1
        if ($found) { $found.value = $kv.Value } else {
            $env.values += [pscustomobject]@{ key=$kv.Key; value=$kv.Value; type='default'; enabled=$true }
        }
    }
    Write-Json $env $Path
}

function Ensure-PostmanCollection {
    param([string]$Path)
    $col = Read-Json $Path
    if (-not $col) {
        $col = [pscustomobject]@{
            info = [pscustomobject]@{
                name = 'FoodPlease API'
                schema = 'https://schema.getpostman.com/json/collection/v2.1.0/collection.json'
            }
            item = @()
        }
    } elseif (-not $col.info) {
        $col | Add-Member -NotePropertyName info -NotePropertyValue ([pscustomobject]@{ name='FoodPlease API'; schema='https://schema.getpostman.com/json/collection/v2.1.0/collection.json' })
    }
    function Upsert-Item([string]$Name,[string]$Method,[string]$RawUrl,[hashtable]$Headers,[string]$BodyRaw) {
        $existing = $col.item | Where-Object { $_.name -eq $Name } | Select-Object -First 1
        $hdrArr = @()
        foreach ($h in $Headers.GetEnumerator()) { $hdrArr += [pscustomobject]@{ key=$h.Key; value=$h.Value } }
        $req = [pscustomobject]@{
            method = $Method
            header = $hdrArr
            url    = [pscustomobject]@{ raw = $RawUrl }
        }
        if ($BodyRaw) {
            $req | Add-Member -NotePropertyName body -NotePropertyValue ([pscustomobject]@{ mode='raw'; raw=$BodyRaw })
        }
        if ($existing) {
            $existing.request = $req
        } else {
            $col.item += [pscustomobject]@{ name = $Name; request = $req }
        }
    }
    Upsert-Item 'Login'              'POST'   '{{baseUrl}}/auth/login'          @{ 'Content-Type'='application/json' }                           '{ "username": "admin", "password": "password" }'
    Upsert-Item 'Refresh'            'POST'   '{{baseUrl}}/auth/refresh'        @{ 'Authorization'='Bearer {{refresh_token}}' }                 $null
    Upsert-Item 'Listar comidas'     'GET'    '{{baseUrl}}/comidas'              @{ 'Authorization'='Bearer {{access_token}}' }                  $null
    Upsert-Item 'Crear comida'       'POST'   '{{baseUrl}}/comidas'              @{ 'Authorization'='Bearer {{access_token}}'; 'Content-Type'='application/json' } '{ "name": "Papas Fritas", "price": 3.5 }'
    Upsert-Item 'Obtener comida'     'GET'    '{{baseUrl}}/comidas/{{last_id}}'  @{ 'Authorization'='Bearer {{access_token}}' }                  $null
    Upsert-Item 'Actualizar comida'  'PUT'    '{{baseUrl}}/comidas/{{last_id}}'  @{ 'Authorization'='Bearer {{access_token}}'; 'Content-Type'='application/json' } '{ "price": 4.0 }'
    Upsert-Item 'Eliminar comida'    'DELETE' '{{baseUrl}}/comidas/{{last_id}}'  @{ 'Authorization'='Bearer {{access_token}}' }                  $null
    Write-Json $col $Path
}

# Crear/actualizar archivos de Postman al inicio
Ensure-PostmanEnvironment -Path $global:PostmanEnvPath
Ensure-PostmanCollection  -Path $global:PostmanCollectionPath
# Inicializa baseUrl local por defecto (se sobrescribe con ngrok luego)
Set-PostmanEnvVars -Path $global:PostmanEnvPath -Vars @{ baseUrl = 'http://127.0.0.1:5000' }

function Wait-For-Url {
    param(
        [string]$Url,
        [int]$TimeoutSec = 30
    )
    $start = Get-Date
    while ((Get-Date) - $start -lt (New-TimeSpan -Seconds $TimeoutSec)) {
        try {
            $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
            if ($r.StatusCode -ge 200 -and $r.StatusCode -lt 400) {
                return $true
            }
        } catch { }
        Start-Sleep -Seconds 1
    }
    return $false
}

function Prompt-Continue {
    param([string]$Message)
    if ($Auto) {
        Write-Host "$Message (auto mode: continuando...)" -ForegroundColor DarkGray
    } else {
        Read-Host -Prompt $Message
    }
}

function Invoke-AutoApiDemo {
    param(
        [string]$BaseUrl,
        [string]$EnvPath
    )

    Write-Host "\n[AUTO] Ejecutando secuencia automática de API contra: $BaseUrl" -ForegroundColor Magenta
    $results = @{}

    # Helper to call API and capture result
    function CallApi($Method, $Path, $Body=$null, $Headers=@{}) {
        $uri = "$BaseUrl$Path"
        Write-Host "[AUTO] $Method $uri" -ForegroundColor Cyan
        try {
            if ($Body) {
                $bodyJson = $Body | ConvertTo-Json -Depth 10
                $response = Invoke-RestMethod -Uri $uri -Method $Method -Body $bodyJson -ContentType 'application/json' -Headers $Headers -ErrorAction Stop
            } else {
                $response = Invoke-RestMethod -Uri $uri -Method $Method -Headers $Headers -ErrorAction Stop
            }
            Write-Host "[AUTO] OK" -ForegroundColor Green
            return $response
        } catch {
            Write-Host "[AUTO] ERROR calling $uri : $_" -ForegroundColor Red
            return $null
        }
    }

    # 1) Login
    $loginBody = @{ username = 'admin'; password = 'password' }
    $loginResp = CallApi -Method 'Post' -Path '/auth/login' -Body $loginBody
    if ($null -ne $loginResp -and $loginResp.access_token) {
        $token = $loginResp.access_token
        $refresh = $loginResp.refresh_token
        Write-Host "[AUTO] access_token obtenido." -ForegroundColor Green
        if ($refresh) { Write-Host "[AUTO] refresh_token obtenido." -ForegroundColor DarkGreen }
        # Update environment file with tokens (si existen las keys)
        try {
            if (Test-Path $EnvPath) {
                # reemplazado por Set-PostmanEnvVars para asegurar claves y actualizar valores
                Set-PostmanEnvVars -Path $EnvPath -Vars (@{ access_token = $token } + $(if ($refresh) { @{ refresh_token = $refresh } } else { @{} }))
                Write-Host "[AUTO] environment actualizado con access_token y refresh_token (si aplica)." -ForegroundColor DarkGray
            }
        } catch { }
    } else { Write-Host "[AUTO] No se obtuvo token; abortando secuencia automática." -ForegroundColor Red; return }

    $authHeader = @{ Authorization = "Bearer $token" }
    $refreshHeader = @{
    }
    if ($refresh) { $refreshHeader = @{ Authorization = "Bearer $refresh" } }

    # 1b) Refresh (demostración)
    if ($refreshHeader.Count -gt 0) {
        $refreshResp = CallApi -Method 'Post' -Path '/auth/refresh' -Headers $refreshHeader
        if ($refreshResp -and $refreshResp.access_token) {
            $token = $refreshResp.access_token
            $authHeader = @{ Authorization = "Bearer $token" }
            try {
                if (Test-Path $EnvPath) {
                    Set-PostmanEnvVars -Path $EnvPath -Vars @{ access_token = $token }
                    Write-Host "[AUTO] environment actualizado con nuevo access_token (post-refresh)." -ForegroundColor DarkGray
                }
            } catch { }
        }
    }

    # 2) GET /comidas (listar)
    $listResp = CallApi -Method 'Get' -Path '/comidas' -Headers $authHeader
    $results.list = $listResp

    # 3) POST /comidas (crear)
    $createBody = @{ name = 'Papas Fritas Auto'; price = 3.5 }
    $createResp = CallApi -Method 'Post' -Path '/comidas' -Body $createBody -Headers $authHeader
    if ($createResp -and $createResp.id) {
        $newId = $createResp.id
        Write-Host "[AUTO] Recurso creado id=$newId" -ForegroundColor Green
        # store in env
        try {
            if (Test-Path $EnvPath) {
                Set-PostmanEnvVars -Path $EnvPath -Vars @{ last_id = "$newId" }
                Write-Host "[AUTO] environment actualizado con last_id." -ForegroundColor DarkGray
            }
        } catch { }
    }

    # 4) GET /comidas/{id}
    if ($newId) { $getResp = CallApi -Method 'Get' -Path "/comidas/$newId" -Headers $authHeader; $results.get = $getResp }

    # 5) PUT /comidas/{id}
    if ($newId) { $putBody = @{ price = 4.0 }; $putResp = CallApi -Method 'Put' -Path "/comidas/$newId" -Body $putBody -Headers $authHeader; $results.put = $putResp }

    # 6) DELETE /comidas/{id}
    if ($newId) { $delResp = CallApi -Method 'Delete' -Path "/comidas/$newId" -Headers $authHeader; $results.delete = $delResp }

    # Save results summary
    $outPath = Join-Path $root 'auto_demo_results.json'
    $results | ConvertTo-Json -Depth 10 | Set-Content $outPath -Encoding UTF8
    Write-Host "[AUTO] Secuencia automática completada. Resumen guardado en $outPath" -ForegroundColor Magenta
}

# 1) Levantar Flask en nueva ventana
Write-Host "[1/8] Levantando backend Flask..." -ForegroundColor Green
$flaskCmd = "Set-Location -LiteralPath '$root'; python -m pip install -r requirements.txt; python app.py"
Start-Process -FilePath powershell -ArgumentList "-NoExit","-Command",$flaskCmd -WindowStyle Normal

# Esperar /swagger.json
Write-Host "Esperando a que http://127.0.0.1:5000/swagger.json responda... (timeout 60s)" -ForegroundColor Yellow
if (Wait-For-Url -Url 'http://127.0.0.1:5000/swagger.json' -TimeoutSec 60) {
    Write-Host "OK: swagger.json disponible" -ForegroundColor Green
    # Prompt user to verify local Swagger UI
    Write-Host "==> Verifica Swagger local ahora: abriré http://127.0.0.1:5000/docs en tu navegador." -ForegroundColor Cyan
    try { Start-Process -FilePath 'http://127.0.0.1:5000/docs' -ErrorAction SilentlyContinue } catch { }
    Prompt-Continue 'Cuando hayas verificado Swagger local, presiona ENTER para continuar'
} else {
    Write-Host "Atención: swagger.json no respondió en 60s. Revisa la ventana del backend." -ForegroundColor Red
}

# 2) Iniciar ngrok (obligatorio)
Write-Host "[2/8] Verificando ngrok en PATH..." -ForegroundColor Green
if (-Not (Get-Command ngrok -ErrorAction SilentlyContinue)) {
    Write-Host "ngrok no está instalado o no está en PATH. Instálalo y vuelve a ejecutar el script." -ForegroundColor Red
    Exit 1
}

Write-Host "Arrancando ngrok http 5000 en nueva ventana..." -ForegroundColor Green
$ngrokCmd = "ngrok http 5000"
Start-Process -FilePath powershell -ArgumentList "-NoExit","-Command",$ngrokCmd -WindowStyle Normal
Write-Host "Esperando a que ngrok cree el túnel (espera 5s) ..." -ForegroundColor Yellow
Start-Sleep -Seconds 5
try {
    $t = Invoke-RestMethod -Uri http://127.0.0.1:4040/api/tunnels -ErrorAction Stop
    if ($t.tunnels.Length -gt 0) {
        $publicUrl = $t.tunnels[0].public_url
        Write-Host "ngrok público: $publicUrl" -ForegroundColor Cyan
        # Actualizar environment con baseUrl público (usar ruta resuelta)
        $envPath = $global:PostmanEnvPath
        if (Test-Path $envPath) {
            Set-PostmanEnvVars -Path $envPath -Vars @{ baseUrl = $publicUrl }
            Write-Host "postman_environment.json actualizado con baseUrl=$publicUrl" -ForegroundColor Green
        } else { Write-Host "Archivo de environment no encontrado en $envPath" -ForegroundColor Yellow }
        # Abrir ngrok UI y URL pública
        try {
            Start-Process -FilePath "http://127.0.0.1:4040" -ErrorAction SilentlyContinue
            Start-Process -FilePath $publicUrl -ErrorAction SilentlyContinue
        } catch { }
            # Prompt user to inspect ngrok UI and public URL
            Write-Host "==> Verifica ngrok UI y la URL pública que abrí en el navegador." -ForegroundColor Cyan
            Prompt-Continue 'Revisa ngrok UI y la URL pública. Cuando estés listo, presiona ENTER para continuar'
    } else { Write-Host "ngrok: no se detectaron túneles. Comprueba la ventana de ngrok." -ForegroundColor Yellow }
} catch {
    Write-Host "No se pudo consultar la API local de ngrok (http://127.0.0.1:4040). Asegúrate de que ngrok esté en PATH y autenticado." -ForegroundColor Red
}

# 3) Arrancar emulador (si no hay uno)
Write-Host "[3/8] Verificando emuladores conectados (adb)..." -ForegroundColor Green

# Detect adb and emulator executables: prefer ANDROID_HOME, fallback to PATH
$adb = $null
$emulatorExe = $null
if ($env:ANDROID_HOME) {
    $candidateAdb = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
    if (Test-Path $candidateAdb) { $adb = $candidateAdb }
    $candidateEmu = Join-Path $env:ANDROID_HOME 'emulator\emulator.exe'
    if (Test-Path $candidateEmu) { $emulatorExe = $candidateEmu }
}
if (-Not $adb) {
    $adbCmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($adbCmd) { $adb = $adbCmd.Source }
}
if (-Not $emulatorExe) {
    $emuCmd = Get-Command emulator -ErrorAction SilentlyContinue
    if ($emuCmd) { $emulatorExe = $emuCmd.Source }
}

if (-Not $adb) {
    Write-Host "adb no encontrado en ANDROID_HOME ni en PATH. Saltando pasos de emulador." -ForegroundColor Yellow
} else {
    # lista dispositivos
    try {
        $devices = & $adb devices 2>$null | Select-String -Pattern "device$"
    } catch { $devices = @() }
    if ($devices -and $devices.Length -gt 0) {
        Write-Host "Emulador o dispositivo ya conectado:" -ForegroundColor Cyan
        & $adb devices -l
    # Ask user to open emulator and confirm
    Prompt-Continue 'Abre el emulador y verifica que esté encendido y visible. Presiona ENTER para continuar'
    } else {
        if (-Not $emulatorExe) {
            Write-Host "No hay emuladores conectados y no se encontró 'emulator' (AVD). Crea un AVD o instala Android SDK." -ForegroundColor Yellow
        } else {
            Write-Host "No hay emuladores conectados. Listando AVDs..." -ForegroundColor Yellow
            try { $avds = & $emulatorExe -list-avds 2>$null } catch { $avds = @() }
            $firstAvd = $avds | Select-Object -First 1
            if ($null -eq $firstAvd -or $firstAvd -eq '') {
                Write-Host "No hay AVDs configurados. Abre Android Studio y crea uno o modifica el script." -ForegroundColor Red
            } else {
                Write-Host "Arrancando AVD: $firstAvd ..." -ForegroundColor Green
                Start-Process -FilePath $emulatorExe -ArgumentList "-avd $firstAvd" -NoNewWindow
                Write-Host "Esperando a que adb detecte el emulador (timeout 60s)..." -ForegroundColor Yellow
                $started = $false
                for ($i=0; $i -lt 60; $i++) {
                    try { $devs = & $adb devices 2>$null | Select-String -Pattern "emulator-" } catch { $devs = @() }
                    if ($devs -and $devs.Length -gt 0) { $started = $true; break }
                    Start-Sleep -Seconds 1
                }
                if ($started) { Write-Host "Emulador detectado." -ForegroundColor Green } else { Write-Host "Timeout esperando emulador." -ForegroundColor Red }
                if ($started) { Prompt-Continue 'El emulador acaba de iniciarse. Ábrelo y confirma que esté listo, luego presiona ENTER' }
            }
        }
    }
}

# 4) adb reverse
Write-Host "[4/8] Ejecutando adb reverse tcp:5000 tcp:5000" -ForegroundColor Green

# Elegir dispositivo/emulador preferido: si existe emulator-5554, úsalo; sino usa el primero disponible
$selectedDevice = $null
if ($adb) {
    try {
        $adbList = & $adb devices 2>$null | Select-String -Pattern '^(emulator-\d+)' | ForEach-Object { $_.Matches[0].Groups[1].Value }
        if ($adbList -and $adbList.Length -gt 0) {
            if ($adbList -contains 'emulator-5554') { $selectedDevice = 'emulator-5554' } else { $selectedDevice = $adbList[0] }
        }
    } catch { }
}

Write-Host "Selected device: $selectedDevice" -ForegroundColor Cyan
Write-Host "[4/8] Ejecutando adb reverse tcp:5000 tcp:5000" -ForegroundColor Green
if ($selectedDevice) {
    try { & $adb -s $selectedDevice reverse tcp:5000 tcp:5000 } catch { Write-Host "adb reverse falló: $_" -ForegroundColor Yellow }
} elseif ($adb) {
    try { & $adb reverse tcp:5000 tcp:5000 } catch { Write-Host "adb reverse falló: $_" -ForegroundColor Yellow }
} else {
    Write-Host "adb no disponible, saltando adb reverse. (Si usas emulador asegúrate de tener adb en PATH o ANDROID_HOME)" -ForegroundColor Yellow
}
Write-Host "(Si falla, usa 10.0.2.2 desde la app o usa ngrok.)" -ForegroundColor Yellow
Prompt-Continue 'Comprueba el mapeo adb reverse (ej: adb -s emulator-5554 reverse --list). Presiona ENTER para continuar'

# 5) Lanzar flutter en nueva ventana
Write-Host "[5/8] Lanzando Flutter en emulador (en nueva ventana)..." -ForegroundColor Green
$flutterPath = Join-Path $root 'flutter_app'
Write-Host "[5/8] Lanzando Flutter (preferirá emulador Android si está presente, sino Chrome)..." -ForegroundColor Green
# Detectar si hay un emulador Android conectado y usarlo como target para flutter
$flutterDeviceArg = ""
try {
    $adbOutput = & $adb devices 2>$null
    $emuId = ($adbOutput | Select-String -Pattern '^(emulator-\d+)\s+device' | ForEach-Object { $_.Matches[0].Groups[1].Value } | Select-Object -First 1)
    if ($emuId) { $flutterDeviceArg = "-d $emuId" } else { $flutterDeviceArg = "-d chrome" }
} catch {
    # si adb no está disponible o falla, elegir Chrome por defecto
    $flutterDeviceArg = "-d chrome"
}

# Prefer the previously selected device (from adb reverse selection) so both adb and flutter target the same emulator
if ($selectedDevice) {
    $flutterDeviceArg = "-d $selectedDevice"
} else {
    try {
        $adbOutput = & $adb devices 2>$null
        $emuId = ($adbOutput | Select-String -Pattern '^(emulator-\d+)\s+device' | ForEach-Object { $_.Matches[0].Groups[1].Value } | Select-Object -First 1)
        if ($emuId) { $flutterDeviceArg = "-d $emuId" } else { $flutterDeviceArg = "-d chrome" }
    } catch {
        $flutterDeviceArg = "-d chrome"
    }
}

$flutterCmd = "cd `"$root\flutter_app`"; flutter pub get; flutter run $flutterDeviceArg"
# Launch Flutter in a new PowerShell window using a safe ArgumentList array
Start-Process -FilePath powershell -ArgumentList @('-NoExit','-Command',$flutterCmd) -WindowStyle Normal
Prompt-Continue 'He lanzado Flutter en una ventana nueva; espera a que la app sea visible en el emulador y presiona ENTER para continuar con las pruebas en Postman'

# 6) Notificaciones paso a paso para Postman
Write-Host "`n[6/8] Secuencia guiada en consola para ejecutar peticiones en Postman:" -ForegroundColor Magenta
$collectionPath = $global:PostmanCollectionPath
Write-Host ('Postman: se generó/actualizó automáticamente la colección y el environment.' ) -ForegroundColor Cyan
Write-Host ('Archivo de colección: ' + $collectionPath) -ForegroundColor Cyan
# Intentar abrir Postman app y la colección
# ...existing code using $collectionPath...

# Mostrar instrucciones exactas para Postman (archivo generado)
$actionsPath = Join-Path $root 'POSTMAN_ACTIONS.txt'
if (Test-Path $actionsPath) {
    Write-Host "\n==> Acciones concretas para Postman (copiar/pegar):" -ForegroundColor Yellow
    Get-Content $actionsPath | ForEach-Object { Write-Host $_ }
}

$steps = @()
$steps += [pscustomobject]@{
    title = 'Abrir Swagger UI'
    desc = @'
Abre {{baseUrl}}/docs en tu navegador. Verifica que la UI muestra /auth/login, /auth/refresh y /comidas.
'@
}
$steps += [pscustomobject]@{
    title = 'POST /auth/login'
    desc = @'
En Postman: POST {{baseUrl}}/auth/login
Body JSON: {'username':'admin','password':'password'}
Guarda el access_token y el refresh_token en tu environment.
'@
}
$steps += [pscustomobject]@{
    title = 'POST /auth/refresh'
    desc = @'
POST {{baseUrl}}/auth/refresh
Header: Authorization: Bearer <refresh_token>
Obtendrás un nuevo access_token (actualiza tu environment).
'@
}
$steps += [pscustomobject]@{
    title = 'GET /comidas'
    desc = @'
GET {{baseUrl}}/comidas
Header: Authorization: Bearer <access_token>
'@
}
$steps += [pscustomobject]@{
    title = 'POST /comidas'
    desc = @'
POST {{baseUrl}}/comidas
Body JSON: {'name':'Papas Fritas','price':3.5}
Header: Authorization: Bearer <access_token>
'@
}
$steps += [pscustomobject]@{
    title = 'GET /comidas/{id}'
    desc = @'
GET {{baseUrl}}/comidas/1
Header: Authorization: Bearer <access_token>
'@
}
$steps += [pscustomobject]@{
    title = 'PUT /comidas/{id}'
    desc = @'
PUT {{baseUrl}}/comidas/1
Body JSON: {'price':4.0}
Header: Authorization: Bearer <access_token>
'@
}
$steps += [pscustomobject]@{
    title = 'DELETE /comidas/{id}'
    desc = @'
DELETE {{baseUrl}}/comidas/1
Header: Authorization: Bearer <access_token>
'@
}

foreach ($s in $steps) {
    Write-Host ""
    Write-Host '==> Siguiente:' -ForegroundColor Yellow; Write-Host $s.title -ForegroundColor Yellow
    Write-Host $s.desc -ForegroundColor White
    Write-Host 'Cuando termines con este paso, presiona ENTER para continuar...' -ForegroundColor Cyan
    Read-Host
}

$finalMsg = @'
Demo completada. Cierra las ventanas abiertas cuando quieras. Buena grabacion.
'@

Write-Host $finalMsg -ForegroundColor Green

# FIN

# If Auto mode, attempt to run automated API demo using the baseUrl from environment resuelto
if ($Auto) {
    $envPath = $global:PostmanEnvPath
    if (Test-Path $envPath) {
        try {
            $envJson = Get-Content $envPath -Raw | ConvertFrom-Json
            $baseVal = ($envJson.values | Where-Object { $_.key -eq 'baseUrl' }).value
            if ($baseVal) { Invoke-AutoApiDemo -BaseUrl $baseVal -EnvPath $envPath } else { Write-Host '[AUTO] baseUrl no encontrado en environment.' -ForegroundColor Yellow }
        } catch { Write-Host '[AUTO] Error leyendo environment de Postman' -ForegroundColor Red }
    } else { Write-Host '[AUTO] Environment de Postman no encontrado.' -ForegroundColor Yellow }
}
