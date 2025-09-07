DEMO NARRATION — FoodPlease (script para grabación)

Duración objetivo: 6 minutos (6:00). Usa este guion exacto, leyendo frases cortas y pausadas.

0:00 — Intro (15s)
- "Hola, soy [TU NOMBRE]. Esto es FoodPlease: una API Flask con una app Flutter que consume la API. En 6 minutos muestro login, CRUD y acceso público con ngrok."

0:15 — Repo y artefactos (30s)
- "Aquí está el repositorio. El backend está en `app.py`. La app Flutter en `flutter_app/lib/main.dart`. He preparado un runbook y un script de demo para automatizar la presentación."

0:45 — Levantar backend (30s)
- "Arranco el servidor Flask con `python app.py`. En la pantalla verán 'Running on http://127.0.0.1:5000'. También tenemos Swagger UI en `/docs`."
- (Pausa para mostrar terminal y abrir navegador en `/docs`)

1:15 — Mostrar Swagger (30s)
- "En Swagger UI podemos ver los endpoints protegidos por JWT: `/auth/login` y `/comidas`. Podemos probar esquemas y ver el JSON en `/swagger.json`."

1:45 — Postman: login (30s)
- "En Postman ejecuto POST `/auth/login` con credenciales demo 'admin' / 'password'. La respuesta contiene un `access_token` que voy a usar para las siguientes peticiones."
- (Ejecutar request; mostrar token guardado en environment)

2:15 — Postman: crear y listar (60s)
- "Ahora creo una comida: POST `/comidas` con nombre y precio. Luego hago GET `/comidas` y veo la lista con el elemento recién creado."
- (Ejecutar POST, luego GET; mostrar body y respuesta)

3:15 — Postman: detalle, actualizar, borrar (60s)
- "Solicito GET `/comidas/{id}` para ver el detalle. Actualizo con PUT y luego borro con DELETE. Cada petición devuelve el código esperado según el spec."
- (Ejecutar GET, PUT, DELETE mostrando respuestas)

4:15 — ngrok (30s)
- "Ahora muestro la misma API expuesta públicamente usando ngrok. Lanzando `ngrok http 5000` obtengo una URL HTTPS. Abro `https://<tu-ngrok>/docs` para validar que el spec está disponible desde internet."
- (Opcional: mostrar ngrok y abrir URL pública)

4:45 — Emulador y Flutter (45s)
- "Finalmente abro el emulador Android, ejecuto `adb reverse tcp:5000 tcp:5000` y lanzo la app con `flutter run`. La app usa `http://10.0.2.2:5000` internamente. Hago login en la UI y veo la lista de comidas sincronizada con el backend."
- (Demostrar login en app y refrescar lista)

5:30 — Cierre (30s)
- "Esto concluye la demo: backend con Swagger, Postman para pruebas automatizadas y app Flutter integrada. Los scripts y la colección Postman están en el repo para reproducirlo. Gracias."

Notas rápidas:
- Si algo falla en el emulador, usa ngrok + Postman como plan B y menciona que `adb reverse` es para emulador.
- Mantén la terminal con la salida de Flask visible en la grabación.
