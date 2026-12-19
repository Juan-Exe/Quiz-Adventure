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
El HUD muestra vida, avance y una moneda pequeña con el saldo numérico abajo a la izquierda. Los puntos de partida se calculan internamente y permanecen ocultos.
El cronómetro aparece cuando quedan 75 segundos o menos. Solo el resultado interno conserva medios puntos; el saldo visible usa monedas enteras. El indicador monetario muestra únicamente la cantidad, sin rótulos ni recuadro. El saldo pertenece a la
partida; usuarios y ranking siguen en las fases posteriores; el tutor Gemini ya ofrece pista y devolución final de la sesión. La tienda permite comprar en checkpoints; 50/50 y Congelar tiempo ya se activan desde los iconos de arriba a la derecha. Escudo, Doble puntos y Cambiar pregunta también se activan desde esos iconos. Escudo conserva la penalización de un fallo pero evita su daño; Doble puntos duplica solo la base del siguiente acierto; Cambiar pregunta conserva el tiempo y no consume la unidad si falla la solicitud.
Al completar cinco preguntas se abre un checkpoint con el tiempo detenido. Continuar inicia el siguiente bloque. Después de Difícil se puede finalizar o entrar a Master con la vida restante. Al cerrar el juego, el menú ofrece recuperar el último checkpoint; una derrota obliga a empezar otra aventura.

## Si algo falla en vivo

| Síntoma | Causa | Qué hacer |
|---|---|---|
| Error de conexión con opción Reintentar | Backend no disponible o solicitud fallida | Revisar Docker y reabrir el paso 2; después pulsar Reintentar |
| "Faltan preguntas" | Uno o más bloques no tienen contenido | Completar el banco y pulsar Reintentar |
| El juego no abre | Importación pendiente | `godot --headless --import` dentro de `game/` |

Las preguntas respondidas o vencidas se excluyen mientras quede contenido sin
usar en la dificultad. Si se agota todo el banco de esa dificultad, se permite
repetir para completar las cinco preguntas del bloque. Cada respuesta perdida
queda marcada en rojo y tambien avanza. Si no existe contenido ni
siquiera al reiniciar las exclusiones, se muestra una acción de recuperación.
Una nueva partida empieza con sus propias exclusiones y tres corazones.

## Dato para el jurado

El cronómetro es de **150 s por pregunta**. Para que el bloque se vea completo en poco tiempo, responde rápido: pasando los 75 s se activa la penalización por lentitud (y eso también es demostrable a propósito, si te preguntan por ella).

La moneda azul verdosa muestra el saldo sin decimales. Cada acierto o fallo presenta un aviso +N o −N que aparece, asciende y se desvanece; los bonos no superponen sus avisos.
