# Quiz Adventure - Backend

API REST en FastAPI para gestionar preguntas, validar respuestas y atender el tutor Gemini.
El juego Godot calcula puntos, vidas, bonos, inventario y checkpoints.

Para instalar todo el proyecto por primera vez, seguir [la guía del equipo](../GUIA_INICIO_EQUIPO.md). Incluye PostgreSQL en Docker, configuración local, carga de preguntas, Godot y comprobaciones de arranque.

## Requisitos

- Python 3.10+

## Instalación

```bash
cd backend
python -m venv venv
venv\Scripts\activate       # Windows
pip install -r requirements.txt
```

## Cargar preguntas de ejemplo

```bash
python seed.py
```

## Ejecutar el servidor

```bash
uvicorn app.main:app --reload
```

- API: http://127.0.0.1:8000
- Documentación interactiva: http://127.0.0.1:8000/docs

## Endpoints disponibles

| Método | Ruta | Descripción |
|---|---|---|
| GET | `/preguntas` | Lista todas las preguntas |
| POST | `/preguntas` | Registra una pregunta nueva |
| GET | `/preguntas/{id}` | Obtiene una pregunta por id |
| PUT | `/preguntas/{id}` | Edita una pregunta |
| DELETE | `/preguntas/{id}` | Elimina una pregunta |
| GET | `/preguntas/aleatoria/{dificultad}/{tema}?ya_usadas=1,2,3` | Pregunta aleatoria sin revelar la respuesta correcta |
| GET | `/preguntas/temas/{dificultad}` | Temas disponibles para una dificultad |
| GET | `/preguntas/conteo/por-dificultad` | Conteo de preguntas por dificultad |

Dificultades válidas: `facil`, `intermedio`, `dificil`, `master`.

## Consumir desde Godot

Con el nodo `HTTPRequest`:

```gdscript
func pedir_pregunta(dificultad: String, tema: String):
    var url = "http://127.0.0.1:8000/preguntas/aleatoria/%s/%s" % [dificultad, tema]
    $HTTPRequest.request(url)

func _on_http_request_completed(result, response_code, headers, body):
    var json = JSON.parse_string(body.get_string_from_utf8())
    print(json)
```

## Tutor Gemini — configuración local

Configurar en `backend/.env`, que está excluido de Git:

```dotenv
GEMINI_API_KEY=tu_clave_local
GEMINI_MODEL=gemini-3.5-flash-lite
```

Reiniciar el backend después de cambiar estas variables. Ejecutarlo desde `backend/` con PostgreSQL disponible y la configuración de base de datos del mismo `.env`. La clave permanece en el servidor; Godot llama a las rutas locales. No copiarla a `.env.example` ni a archivos del juego. [Guía oficial de claves de Gemini](https://aistudio.google.com/docs/api-key).

| Método | Ruta | Uso |
| --- | --- | --- |
| GET | `/tutor/estado` | Indica si hay configuración; no garantiza disponibilidad o cuota de Google. |
| POST | `/tutor/pista` | Orientación sobre la versión de la pregunta actual. El modelo no recibe opciones ni respuesta correcta. |
| POST | `/tutor/resumen` | Devolución de todos los turnos registrados al terminar por victoria, derrota o salida tras Difícil. |

La pista cuesta 10 monedas, se desbloquea después de Media y admite un uso por partida. El reloj se pausa durante consulta y lectura; releer la misma pista no vuelve a consumirla. Un error permite reintentar sin consumir el uso. El resumen final es gratuito e independiente de la compra.

Ante fallos transitorios de Google (HTTP 500, 502, 503 o 504) o de conexión, el backend realiza como máximo tres intentos, con espera creciente de aproximadamente 1 y 2 segundos y una pequeña variación aleatoria. Los intentos comparten el presupuesto de espera de 45 segundos de la consulta; no se vuelve a asignar ese plazo completo a cada intento. Se respeta `Retry-After` si cabe en el plazo. Los errores de clave, configuración, contenido o cuota no se reintentan automáticamente. Si persiste el error, el jugador conserva su resultado o comodín y puede pulsar Reintentar. [Estrategia de reintentos recomendada por Google](https://aistudio.google.com/docs/troubleshooting#retry-strategy).

Cada pregunta entregada incorpora una referencia opaca a su versión original. Calificación, 50/50 y tutor utilizan esa versión aunque el banco cambie. Al iniciar la API se crean las tablas adicionales `preguntas_versiones` y `respuestas_tutor`; no se reemplazan las preguntas existentes. Las consultas idénticas recuperan la respuesta válida guardada; los fallos no se guardan como respuestas válidas.

Las pistas se identifican por sesión, turno y versión de pregunta. Al recuperar un checkpoint, una pregunta distinta en la misma posición puede recibir su propia pista. Las respuestas guardadas antes de esta corrección se reutilizan únicamente si coinciden con el contexto solicitado; una pista de otra pregunta no bloquea la consulta ni se muestra como respuesta a la nueva. No se necesita modificar el esquema de la base de datos ni borrar respuestas anteriores.

Los checkpoints anteriores sin historial siguen siendo compatibles: se informa que el registro es parcial y no se reconstruyen turnos ausentes. La revisión del contenido generado sigue siendo necesaria; estas comprobaciones técnicas no demuestran mejoras académicas.
