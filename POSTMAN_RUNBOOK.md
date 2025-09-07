# POSTMAN_RUNBOOK — FoodPlease

Objetivo: instrucciones detalladas, reproducibles y cronometradas para presentar localmente el backend Flask, exponerlo con ngrok, usar Postman para todos los métodos, y arrancar la app Flutter en un emulador Android. Incluye pasos concretos (PowerShell) y ejemplos listos para copiar/pegar.

Resumen de artefactos
- Backend: `app.py` expone:
  - POST /auth/login
  - GET /comidas
  - GET /comidas/{item_id}
  - POST /comidas
  - PUT /comidas/{item_id}
  - DELETE /comidas/{item_id}
- Swagger UI: `http://127.0.0.1:5000/docs` (toma `/swagger.json`).
- Emulador Android: la app Flutter usa `http://10.0.2.2:5000` por defecto cuando corre en emulador.

Antes de empezar (pre-requisitos)
- Windows con PowerShell (esta guía usa PowerShell).
- Python 3.x y pip.
- Node/npm no requerido (ngrok tiene binario). ngrok instalado o cuenta para autenticar.
- Android SDK + emulator configurado y AVD disponible.
- Flutter SDK instalado y en PATH.
- Postman instalado (o usar su versión web con colección importada).

Checklist (lo que voy a ejecutar)
- [ ] Levantar el backend Flask localmente.
- [ ] Verificar `/swagger.json` y abrir `/docs`.
- [ ] Exponer servicio con ngrok y copiar la URL pública.
- [ ] Arrancar emulador y realizar `adb reverse` para que el emulador pueda acceder al host:5000.
- [ ] Lanzar la app Flutter en el emulador y probar login/UI.
- [ ] Ejecutar en Postman todos los endpoints (con ejemplo de Authorization Bearer).
- [ ] Consejos para grabar el video (guion, timestamps, comandos a mostrar).

Parte A — Levantar el backend (PowerShell)
1. Abrir PowerShell en la raíz del proyecto:

```powershell
Set-Location -Path 'C:\Users\Eduardo\Documents\FoodPlease'
python -m venv .venv            # opcional: crear entorno virtual
.\.venv\Scripts\Activate.ps1 # activar entorno (si usas venv)
python -m pip install -r requirements.txt
```

2. Ejecutar el servidor (debug, host local 127.0.0.1:5000):

```powershell
python app.py
# O (si quieres enviar logs a archivo en background):
# Start-Process -NoNewWindow -FilePath python -ArgumentList 'app.py' -RedirectStandardOutput 'flask_server.out.log' -RedirectStandardError 'flask_server.err.log'
```

Notas: el servidor debe iniciar y mostrar "Running on http://127.0.0.1:5000".

Parte B — Verificar Swagger UI
- Abrir en el navegador: `http://127.0.0.1:5000/docs`.
- Para inspeccionar el spec JSON: `http://127.0.0.1:5000/swagger.json`.

Parte C — Exponer el backend con ngrok (OBLIGATORIO para la demo remota)
1. Instalar/descargar ngrok desde https://ngrok.com/ y autenticar (si tienes token):

```powershell
# registra tu authtoken una sola vez (reemplaza <TOKEN> por tu token de ngrok)
ngrok authtoken <TOKEN>
```

2. Iniciar ngrok para exponer el puerto 5000 (http):

```powershell
# Para la demo, ngrok es obligatorio: arranca el túnel y usa la URL pública.
ngrok http 5000
```

3. ngrok mostrará una URL pública tipo `https://abcd1234.ngrok-free.app` o `https://abcd.ngrok.io`.
- Copia la URL pública y verifica que `https://abcd.../swagger.json` retorne el spec.
- Nota: el script `run_demo.ps1` actualizará automáticamente `postman_environment.json` con la URL pública de ngrok para que Postman use `{{baseUrl}}`.

Consejo: Para la demo usa la URL HTTPS que ngrok proporciona. Recuerda que el token de JWT creado por el servidor local seguirá funcionando — sólo cambias la base URL.

Parte D — Preparar y arrancar el emulador Android
1. Lista AVDs y arranca uno si no está en ejecución (desde el SDK `emulator.exe`):

