# Comandos de uso diario

Si es tu primera vez, sigue primero [GUIA_INICIO_EQUIPO.md](GUIA_INICIO_EQUIPO.md). Estos comandos suponen que ya configuraste tu copia, el entorno Python, `.env` y el banco de preguntas.

## Iniciar

Abre Docker Desktop. Desde la raíz del repositorio, en PowerShell:

```powershell
cd backend
docker compose up -d
docker compose exec db pg_isready -U quiz_admin -d quiz_adventure
.\venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Deja esa terminal abierta. En Godot, abre `game/project.godot`, espera la importación y pulsa **F5**. Si `godot` está en PATH, también puedes ejecutar desde otra terminal, en la raíz:

```powershell
godot --path game
```

## Direcciones locales

| Servicio | Dirección |
| --- | --- |
| Estado de la API | [127.0.0.1:8000](http://127.0.0.1:8000/) |
| Panel de preguntas | [Administrador](http://127.0.0.1:8000/admin) |
| Documentación de rutas | [API](http://127.0.0.1:8000/docs) |
| Contenido por nivel | [Conteo por dificultad](http://127.0.0.1:8000/preguntas/conteo/por-dificultad) |
| Configuración del tutor | [Estado del tutor](http://127.0.0.1:8000/tutor/estado) |

El juego y la API se ejecutan inicialmente en el mismo PC. Las credenciales de Gemini se configuran en `backend/.env`; reinicia el backend si las cambias.

## Cerrar

Detén el juego y pulsa **Ctrl+C** en la terminal del backend. Para detener la base conservando los datos, desde `backend/`:

```powershell
docker compose stop
```

## Actualizar y comprobar

Desde la raíz, revisa tus cambios antes de actualizar. Con la copia limpia y estando en `main`:

```powershell
git status --short --branch
git pull --ff-only origin main
```

Si hay cambios locales o divergencia, revísalos con el asistente antes de continuar. Después de una actualización de dependencias, desde `backend/`:

```powershell
.\venv\Scripts\python.exe -m pip install -r requirements.txt
```

Las pruebas, fixtures y comprobaciones de integración están en [PRUEBAS.md](PRUEBAS.md). Si falla el arranque, consulta el diagnóstico al final de la guía inicial.
