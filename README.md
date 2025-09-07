# API FoodPlease (Flask)

API REST en Flask que expone un CRUD para "comida rápida" y usa JWT Bearer token para autenticación.

Endpoints principales:

Notas rápidas:

Cómo probar localmente (PowerShell):

```powershell
python -m venv .venv; .\.venv\Scripts\Activate.ps1; pip install -r requirements.txt
# Ejecutar servidor
python app.py
# Usar POST /auth/login con {"username":"admin","password":"password"} para obtener token
# En solicitudes protegidas usar header: Authorization: Bearer <token>
```
Ver la documentación Swagger localmente:

- Inicia el servidor: `python app.py` (escucha en http://127.0.0.1:5000)
- Abre tu navegador en http://127.0.0.1:5000/docs para ver Swagger UI.

Exponer localmente con ngrok (para que Flutter o compañeros lo consuman):

1) Descarga e instala ngrok desde https://ngrok.com/ y autentica tu cuenta.
2) Ejecuta (PowerShell):

```powershell
# Abre un túnel a tu servidor local en el puerto 5000
ngrok http 5000
```

3) ngrok mostrará una URL pública tipo `https://xxxxxx.ngrok.io` que redirige a tu localhost.
	- Abre `https://xxxxxx.ngrok.io/docs` para ver la documentación Swagger pública.
	- Recuerda que la URL cambia cada vez que corres ngrok (a menos que uses un subdominio reservado).

Seguridad: no expongas credenciales reales ni la variable `JWT_SECRET_KEY` en entornos públicos.