```powershell
# listar
& "$env:ANDROID_HOME\emulator\emulator.exe" -list-avds
# lanzar (ejemplo nombre AVD: Medium_Phone_API_36.0)
& "$env:ANDROID_HOME\emulator\emulator.exe" -avd Medium_Phone_API_36.0
```

2. Asegurar que adb vea el emulador:

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" devices -l
```

3. Habilitar reverse para que el emulador acceda al host:5000 como `10.0.2.2` (esto permite que `http://10.0.2.2:5000` apunte al host local):

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" reverse tcp:5000 tcp:5000
```

Parte E — Ejecutar la app Flutter en el emulador
1. Cambia al directorio `flutter_app` y ejecuta:

```powershell
Set-Location -Path 'C:\Users\Eduardo\Documents\FoodPlease\flutter_app'
flutter pub get
flutter run -d emulator-5554   # sustituye por el ID de tu emulador si es distinto
```

2. La app (`main.dart`) detecta el emulador y usa `http://10.0.2.2:5000` para las llamadas; verifica que puedes hacer login con `admin` / `password`.
## DEMO — paso a paso

1) Abrir PowerShell en la raíz:

```powershell
Set-Location -Path 'C:\Users\Eduardo\Documents\FoodPlease'
```

2) Levantar backend:

```powershell
python app.py
```

3) Abrir Swagger UI en el navegador:

http://127.0.0.1:5000/docs

4) (Opcional) Exponer con ngrok:

```powershell
ngrok http 5000
```

5) En Postman: seleccionar environment `FoodPlease Local` con `baseUrl` = `http://127.0.0.1:5000` (o la URL de ngrok si la usas).

6) POST /auth/login (obtener token)

URL: {{baseUrl}}/auth/login
Method: POST
Headers: Content-Type: application/json
Body (raw JSON):

```
{
  "username": "admin",
  "password": "password"
}
```

Guardar `access_token` en la variable `access_token` del environment.

7) CRUD en Postman (usar Header: Authorization: Bearer {{access_token}})

- POST {{baseUrl}}/comidas
  Body:

```
{
  "name": "Papas Fritas",
  "price": 3.5,
  "description": "Deliciosas",
  "category": "snack"
}
```

- GET {{baseUrl}}/comidas

- GET {{baseUrl}}/comidas/{{last_id}} (reemplazar {{last_id}} por id creado)

- PUT {{baseUrl}}/comidas/{{last_id}}
  Body: `{ "price": 4.0 }`

- DELETE {{baseUrl}}/comidas/{{last_id}}

8) Emulador y app Flutter

```powershell
& "$env:ANDROID_HOME\platform-tools\adb.exe" reverse tcp:5000 tcp:5000
Set-Location -Path 'C:\Users\Eduardo\Documents\FoodPlease\flutter_app'
flutter pub get
flutter run -d emulator-5554
```

En la app: hacer login con admin / password y verificar lista de comidas.

9) Cierre

Comprobar logs del backend y respuestas HTTP para verificar códigos (200/201/404).


Paso 9 — Cierre y comprobaciones finales (30s)
- Mostrar el log de Flask con las peticiones registradas (`flask_server.err.log` o la terminal). Confirmar códigos 200/201/404 según corresponda.
- Narración: 5:30–6:00 sección.

Plan B (si el emulador falla)
- Explica brevemente y demuestra la API usando ngrok + Postman. Esto evita dependencia del emulador durante la grabación.

Notas para la grabación
- Mantén `DEMO_NARRATION.md` a la vista y lee las frases exactas en cada paso.
- Usa `run_demo.ps1` si quieres la práctica guiada y pausada.
- Si necesitas, puedo commitear los cambios actuales (runbook, scripts y environment) al repo. Pide "commit" y lo hago.

---

Fin del runbook unificado.

(Opcional: en vez de environment usa variable de colección.)

Parte H — Verificar Swagger desde ngrok
- Una vez que ngrok está en marcha, abre: `https://<tu-ngrok>/docs` y comprueba que la UI se carga. Si no carga, revisa firewall o que ngrok esté apuntando al puerto 5000.

