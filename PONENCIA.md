# Guion de arranque — Ponencia

Orden exacto para dejar el demo listo. **Hazlo 15 minutos antes**, no sobre la hora.

## 1. Docker (lo primero, tarda en arrancar)

Abre **Docker Desktop** y espera a que el icono deje de animarse. Verifica:

```bash
docker ps
```

Debe aparecer `quiz_adventure_db` con estado `Up`. Si no aparece:

```bash
cd backend
docker compose up -d
```

## 2. Backend

```bash
cd backend
./venv/Scripts/python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

**Deja esa terminal abierta durante toda la ponencia.** Si la cierras, el juego deja de recibir preguntas.

Comprueba en el navegador: <http://127.0.0.1:8000/preguntas/conteo/por-dificultad>
Debe responder `{"facil":10,"intermedio":10,"dificil":10,"master":10}`.

## 3. El juego

Abre el proyecto `game/` en Godot y pulsa **F5**. Arranca en el menú → **Jugar** entra al combate.

---

## Qué mostrar

**Panel de gestión** → <http://127.0.0.1:8000/admin>
Crear una pregunta en vivo y verla aparecer en la tabla. Cubre el requerimiento R.F.4.

**API** → <http://127.0.0.1:8000/docs>
Swagger con todos los endpoints. Útil si preguntan por la arquitectura.

**El juego** → acierto = ataca el héroe; fallo = ataca el enemigo y bajas vida.
El HUD muestra puntos, vida, bloque y cronómetro.

## Si algo falla en vivo

| Síntoma | Causa | Qué hacer |
|---|---|---|
| "Error de conexion con el backend" | uvicorn cerrado | Reabrir el paso 2 |
| "No hay preguntas cargadas" | Postgres caído | `docker compose up -d` en `backend/` |
| El juego no abre | Importación pendiente | `godot --headless --import` dentro de `game/` |

Las preguntas no se repiten dentro de una misma partida, pero **al reiniciar el juego se reinician**. Puedes demostrar varias veces sin problema.

## Dato para el jurado

El cronómetro es de **150 s por pregunta**. Para que el bloque se vea completo en poco tiempo, responde rápido: pasando los 75 s se activa la penalización por lentitud (y eso también es demostrable a propósito, si te preguntan por ella).
