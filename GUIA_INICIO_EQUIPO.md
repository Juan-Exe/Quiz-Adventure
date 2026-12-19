# Primera instalación y ejecución de Quiz Adventure

Esta guía acompaña la primera sesión de Brian y de Valentina. El objetivo es que cada uno abra y juegue el prototipo en su propio PC antes de comenzar las historias del [plan](PLAN_DESARROLLO_USUARIOS_Y_DOCENTES.md). El asistente debe explicar cada paso y resolver los errores que aparezcan.

Los comandos principales son para **Windows y PowerShell**. Si usas otro sistema, indícalo al comenzar para adaptar los comandos. No copies las rutas del equipo de Juan Diego: el repositorio puede estar en cualquier carpeta de tu PC.

## 1. Preparar las herramientas

Instala o comprueba estas herramientas:

| Herramienta | Uso y referencia |
| --- | --- |
| [Git](https://git-scm.com/downloads) | Descargar y actualizar el repositorio. |
| [Python](https://www.python.org/downloads/) | Ejecutar el backend. El entorno actual se ha usado con Python **3.10.11**; las dependencias están fijadas en `backend/requirements.txt`. Si tienes otra versión, verifica la instalación de esas dependencias con el asistente. |
| [Docker Desktop para Windows](https://docs.docker.com/desktop/setup/install/windows-install/) | Ejecutar PostgreSQL 16 mediante Docker Compose. Completa los requisitos que indique su instalador, reinicia si lo solicita y abre Docker Desktop. |
| [Godot](https://godotengine.org/download/windows/) | Usar la edición estándar para GDScript. El proyecto declara Godot **4.7** y la versión validada en el equipo de Juan Diego es **4.7.1**. Mantener la versión del equipo; si no está disponible, revisar la compatibilidad antes de guardar cambios desde otro editor. |

Abre una terminal PowerShell nueva después de instalar Git o Python y comprueba:

```powershell
git --version
python --version
docker --version
docker compose version
docker info
```

`docker info` debe mostrar información del servidor, sin error de conexión. Si solo funciona `py` en lugar de `python`, puedes usar `py` para crear el entorno del paso 3. Godot también puede abrirse directamente desde su ejecutable; no hace falta añadirlo al PATH.

## 2. Obtener el proyecto

Desde la carpeta donde guardarás tus proyectos:

```powershell
git clone https://github.com/Juan-Exe/Quiz-Adventure.git
cd Quiz-Adventure
git status --short --branch
```

Si ya tienes una copia, entra en ella y revisa su estado antes de actualizar. Con la copia limpia y estando en `main`:

```powershell
git pull --ff-only origin main
```

Si Git indica cambios locales o ramas divergentes, revísalos con el asistente para conservarlos. Si el repositorio solicita acceso, utiliza tu cuenta de GitHub y el acceso que te haya concedido Juan Diego.

La carpeta raíz debe contener `backend/`, `game/`, `AGENTS.md` y el plan. No copies `venv/`, `.godot/` ni `.env` desde otra máquina.

## 3. Preparar Python y la configuración local

Desde la raíz del repositorio:

```powershell
cd backend
python -m venv venv
.\venv\Scripts\python.exe -m pip install -r requirements.txt
```

Se usa directamente el Python del entorno virtual; no necesitas activar `Activate.ps1` ni cambiar la política de ejecución de PowerShell. [Referencia: entornos virtuales de Python](https://docs.python.org/3/library/venv.html).

Solo si todavía no existe `backend/.env`, créalo desde el ejemplo:

```powershell
if (-not (Test-Path -LiteralPath .env)) { Copy-Item -LiteralPath .env.example -Destination .env }
notepad .env
```

Para la base de desarrollo local, los valores `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER` y `DB_PASSWORD` del ejemplo coinciden con `docker-compose.yml`. Mantén `localhost` y el puerto `5432` si no hay conflictos. Estos valores del ejemplo son de desarrollo.

La variable `GEMINI_API_KEY` viene vacía. Para usar el tutor real, configura tu clave autorizada **solo en este archivo local**, siguiendo la [guía de claves de Gemini](https://ai.google.dev/gemini-api/docs/api-key). Conserva inicialmente el modelo del ejemplo y revisa su disponibilidad si Google devuelve un error de modelo. No pegues claves en el chat, Godot ni GitHub. Sin clave puedes verificar el juego, el banco y la tienda; el tutor real quedará pendiente y debe registrarse así.

## 4. Iniciar PostgreSQL

Con Docker Desktop abierto, y todavía dentro de `backend/`:

```powershell
docker compose up -d
docker compose ps
docker compose exec db pg_isready -U quiz_admin -d quiz_adventure
```

El servicio `db` debe estar en ejecución y la última orden debe indicar que acepta conexiones. Si aún está arrancando, repite esa comprobación unos segundos después.

Los datos se guardan en un volumen local de Docker. No uses `docker compose down -v` para resolver errores: eliminaría ese volumen y sus datos.

## 5. Cargar el banco inicial

En esa misma terminal, dentro de `backend/`:

```powershell
.\venv\Scripts\python.exe seed.py
.\venv\Scripts\python.exe seed_master.py
```

En una base nueva, el primer script carga 30 preguntas entre Fácil, Media y Difícil; el segundo carga 10 de Master. Los scripts omiten su carga si detectan contenido en los niveles que comprueban. No rellenan automáticamente un banco parcialmente cargado: si falta un nivel, revísalo con el asistente.

## 6. Iniciar el backend

Desde `backend/`:

```powershell
.\venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

Deja esta terminal abierta. El backend debe indicar que terminó de iniciar. Abre en el navegador:

- [Estado de la API](http://127.0.0.1:8000/): debe responder con `status: ok`.
- [Banco por dificultad](http://127.0.0.1:8000/preguntas/conteo/por-dificultad): deben existir preguntas en `facil`, `intermedio`, `dificil` y `master`.
- [Administrador de preguntas](http://127.0.0.1:8000/admin): debe mostrar el banco.
- [Documentación interactiva](http://127.0.0.1:8000/docs): permite consultar las rutas.
- [Estado del tutor](http://127.0.0.1:8000/tutor/estado): informa sobre su configuración; no demuestra que Google tenga disponibilidad o cuota.

Cada compañero ejecutará inicialmente su propia API y su propia base. El juego apunta a `http://127.0.0.1:8000`; no necesitas cambiarlo por la IP de Juan Diego ni abrir puertos de red para esta instalación.

## 7. Importar y correr el juego en Godot

1. Abre Godot y elige **Importar** en el administrador de proyectos.
2. Busca `game/project.godot` dentro de tu copia del repositorio y ábrelo.
3. Espera a que termine la primera importación de fuentes, imágenes y shaders.
4. Conserva el renderizador **Compatibility / GL Compatibility** del proyecto.
5. Pulsa **F5** para ejecutar el proyecto completo. F6 ejecuta únicamente la escena abierta y no es la comprobación del recorrido normal.
6. En el menú, pulsa **Jugar**. Debe aparecer la primera pregunta, permitir responder y avanzar a la siguiente con el feedback de acierto o fallo.

El proyecto conserva la importación de recursos en un solo hilo para evitar un cierre del editor observado al importar las fuentes desde cero con Godot 4.7.1. Es una configuración del editor; no cambia el diseño ni las animaciones. [Referencia de la opción de importación](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-editor-import-use-multiple-threads).

Si tienes el comando `godot` configurado, desde la raíz puedes abrir el editor así:

```powershell
godot --editor --path game
```

## 8. Comprobar la instalación antes de empezar el plan

Completa estas comprobaciones con el asistente y registra su resultado en la sección de preparación individual del plan:

- [ ] Anotar nombre, sistema operativo y versiones de Python y Godot utilizadas.
- [ ] PostgreSQL acepta conexiones y la API responde `status: ok`.
- [ ] Hay preguntas en los cuatro niveles y el administrador carga el banco.
- [ ] F5 abre el menú; Jugar presenta una pregunta y responder permite continuar.
- [ ] No hay errores de scripts, recursos ni conexión durante ese recorrido.
- [ ] Registrar por separado si el tutor real está disponible, falta configurar su clave o el proveedor falla.
- [ ] Anotar el resultado de las pruebas de arranque de abajo y cualquier pendiente.

Desde una **segunda terminal**, en `backend/`, ejecuta las pruebas de API sin tocar la base de desarrollo ni consumir Gemini:

```powershell
.\venv\Scripts\python.exe -m unittest discover -s tests -v
```

Usan SQLite en memoria y respuestas simuladas. Desde la raíz del repositorio, con Godot disponible en PATH, comprueba la lógica del juego:

```powershell
godot --headless --path game --script res://tests/test_combate.gd
```

Debe terminar con `COMPROBACIONES=163 FALLOS=0` en esta base del prototipo. En Windows, el ejecutable de consola de Godot facilita leer el resultado. Si no está en PATH, ejecuta su ruta entre comillas precedida por `&`, seguida de los mismos argumentos. Las pruebas de integración y sus fixtures adicionales están descritos en [PRUEBAS.md](PRUEBAS.md).

La preparación se marca como verificada a partir de lo observado en **tu PC**. Después se continúa con la historia y el responsable que corresponden. Preparar un equipo no adelanta ni reasigna fases.

## 9. Volver a trabajar otro día y cerrar los servicios

Para las siguientes sesiones, consulta [COMANDOS.md](COMANDOS.md). Normalmente solo necesitas abrir Docker Desktop, iniciar el backend y ejecutar Godot.

Para cerrar: detén el juego, usa **Ctrl+C** en la terminal del backend y, si quieres detener PostgreSQL, ejecuta `docker compose stop` desde `backend/`. Ese comando conserva los datos.

## Si aparece un problema

| Problema | Qué revisar |
| --- | --- |
| `python` no se reconoce o abre Microsoft Store | Reabrir la terminal tras instalar Python; comprobar `py --version` y usar `py -m venv venv` si corresponde. |
| `pip install` falla | Comprobar la versión de Python, el mensaje exacto y la conexión; conservar las versiones de `requirements.txt` mientras se diagnostica. |
| Docker no conecta con el motor | Abrir Docker Desktop y esperar al inicio; revisar los requisitos indicados por Docker si persiste. |
| El puerto 5432 está ocupado | Identificar si ya hay PostgreSQL local. Si se cambia el puerto publicado en Compose, ajustar también `DB_PORT` en `.env`; no detener servicios ajenos sin revisarlos. |
| PostgreSQL rechaza la contraseña | Contrastar `.env` con la configuración con que se creó el volumen. Cambiar variables no cambia las credenciales de un volumen existente; conservar los datos al resolverlo. |
| El puerto 8000 está ocupado | Identificar si ya está ejecutándose la API del proyecto; evitar iniciar dos instancias. |
| La API funciona pero falta un nivel | Comprobar los dos scripts de carga y el contenido existente; no vaciar la base para arreglarlo. |
| El juego muestra error de conexión | Mantener el backend abierto y comprobar la API en el mismo PC y puerto 8000. |
| Godot no reconoce recursos o UIDs | Comprobar la versión del editor y dejar terminar la importación antes de F5. |
| El tutor no responde | Distinguir configuración local, modelo, cuota y fallo temporal del proveedor. No publicar `.env` ni la clave al compartir el error. |

Al pedir ayuda, indica el paso y el mensaje de error sin incluir credenciales. El asistente resolverá primero el arranque y luego retomará el plan.