Parte I — Consejos para la grabación del video (guion y timestamps)
Duración sugerida: 6–8 minutos. Guion minuto a minuto:
- 0:00–0:15 — Introducción (nombre del proyecto y objetivo de la demo).
- 0:15–0:45 — Mostrar estructura del repo (abrir `app.py` y `flutter_app/lib/main.dart`).
- 0:45–1:15 — Levantar backend (mostrar comando en PowerShell y la salida "Running on http://127.0.0.1:5000").
- 1:15–1:45 — Abrir `http://127.0.0.1:5000/docs` y mostrar Swagger UI (navegar a `/auth/login` y describir el esquema de JWT).
- 1:45–2:30 — Abrir Postman: ejecutar POST /auth/login con `admin/password`, mostrar token en la respuesta y guardar en variable.
- 2:30–3:30 — Ejecutar en Postman: POST /comidas (crear item), GET /comidas (ver lista), GET /comidas/1 (ver detalle).
- 3:30–4:00 — Actualizar y borrar: PUT /comidas/1, DELETE /comidas/1.
- 4:00–4:45 — (Opcional) Mostrar ngrok: arrancar `ngrok http 5000`, copiar URL pública y abrir `https://<ngrok>/docs`.
- 4:45–5:30 — Arrancar emulador + `adb reverse tcp:5000 tcp:5000`, ejecutar `flutter run` y mostrar la app iniciando. Hacer login en la UI con `admin/password`.
- 5:30–6:00 — Conclusión: problemas conocidos y notas (p. ej. usar venv, seguridad, no usar servidor dev en producción).

Consejos de grabación:
- Mostrar los comandos en la terminal (aumentar la fuente si grabas pantalla).
- Si usas ngrok, usa la URL HTTPS (por temas de CORS/seguridad).
- Explica que `adb reverse` sólo funciona con emulador; para dispositivos físicos usa la IP del host o ngrok.
- Si el `flutter run` se desconecta, muestra que los endpoints sí se registraron comprobando `http://127.0.0.1:5000/swagger.json` o el log del servidor.

Parte J — Checklist final de verificación antes de grabar
- [ ] Backend arrancado y `/docs` accesible localmente.
- [ ] ngrok corriendo y URL pública verificada (si la vas a usar en la grabación).
- [ ] Emulador arrancado y `adb reverse tcp:5000 tcp:5000` ejecutado.
- [ ] App Flutter corriendo en emulador y login exitoso con `admin/password`.
- [ ] Colección Postman configurada con variable `access_token` y `base_url`.

Si quieres, hago lo siguiente ahora:
- Crear e importar automáticamente una colección Postman `FoodPlease.postman_collection.json` en el repo (contendrá las requests con ejemplos y tests para guardar token). Esto te permitirá sólo importar y ejecutar la colección en Postman.
- Agregar un pequeño script PowerShell `run_demo.ps1` que ejecuta: activar venv, levantar Flask en background (logs), ejecutar `adb reverse`, abrir ngrok en una nueva ventana (si tienes token), y lanzar `flutter run`.

Dime si quieres que cree la colección Postman y/o el script de arranque; lo genero automáticamente aquí en el repo para que lo uses directamente.

## Nota: script de demostración `run_demo.ps1`
He incluido un script en la raíz llamado `run_demo.ps1` que automatiza los pasos principales: levantar Flask en una ventana nueva, (opcional) arrancar ngrok, arrancar/esperar el emulador, ejecutar `adb reverse` y lanzar `flutter run` en otra ventana. El script además te guía paso a paso y pausa antes de cada petición para que ejecutes los métodos en Postman mientras grabas.

Para ejecutarlo (PowerShell):

```powershell
Set-Location -Path 'C:\Users\Eduardo\Documents\FoodPlease'
# Ejecutar en la terminal interactiva (te preguntará si quieres ngrok)
./run_demo.ps1
```

El script imprimirá en consola instrucciones como "Siguiente: POST /auth/login" y esperará que pulses ENTER antes de continuar, así puedes narrar y ejecutar cada petición en Postman durante la grabación.
