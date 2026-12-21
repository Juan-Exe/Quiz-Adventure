# Pruebas del prototipo

## Preparación del equipo y publicación de la fase 0

Se comprobó una copia obtenida exclusivamente de los archivos preparados para Git, sin reutilizar `.godot`, `.env` ni el entorno virtual de Juan Diego. Python 3.10.11 instaló las dependencias de `backend/requirements.txt` en un entorno nuevo. PostgreSQL 16 se ejecutó en un contenedor temporal con datos aislados: los dos scripts de carga insertaron 40 preguntas, diez por dificultad. La API respondió `status: ok`, el administrador devolvió HTTP 200 y el estado del tutor indicó falta de clave, como correspondía a esa configuración de prueba. No se consultó Gemini real.

La primera importación limpia con Godot 4.7.1 falló al procesar las fuentes con importación paralela; una segunda copia limpia reprodujo el cierre. Se configuró `editor/import/use_multiple_threads=false` en `game/project.godot` y una tercera copia sin caché completó la importación con salida 0. Esta opción afecta al editor y conserva los recursos, las fuentes y el comportamiento de la partida. [Referencia de Godot](https://docs.godotengine.org/en/stable/classes/class_projectsettings.html#class-projectsettings-property-editor-import-use-multiple-threads).

Resultados de la copia aislada:

| Comprobación | Resultado |
| --- | --- |
| Backend: `python -m unittest discover -s tests -v` | 25 pruebas, sin fallos. |
| Combate | 163 comprobaciones, sin fallos. |
| Puntuación | 45 comprobaciones, sin fallos. |
| Guardado | 28 comprobaciones, sin fallos. |
| Rediseño de tienda | 72 comprobaciones, sin fallos. |
| Animaciones de respuesta | 27 comprobaciones, sin fallos. |
| Tutor | 19 comprobaciones, sin fallos. |
| Presentación final | 10 comprobaciones, sin fallos. |
| Umbral de tiempo | 113 comprobaciones, sin fallos. |
| Integración HTTP general contra el fixture SQLite aislado en 8002 | 77 comprobaciones, sin fallos. |

Son 25 pruebas del backend y 554 comprobaciones de Godot. Esta validación prepara la publicación, pero no sustituye la comprobación de instalación en los PC de Brian y Valentina, que sigue pendiente en el plan. La guía de primera instalación está en [GUIA_INICIO_EQUIPO.md](GUIA_INICIO_EQUIPO.md).

Estas comprobaciones verifican las correcciones de la auditoría del 5 de diciembre de 2026. No requieren modificar el banco de PostgreSQL ni instalar dependencias adicionales a las del backend.

## Lógica del juego

Desde la raíz del proyecto:

```powershell
godot --headless --path game --script res://tests/test_combate.gd
```

En Windows, usar el ejecutable de consola de Godot permite ver todos los resultados en la terminal. El resultado esperado es `COMPROBACIONES=163 FALLOS=0` y código de salida 0.

Incluye puntos decimales, daño e indicador de vida, avance tras errores, exclusión de preguntas vencidas, protección frente a respuestas duplicadas, JSON inválido, cobertura de bloques y opciones de 255 caracteres. Sustituye las solicitudes y animaciones por auxiliares para aislar la lógica.

## API

Desde `backend/`:

```powershell
.\venv\Scripts\python.exe -m unittest tests.test_preguntas -v
```

Ejecuta cinco grupos de pruebas con subcasos de creación y edición. El servidor usa un puerto temporal y SQLite en memoria con 40 preguntas de prueba; no usa la sesión de PostgreSQL. Verifica CRUD, calificación, exclusiones, campos vacíos, espacios, opciones duplicadas y límites de longitud.

## Integración del juego con el backend

En una terminal, desde `backend/`:

```powershell
.\venv\Scripts\python.exe -m tests.fixture_server
```

En otra terminal, desde la raíz:

```powershell
godot --headless --path game --script res://tests/test_integracion.gd
```

El fixture escucha solo en `127.0.0.1:8001` y usa SQLite en memoria. El combate de esta prueba apunta expresamente a ese puerto; la configuración habitual sigue siendo `127.0.0.1:8000`. Cerrar el fixture descarta sus datos temporales.

La integración utiliza el combate, las solicitudes HTTP, el HUD y las animaciones reales. Acelera el tiempo del motor para recorrer victoria, derrota y recuperación de errores. Incluye un servidor que demora su respuesta para comprobar el resultado HTTP de timeout, errores HTTP, JSON inesperado, bancos incompletos y textos largos. Verifica que cada error avanza, conserva su punto rojo y cuenta para las cinco preguntas del bloque; tambien recorre una victoria con una respuesta perdida. El resultado esperado es `INTEGRACION_COMPROBACIONES=74 FALLOS=0`.

Los modos y rutas `/_test/` existen únicamente en el fixture de pruebas; no forman parte de la aplicación habitual. No ejecutar dos pruebas de integración simultáneas contra el mismo fixture, porque sus modos son compartidos.

## Revisión visual

Comprobar en una ventana de juego:

- Que las opciones cortas conservan su disposición y las largas se ajustan sin salir del área disponible.
- Que cada corazón mantiene sus tres cuadrados: Fácil pierde uno, Media dos, Difícil tres y Master seis.
- Que una desconexión presenta Reintentar y Volver al menú, pausando el tiempo.
- Que los botones de cierre permiten volver al menú o comenzar otra partida.
- Que el administrador muestra literalmente las etiquetas incluidas en el texto de una respuesta.

## Reglas conservadas en esta corrección

Cada bloque tiene cinco preguntas resueltas, contando tanto aciertos como pérdidas, incluidos los tiempos agotados. Cada pérdida conserva su punto rojo y avanza a la siguiente posición. La regla confirmada el 6 de diciembre otorga base +1 hasta los 75 segundos inclusive y aplica base −1,5 únicamente después. Hay checkpoints tras Fácil, Media y Difícil; Master es opcional y conserva la vida restante. Las dos puntuaciones se calculan por separado y solo el saldo se muestra. La tienda y todos los comodines, incluido el tutor Gemini, están implementados. Usuarios y ranking corresponden a las fases siguientes.

La indicación del autor sobre los corazones prevalece sobre la comparación inicial con fracciones del Excel: hay nueve cuadrados de vida y se consumen 1/2/3/6 por fallo. El diseño y sus animaciones originales quedan restaurados.

## Puntos y saldo de compra

Desde la raíz del proyecto:

```powershell
godot --headless --path game --script res://tests/test_puntuacion.gd
```

Resultado esperado: `PUNTUACION_COMPROBACIONES=45 FALLOS=0`.

El modelo usa unidades enteras de medio punto, mantiene resultado y saldo separados y registra cada movimiento una sola vez. La prueba cubre recompensas, gastos que conservan el resultado, saldo insuficiente, reintentos, penalizaciones con suelos independientes y una partida nueva sin datos heredados. La integración verifica los dos valores económicos internos y la actualización del único indicador visible: una moneda con el saldo numérico abajo a la izquierda. Los puntos de partida permanecen ocultos. La tienda y la puntuación persistente del perfil corresponden a las fases siguientes.


## Monedas enteras y avisos

El resultado interno conserva medios puntos, pero el saldo guarda monedas enteras. Cada recompensa o penalización de monedas se redondea al entero más cercano: 1,5 puntos corresponden a 2 monedas. Los precios de compra deben ser enteros; un costo fraccionario se rechaza antes de descontar saldo.

La moneda usa tonos azul y verde, con contorno oscuro. Los movimientos muestran +N o −N con aparición y desaparición suaves. Los avisos se encolan para no superponerse con los bonos. La moneda permanece fija durante el zoom del combate. Al estar en cero, un fallo sigue mostrando su penalización, pero no genera saldo negativo.

Las pruebas incluyen saldo entero tras aciertos lentos, rechazo de precios con fracciones, fade in, ascenso, fade out, avisos negativos, cola de bonos y estabilidad del indicador durante ataques.

## Checkpoints y recuperación local

```powershell
godot --headless --path game --script res://tests/test_guardado.gd
godot --headless --path game --script res://tests/test_guardado.gd -- preparar
godot --headless --path game --script res://tests/test_guardado.gd -- recuperar
```

La primera orden comprueba 28 casos. Las dos siguientes escriben y recuperan en procesos separados de Godot; la reapertura comprueba dos casos. Los archivos de estas pruebas son exclusivos (`test_guardado_aislado.json`) y no sustituyen el checkpoint del jugador.

La integración verifica pausa durante más de 150 segundos del motor, bloqueo de entradas, reintento de guardado, recuperación desde el menú tras cerrar a mitad de bloque, puntos rojos, exclusiones y bonos sin duplicación. Comprueba también finalizar tras Difícil sin bono perfecto de cuatro bloques, aceptar Master, sumar 17 en un acierto rápido y perder con daño de seis cuadrados conservando la vida de entrada. La derrota invalida el checkpoint y su backup.

El archivo habitual es `user://checkpoint_v1.json`, con versión, comprobación de integridad y copia anterior válida. Se escribe mediante temporal y confirmación por renombrado; el botón Continuar queda bloqueado si no se confirma el guardado. Un marcador de cierre impide recuperar copias antiguas tras derrota, victoria o nueva aventura.

Revisión visual realizada en ventana Godot de 1280 × 720: checkpoint 1, checkpoint 3 y Finalizar aventura. Tipografía, panel azul verdoso, corazones originales y moneda inferior sin etiquetas conservados. La ventana incorpora ahora la tienda; su vista fue aprobada por el autor.

Para repetir la revisión visual, con el fixture aislado abierto:

```powershell
godot --path game --script res://tests/ver_checkpoint.gd -- cp1
godot --path game --script res://tests/ver_checkpoint.gd -- cp3
```

Ese auxiliar recorre preguntas reales del fixture en el puerto 8001 y se detiene en el checkpoint solicitado. Usa un archivo de prueba propio. No ejecutarlo a la vez que la integración, porque comparten el fixture.

La navegación tiene una comprobación adicional independiente:

```powershell
godot --headless --path game --script res://tests/test_navegacion.gd
```

Resultado: `NAVEGACION_COMPROBACIONES=5 FALLOS=0`. Verifica dobles pulsaciones de Jugar, Reiniciar y Menú sin duplicar escenas, además del estado limpio y de conservar servidor y ruta de guardado al reiniciar.

La integración también puede usar un fixture independiente en `127.0.0.1:8002`, pasando `-- --fixture-8002` a su comando. Así se ejecutó la última comprobación mientras la vista manual seguía usando el puerto 8001.

## Tienda y primeros efectos — 6 de diciembre de 2026

```powershell
godot --headless --path game --script res://tests/test_tienda.gd
godot --headless --path game --script res://tests/test_comodines.gd
```

Resultados observados: `TIENDA_COMPROBACIONES=42 FALLOS=0` y `COMODINES_COMPROBACIONES=37 FALLOS=0`.

La tienda verifica límites, desbloqueos, saldo insuficiente, curación, doble clic, fallo de escritura sin cobro ni entrega y recuperación del inventario. La lógica de efectos verifica 30 segundos exactos de congelación, frames que cruzan su final, respuesta durante la pausa, limpieza entre turnos, combinación con 50/50, opciones eliminadas no seleccionables, rechazo de JSON inválido y respuestas antiguas sin consumir inventario.

Para integración con las rutas HTTP reales, iniciar un fixture separado en 8003 desde `backend/`:

```powershell
.\venv\Scripts\python.exe -c "from tests.fixture_server import crear_fixture; import uvicorn; app, engine = crear_fixture(); uvicorn.run(app, host='127.0.0.1', port=8003, log_level='warning')"
```

Después, desde la raíz del proyecto:

```powershell
godot --headless --path game --script res://tests/test_integracion_comodines.gd
```

Resultado observado: `INTEGRACION_COMODINES_COMPROBACIONES=26 FALLOS=0`. Recorre comprar, activar, responder y recuperar los usos guardados. Comprueba fallos HTTP, JSON inválido y timeout real; 50/50 no registra intentos de respuesta falsos. El contador de intentos existe únicamente en el fixture. No ejecutar esta prueba a la vez que la integración general contra el mismo puerto.

La API normal añade `GET /preguntas/{pregunta_id}/mitad`: devuelve el identificador y dos opciones incorrectas que pueden descartarse, sin revelar la clave ni calificar un intento. Las pruebas de API incluyen las cuatro letras como correcta y pregunta inexistente.

El gasto ocurre al comprar; activar no vuelve a cobrar. El consumo se refleja en `disponibles` y `usados` y se guarda al siguiente checkpoint. Cerrar a mitad de un bloque restaura el checkpoint anterior completo, incluido su inventario, según la política acordada. La espera de la API pausa tanto el reloj como el tiempo efectivo de congelación.

Los iconos de 50/50 y congelar aceptan ratón y teclado durante una pregunta válida. Los iconos de Escudo, Doble puntos y Cambiar pregunta también se activan desde el inventario; el corazón se aplica en la tienda. El estado de congelación aparece sin recuadro, junto al inventario superior derecho. La revisión nativa en 1280 × 720 verificó ambos clics y la respuesta posterior; corazones, moneda y paleta conservados.

Para la demostración visual, usar otro fixture en 8002 y ejecutar:

```powershell
godot --path game --script res://tests/ver_comodines.gd
```

Ese auxiliar compra 50/50 y congelar mediante la tienda real y abre Media con 72 segundos para mostrar el reloj. Usa preguntas y guardado de prueba exclusivos.

## Escudo, Doble puntos y Cambiar pregunta — 6 de diciembre de 2026

```powershell
godot --headless --path game --script res://tests/test_comodines_avanzados.gd
godot --headless --path game --script res://tests/test_integracion_avanzados.gd
```

La primera orden verifica 43 comprobaciones de lógica. La segunda requiere el fixture actualizado de 8003 descrito arriba y verifica 24 comprobaciones de integración. Ambas terminaron sin fallos.

- Escudo bloquea el daño de un fallo o timeout, conservando la penalización económica, la marca roja y la pérdida de bonos limpios. Un acierto conserva la protección. El impacto bloqueado mantiene al héroe en su pose de reposo.
- Doble puntos multiplica únicamente la base del siguiente acierto. Un fallo conserva el efecto; rapidez, lentitud y bonos se calculan por separado. Master rápido da 33 puntos y Master tardío 30,5 con el efecto.
- Cambiar pregunta usa el endpoint de selección existente, excluyendo la pregunta actual y las usadas en su combinación de tema y dificultad. Solo consume la unidad tras recibir una candidata válida. Mantiene el tiempo, el resultado y el progreso. Un error HTTP, JSON inválido, respuesta antigua o falta de alternativa no consume la unidad ni pierde los efectos de la pregunta original.
- Un cambio exitoso termina 50/50 y congelación, y conserva Escudo y Doble puntos pendientes. Estos dos efectos se incluyen en el checkpoint y se validan contra su inventario de activaciones. Los archivos anteriores sin el nuevo campo siguen siendo válidos.

La integración prueba las cuatro rutas de fallo del cambio, incluido timeout real; combina los cinco efectos, restaura protecciones tras reabrir y recorre Master hasta victoria sin conceder bonos limpios después de un fallo protegido. Usa SQLite y guardado exclusivos de pruebas.

Demostración con compras reales, en el fixture de 8002:

```powershell
godot --path game --script res://tests/ver_comodines.gd -- --avanzados
```

Recorre los tres bloques normales, compra los objetos cuando se desbloquean y abre Master con Escudo, Doble puntos y Cambiar pregunta disponibles. Tiene su propio archivo `test_avanzados_visual.json`.

Revisión nativa realizada en 1280 × 720: los tres iconos activados con ratón, cambio de pregunta conservando Escudo y Doble pendientes, fallo de Master con penalización de seis monedas y sin daño, y acierto posterior con recompensa de 33 monedas. Los estados activos se muestran con la misma paleta, sin recuadros nuevos. Pasaron también las 74 comprobaciones del recorrido general y las 26 de integración de los primeros efectos.

## Tutor de IA — 6 de diciembre de 2026

Desde `backend/`:

```powershell
.\venv\Scripts\python.exe -m unittest tests.test_tutor -q
```

Resultado actualizado: 13 pruebas sin fallos (incluyen las cinco pruebas base del banco). Se comprueban versiones inmutables después de editar preguntas, calificación y 50/50 sobre el original, solicitudes repetidas, recuperación de una pista con otra versión de pregunta, compatibilidad con respuestas guardadas anteriormente, conflictos de resumen, pista que revela opción, cobertura del resumen, errores inventados explícitos y formato del envío de la clave únicamente como cabecera de Google.

Desde la raíz, con el fixture actualizado de 8003 descrito antes:

```powershell
godot --headless --path game --script res://tests/test_tutor.gd
godot --headless --path game --script res://tests/test_integracion_tutor.gd
```

Resultados: `TUTOR_COMPROBACIONES=19 FALLOS=0` e `INTEGRACION_TUTOR_COMPROBACIONES=20 FALLOS=0`. El proveedor de estas pruebas es simulado y la interfaz lo identifica como tal. No ejecutar integraciones simultáneas contra el mismo fixture.

Cobertura: desbloqueo y compra por diez monedas; pausa al generar y leer; relectura; errores HTTP y JSON sin consumo; respuestas antiguas; registro de selecciones y tiempo agotado; recuperación del historial e inventario; migración de seis a siete artículos; resumen de veinte turnos; devolución gratuita tras victoria y derrota anterior al primer checkpoint; resultado factual y reintento cuando falla el servicio. La derrota temprana se provoca con vida reducida solo en el entorno de prueba.

Regresión realizada: combate 163, guardado 28, tienda 42, comodines 37, integración general 74, primeros efectos 26 y efectos avanzados 24 comprobaciones, todas sin fallos. No se modificó el diseño de corazones.

Pruebas reales adicionales con Gemini: pista y resumen de veinte aciertos observados en una ventana nativa de Godot, y consulta mixta de tres turnos (acierto, error y tiempo agotado) con el modelo `gemini-3.1-flash-lite`. La muestra usa preguntas SQLite y guardado propios; no altera el banco normal ni demuestra eficacia pedagógica. Las salidas de IA varían y deben revisarse.

Para repetir la demostración real, iniciar desde `backend/` un servidor separado:

```powershell
.\venv\Scripts\python.exe -c "from tests.fixture_server import crear_fixture; from app.tutor import Gemini; import uvicorn; fixture, engine = crear_fixture(Gemini()); uvicorn.run(fixture, host='127.0.0.1', port=8004, log_level='warning')"
```

Después ejecutar `godot --path game --script res://tests/ver_tutor.gd`. Consume solicitudes reales de Gemini. Resuelve diez preguntas de prueba, compra la pista y espera a que se cierre su ventana; luego termina veinte preguntas y abre la devolución completa. Usa `test_tutor_visual.json`.

## Regresión de la pista después de recuperar un checkpoint

Con el fixture actualizado en 8003, ejecutar desde la raíz del proyecto estos comandos en orden, sin reiniciar el fixture entre ellos:

```powershell
godot --headless --path game --script res://tests/test_recuperacion_tutor.gd -- preparar
godot --headless --path game --script res://tests/test_recuperacion_tutor.gd -- recuperar
```

Resultados: tres comprobaciones en la preparación y nueve en la recuperación, sin fallos. Son dos procesos distintos de Godot. El primero completa diez preguntas, compra la pista, la consulta en la pregunta once y cierra con la ventana abierta. El segundo recupera el checkpoint y consulta una pregunta de otra versión en el mismo turno, conservando sesión y compra.

Para que el cambio de versión sea determinista, la preparación edita el enunciado de la pregunta jugada exclusivamente en el fixture SQLite. El banco habitual no participa. Se usan los archivos exclusivos `test_recuperacion_tutor.json` y `test_recuperacion_tutor_meta.json`.

La recuperación comprueba respuesta válida sin conflicto 409, un solo uso consumido, ningún cobro adicional, pausa durante lectura, reanudación desde el mismo tiempo, relectura sin nueva consulta y registro correcto al responder. Las pruebas del backend también verifican que una respuesta anterior coincidente se reutiliza sin volver a generar y que otra versión no hereda esa pista.

Después de la corrección pasaron también las 19 comprobaciones locales y las 20 de integración del tutor, junto con las 13 pruebas del backend. Las pruebas HTTP del juego utilizan el proveedor simulado identificado en la interfaz; no consumen solicitudes de Gemini. No se modificaron escenas, estilos, iconos, sprites ni el código de interfaz del juego.

## Frontera de los 75 segundos — regla confirmada

```powershell
godot --headless --path game --script res://tests/test_umbral_tiempo.gd
godot --headless --path game --script res://tests/test_integracion_umbral.gd -- --fixture-8003
```

Resultados: `UMBRAL_TIEMPO_COMPROBACIONES=113 FALLOS=0` e `INTEGRACION_UMBRAL_COMPROBACIONES=47 FALLOS=0`. La segunda prueba requiere el fixture actualizado de 8003 y no debe ejecutarse simultáneamente con otras integraciones sobre ese servidor.

El acierto a los 75 s exactos cuenta como rápido: base +1 y sin incrementar el contador de lentitud. La penalización de 1,5 se aplica únicamente después de 75 s. Se prueban 74,999, 75 y 75,001 s en las cuatro dificultades, con y sin Doble puntos, que duplica solo la base. No se redondea el tiempo a segundos enteros para puntuar. El saldo mantiene su redondeo a monedas enteras.

Las comprobaciones incluyen congelación en la frontera, veinte aciertos exactos con bono perfecto (220 puntos y monedas), y un acierto un milisegundo tarde que excluye ese bono (197,5 puntos y 198 monedas). El recorrido HTTP comprueba que un timeout al calificar conserva el instante de selección, permite reintentar y no vuelve lenta una respuesta elegida a los 75 exactos. También recupera el checkpoint 2 y completa los veinte turnos conservando su clasificación rápida.

Regresión posterior: combate 163, comodines avanzados 43, guardado 28 y puntuación 45 comprobaciones, todas sin fallos. En total, 439 comprobaciones entre estas pruebas y las dos nuevas. No se cambiaron escenas ni recursos visuales.

## Rediseño nativo del combate — 6 de diciembre de 2026

Referencia visual: [archivo de Figma de Quiz Adventure](https://www.figma.com/design/g8R0hzWCq9e79BuR5eCllN/Untitled?node-id=0-1). El nuevo corazón y los marcos del enunciado y respuestas se construyen con geometría y controles nativos de Godot. No se importaron imágenes planas ni SVG para estos elementos.

Elementos editables en `game/scenes/combate.tscn`:

- `CapaVida/Corazones`: ancho y colores del corazón en el inspector; mantiene tres piezas por corazón, nueve unidades de vida y la animación de pérdida.
- `Enunciado`: fondo y márgenes mediante su StyleBoxFlat; `MarcoDecorativo` expone colores, grosor, separación y tamaño de las esquinas.
- `Enunciado/Texto`: Label independiente con límites de tamaño de fuente ajustables y adaptación al espacio interior del panel.
- `Respuestas/RespuestaN/MarcoDecorativo`: bordes, remates y muescas adaptables. Los botones mantienen su texto nativo, interacción y colores de acierto y error.

Verificación automática sobre este rediseño: combate 163, comodines avanzados 43, frontera de tiempo 113, integración general 74 e integración del tutor 20 comprobaciones; total 413, sin fallos. Las integraciones utilizan el fixture SQLite de 8003 con tutor simulado. Tras el último ajuste de las propiedades del inspector se repitieron las 163 comprobaciones de combate, sin fallos.

Se revisó la ventana nativa con respuestas cortas y opciones de 255 caracteres, tanto en 1280 × 720 como maximizada. Se observaron avance tras respuestas incorrectas, pérdida por piezas del corazón, marcos y texto completos. Una comprobación adicional del enunciado con 120, 350 y 600 caracteres verificó que el texto medido cabe dentro del panel y que el límite de fuente del inspector se aplica.

Vista interactiva aislada, con el fixture actualizado de 8003 en ejecución:

```powershell
godot --path game --script res://tests/ver_redisenio.gd
godot --path game --script res://tests/ver_redisenio.gd -- larga vida=7
```

La vista utiliza `test_redisenio_visual.json`, sin modificar el guardado habitual. El modo `larga` cambia las opciones del fixture; reiniciar ese servidor de pruebas antes de volver a la muestra corta. El rediseño de la tienda queda pendiente de su referencia específica.

### Ajuste de hover y resultado dentro del contorno

El relleno de las respuestas se dibuja ahora con el mismo polígono que el borde interior, incluidas las muescas laterales. Los StyleBox de los botones conservan los márgenes de texto, pero no dibujan un rectángulo de fondo que desborde ese contorno. Hover y foco resaltan el interior en azul verdoso; acierto y fallo usan verde y rojo contenidos en esa misma geometría. Los bordes exteriores mantienen su color oscuro y los textos de resultado conservan contraste al deshabilitarse el botón. La siguiente pregunta limpia el estado y su color de texto.

Verificación posterior: 163 comprobaciones de combate y 74 de integración, sin fallos. Revisión visual nativa de los cuatro estados y del cambio de resaltado entre botones, sin errores en el registro de Godot.

Para comparar los estados en una vista pausada del fixture de 8003:

```powershell
godot --path game --script res://tests/ver_redisenio.gd -- estados
```

Esta vista comparativa muestra normal, hover/foco, acierto y fallo sin resolver nuevas preguntas. Para jugar el recorrido, ejecutar la vista sin `estados`.

Corrección posterior de la continuidad del color: la banda entre el borde exterior y el contorno interior tiene ahora un relleno continuo que impide ver el escenario entre sus trazos. Hover, presión y resultados usan un relleno opaco dentro del contorno; el marco conserva sus capas y se matiza con el resultado. El estado normal mantiene la transparencia del centro. Se revisaron los cuatro estados en ventana de 1280 × 720 y maximizada; las 163 comprobaciones de combate pasaron de nuevo y el registro visual no presentó errores. La vista comparativa corta también reajusta sus textos y alturas aunque el fixture hubiese usado previamente opciones largas.

### Reconstrucción de las piezas originales y borde consistente

La implementación vigente de las respuestas está en `game/scripts/hud/marco_respuesta.gd`. Reconstruye con geometría nativa las piezas medidas en Figma: placas laterales, remates completos, panel central, sombra interior y triángulos. El SVG descargado a `Downloads/Respuesta.svg` se consultó únicamente para leer las medidas y los colores; no es un recurso del juego. El fondo normal también es opaco (`#4B6D79`), conforme a esa referencia. Los resultados usan tonos apagados (`#4E6F65` y `#765860`). Los corazones conservan el bisel interior y ya no dibujan sombra exterior.

Los laterales y triángulos se generan por reflexión de una misma forma, con iguales márgenes y grosores. Las puntas conservan su unión aguda, sin el recorte en bisel que aplicaba la función genérica de expansión de polígonos. `espacio_puntas` define una separación predeterminada simétrica de dos unidades de referencia. Los triángulos, incluido su trazo, permanecen dentro del panel. El borde interior mantiene el mismo color oscuro al pasar por normal, hover, acierto y fallo; no se aclara a blanco.

Las respuestas cortas conservan la proporción de la referencia mediante celdas de 621 × 134. Las largas amplían el centro sin estirar las puntas; su distribución deja espacio para leer opciones de 255 caracteres, incluida la muestra de 255 letras W. Las 163 comprobaciones de combate pasaron sin fallos después del ajuste de espacio. Se revisaron visualmente los cuatro estados y los remates agudos en la ventana nativa, sin errores de Godot.

### Acabado vigente: detalles definidos y posición inferior

Se conserva el ancho alineado con los extremos del enunciado (márgenes 254 y 251), con celdas cortas de 90 de alto y separación entre filas de 20. Las respuestas cortas vuelven a la zona inferior: desplazamientos verticales -326 y -126 desde el borde inferior. Las largas amplían el bloque hacia arriba conservando separación respecto del enunciado y margen inferior.

El centro toma directamente el StyleBox del enunciado, incluido su color y su opacidad de 0,7; no hay placas opacas por debajo. Una franja estrecha de color azul del marco hace visibles las dos líneas originales. Se mantienen remates simétricos de tamaño fijo, placas laterales y triángulos contenidos, con trazos suavizados. Normal, hover, acierto y fallo conservan la misma geometría y el borde oscuro. La sombra exterior del corazón sigue eliminada.

Verificación: 163 comprobaciones de combate sin fallos, incluidas opciones largas y límites de pantalla. Se revisó la vista nativa de los cuatro estados a 1280 × 720; el registro de Godot no presentó errores.

### Detalles visibles de la referencia

La escala de los adornos es ahora independiente de la altura de las filas (escala_detalles = 1). Se conservan el ancho alineado, la posición inferior, la altura de fila de 90 y el fondo común con opacidad 0,7. Se recuperan la placa exterior de 3, la pieza de remates con su trazo de 4 y el frente con borde de 4, separación de 3,3 y borde interior de 2, medidos en la referencia. Las tapas se recortan a partir de la pieza original antes de posicionarlas, por lo que no se estiran sus pendientes. Los triángulos conservan las dimensiones de referencia y el centro mantiene su transparencia. Los márgenes del texto se ajustaron al contorno recuperado.

Se revisaron los cuatro estados en la ventana nativa de 1280 × 720, comprobando la presencia de las capas y los triángulos. Las 163 comprobaciones de combate pasaron y el registro de la vista no presentó errores.

### Largo fijo de los remates

Se acortó exclusivamente el alcance horizontal de las puntas. ancho_remate tiene un valor predeterminado de 70 unidades de referencia, frente a unas 130 anteriores, y se puede ajustar en el inspector. Se traslada el extremo completo, sin comprimir la diagonal ni cambiar el espesor de su trazo. La medida es independiente del ancho del botón y se refleja por igual en las cuatro esquinas y los cuatro estados. Se mantienen dimensiones, posición, capas, triángulos y transparencia del resto del control.

Se revisó la vista nativa con los cuatro estados y el registro de Godot no mostró errores. Este ajuste es únicamente geométrico; no se modificó la lógica de partida.

## Ambiente animado de combate — 6 de diciembre de 2026

La escena ambiente_combate.tscn se instancia dentro de FondoCombate. Su bruma, hierba y hojas quedan detrás de los personajes y de toda la interfaz; ambos controles usan MOUSE_FILTER_IGNORE. La lógica de respuestas, vida, puntos, checkpoints, tienda y tutor no se modifica.

- Bruma: shader CanvasItem en Compatibility, con deriva lenta y máscaras verticales sobre las montañas y la zona de nubes. No afecta al suelo ni desenfoca la escena completa.
- Hojas: 14 hojas procedurales en verdes y tonos secos de la paleta, con giro, caída suave y aparición/desaparición gradual. No requieren sprites nuevos.
- Hierba: 36 pequeñas matas nativas con tres briznas cada una; inclinación variable con ráfagas. La semilla fija mantiene sus posiciones al redimensionar.
- Actualización de la simulación a un máximo de 30 Hz. Los materiales son locales a cada instancia de escena. El proceso cosmético se desactiva en headless.

Ajustes en el inspector de FondoCombate/Ambiente: activo, viento, intensidad_bruma, cantidad_hojas y cantidad_matas. La animación en el editor es opcional. No se añadieron controles al HUD.

El fondo sigue siendo una imagen única. La bruma se localiza sobre sus zonas de cielo y montañas, no se inserta físicamente entre capas de nubes. Un fondo separado por capas permitiría después ocultaciones y paralaje más precisos.

Vista manual con el fixture aislado actualizado en 8003:

~~~powershell
godot --path game --script res://tests/ver_ambiente.gd
~~~

Esta vista pausa la pregunta y mantiene la ambientación en movimiento; no representa una pausa aplicada a las partidas normales. Se observaron cambios de posición y giro de las hojas, oscilación de la hierba y deriva de la bruma en varias capturas de la ventana nativa de 1280 × 720. El registro de esa vista quedó sin errores de shader o de geometría. Las 163 comprobaciones de combate pasaron tras corregir la geometría de las briznas para evitar cruces al inclinarse.

## Ambiente distribuido y progresivo — 7 de diciembre de 2026

Las hojas se distribuyen por toda la altura del lienzo con una secuencia espaciada, desde el cielo hasta la zona inferior. Su trayectoria cruza de lado a lado; ya no se limita a la franja central. Se conserva la posición de las hojas existentes cuando aumenta su cantidad. El desplazamiento se integra en el tiempo y el viento se ajusta gradualmente para evitar saltos.

Perfiles derivados de la dificultad actual: Fácil 10 hojas/viento 0,45; Media (intermedio) 16/0,65; Difícil 22/0,90; Master 26/1,0. La actualización se integra en el refresco de la escena y también se aplica al recuperar checkpoints, sin añadir datos de ambiente al guardado.

El césped se simplificó a 44 matas con dos briznas y alturas de 11 a 26 unidades, conservando su movimiento. Sus posiciones y márgenes se comprueban contra el verde principal del PNG. La capa Hierba tiene una máscara por píxel que respeta el recorte KEEP_ASPECT_COVERED; los caminos beige y las manchas amarillentas no reciben césped. La máscara solo afecta a la hierba, por lo que las hojas pueden atravesar toda la pantalla.

Validación: 33 comprobaciones de terreno y perfiles (1280 × 720, 1920 × 1080 y 2560 × 1080), 163 de combate y 74 de integración, sin fallos. Se comprobó visualmente la presencia de hojas en las zonas alta y baja; el registro nativo quedó sin errores.

La siguiente vista mantiene la pregunta pausada y alterna solo el ambiente de Fácil, Media y Difícil cada 12 segundos para comparar:

~~~powershell
godot --path game --script res://tests/ver_ambiente.gd -- comparar
~~~

En la partida normal el ambiente sigue el bloque de dificultad real; no alterna por tiempo.

## Auditoría final de ambiente y respuestas — 7 de diciembre de 2026

### Ambiente por dificultad y recuperación

Se verificó el recorrido real de Fácil, Media, Difícil y Master con el fixture SQLite. Los tres checkpoints se guardan y reabren conservando el perfil de hojas, puntos, saldo, preguntas y vida. La última recuperación se ejecuta además en un proceso distinto de Godot, que continúa hasta la victoria de veinte aciertos con 220 puntos.

Se corrigió un desfase: al recuperar Media o Difícil, el objetivo de viento era correcto, pero su intensidad inicial podía empezar en Fácil. Recuperar aplica ahora la intensidad inmediatamente. Los cambios normales de bloque mantienen su transición gradual. El ambiente se deriva de la dificultad y no requiere cambiar el formato del guardado.

### Hover y confirmación de respuestas

El fondo mantiene su RGB original. El hover aumenta su opacidad hasta 0,92 con entrada de 0,18 s y salida de 0,26 s, acompañadas por una iluminación interna; el brillo no sobresale del marco. Se conserva el foco de teclado sin dejar el hover pegado tras retirar el mouse.

El acierto presenta un pulso interior, un barrido luminoso y una marca breve «Correcta». El fallo abre el marco en dos fragmentos por una grieta, con una sacudida corta y la marca «Incorrecta». El texto de la opción permanece legible. La opción correcta también se identifica cuando se selecciona una incorrecta. No se sustituye el fondo completo por verde o rojo. Las animaciones de ataque existentes continúan.

Son efectos visuales: no desplazan el área de clic ni añaden esperas al cálculo de puntuación. La siguiente pregunta limpia el resultado. Los fallos HTTP no muestran una confirmación ni una fractura.

### Comprobaciones automatizadas

| Comprobación | Resultado |
|---|---|
| Terreno, distribución de hojas y perfiles | 33 sin fallos |
| Fade, resultado, fractura y reinicio visual | 15 sin fallos |
| Lógica y geometría del combate | 163 sin fallos |
| Checkpoints del ambiente y recuperación entre procesos | 18 + 6 sin fallos |
| Recorrido HTTP general, monedas, errores y tienda | 75 sin fallos |
| Integración del tutor | 20 sin fallos |
| Comodines avanzados | 24 sin fallos |
| Recuperación del tutor entre procesos | 3 + 9 sin fallos |

Total: 366 comprobaciones sin fallos. Las integraciones utilizan únicamente el fixture SQLite aislado en 8003 y guardados propios de pruebas. El tutor de esas pruebas es simulado; esta revisión no vuelve a validar el proveedor real de Gemini.

Comandos nuevos desde la raíz:

~~~powershell
godot --headless --path game --script res://tests/test_respuestas_animadas.gd
godot --headless --path game --script res://tests/test_integracion_ambiente.gd -- --fixture-8003 preparar
godot --headless --path game --script res://tests/test_integracion_ambiente.gd -- --fixture-8003 recuperar
godot --path game --script res://tests/ver_respuestas_animadas.gd
~~~

La vista de respuestas pausa el reloj y permite probar ambos resultados sin modificar una partida normal. Sus botones de demostración no envían respuestas ni cambian puntos.

### Revisión visual de las respuestas

Se comprobó la vista nativa de 1280 × 720: iluminación interior al enfocar, confirmación breve de acierto y apertura del marco por una grieta al fallar. Los detalles del contorno permanecen y el fondo conserva su tono. El registro de errores de la vista quedó vacío. La vista interactiva queda abierta para comparar ambos resultados; no modifica la partida del jugador.


## Hover sin blanco y transición de preguntas — 7 de diciembre de 2026

### Hover y resultados

Se retiraron los rótulos Correcta e Incorrecta. Se conserva el destello y barrido del acierto y la fractura del fallo. El hover ya no utiliza el resplandor de anillos del acierto: funde el fondo hacia azul verdoso oscuro (#3e5b5c) con opacidad 0,92 y una luz interior amplia (#527c7e), sin aclarar los bordes. Las franjas de esa luz se dibujan sin contornos para evitar líneas entre ellas. Los remates y el contorno mantienen sus colores y medidas.

### Entrada y salida entre preguntas

La pregunta anterior sale en 0,20 s; después cambia el contenido y entra el enunciado en 0,28 s, con las opciones escalonadas cada 0,035 s. Se conservan posiciones y proporciones. Se bloquean clics y comodines durante la presentación y el reloj empieza al terminar. Cambiar pregunta conserva el tiempo disponible y una presentación posterior cancela la anterior.

### Validación

Pasaron 25 comprobaciones de animación y transición después del último ajuste de hover. Durante la implementación de la transición también pasaron 163 de combate, 75 de integración general, 24 de comodines avanzados, 20 del tutor, 12 de recuperación del tutor y 24 de recuperación del ambiente: 343 comprobaciones en conjunto. Las integraciones usan el fixture aislado y un tutor simulado. La demostración interactiva pasa a la siguiente pregunta tras cada resultado y no modifica partidas normales.


Revisión visual final en la ventana nativa de 1280 × 720: el foco muestra el fondo azul verdoso sin halo blanco, con los colores originales de los bordes y sin rayas en la iluminación interior. El registro de errores de esa vista quedó vacío.


### Corrección del contorno claro durante el acierto

La captura del usuario mostró que el pulso del acierto aún dibujaba anillos claros en el interior del marco. Se eliminó por completo esa función y su llamada. El acierto conserva únicamente el barrido interior; el hover mantiene su fondo azul verdoso. El contorno conserva sus colores originales en ambos estados. Las 25 comprobaciones de animaciones y transición pasaron tras este cambio.


Se revisó visualmente el acierto en la ventana nativa: el barrido cruza el interior sin crear el anillo claro señalado en la captura. El registro de errores de la vista quedó vacío.


### Rebote del botón completo al acertar

Se eliminó el icono de check: el feedback solicitado es movimiento del botón completo. El acierto conserva el barrido interior y ahora anima uniformemente el Button, su texto y su marco: compresión inicial a 0,985, expansión a 1,035 con un pequeño salto y asentamiento hasta la escala 1 en 0,46 s. El pivote original se restaura al terminar, al limpiar el resultado o al interrumpir con otro resultado. La fractura y la sacudida del fallo permanecen. No se añade contorno claro ni rótulo de resultado.

Pasaron 26 comprobaciones de animaciones y transición, verificando también que el movimiento alcance al botón completo, termine en la escala y pivote originales y no se transfiera al fallo siguiente.


### Barra de comodines: mostrar únicamente compras de la partida

La barra y cada botón empiezan ocultos. Un comodín aparece únicamente cuando su inventario registra una compra confirmada; los artículos sin comprar permanecen ocultos y no ocupan espacios entre los iconos. Los comprados se agrupan a la derecha y conservan los estados de disponible, activo o usado. El catálogo de la tienda y el resumen gratuito del tutor al finalizar no se modifican.

Pasaron las 75 comprobaciones de integración. Se verificó expresamente que la partida inicial no muestre comodines, una compra real muestre solo su icono, recuperar un checkpoint mantenga el icono comprado y una nueva partida oculte las compras anteriores.


### Inicio de partida sin destello de contenido de ejemplo

Al entrar al combate, el enunciado y las opciones de referencia de la escena quedaban visibles durante la carga HTTP y después se desvanecían antes de mostrar la pregunta real. La inicialización ahora oculta ambos grupos, vacía sus textos y deshabilita las respuestas antes de iniciar la carga. La primera pregunta entra directamente, sin una fase de salida previa; se conserva la transición entre preguntas posteriores y el reloj empieza cuando termina la entrada.

Pasaron 27 comprobaciones de animaciones y 76 de integración HTTP (103 en total). Se verificaron expresamente el estado inicial vacío y oculto y la entrada directa de la primera pregunta, además del recorrido de partida, compras y recuperación.


## Recuperación del tutor ante saturación de Gemini — 7 de diciembre de 2026

### Diagnóstico

El backend tenía la clave configurada y recibía de Gemini 3.1 Flash-Lite un HTTP 503 con el diagnóstico de alta demanda del modelo. Se reprodujo el fallo en una consulta real, incluidos tres intentos. No era un error del guardado ni del formato del historial. El endpoint /tutor/estado indica configuración, no salud del proveedor.

### Ajuste aplicado

Se añadieron hasta tres intentos para HTTP 500, 502, 503 y 504 y fallos de conexión, con esperas crecientes y variación aleatoria. Se comparte el presupuesto de espera de la consulta y se respeta Retry-After si cabe en ese plazo. Los errores de configuración, contenido y cuota no se repiten automáticamente. Se mantienen el guardado de respuestas válidas, la relectura sin otra generación y la conservación del resultado o comodín ante fallos.

Se comprobó que Gemini 3.5 Flash-Lite estaba disponible y respondía a una pista real. Se actualizó el modelo local, el predeterminado del backend, el ejemplo de configuración y la documentación. Se reinició únicamente el servicio API para aplicar el cambio. La clave sigue únicamente en backend/.env, excluido de Git. No se modificaron las pantallas ni la estética del juego.

### Verificación

Pasaron 20 pruebas del backend, incluidas siete nuevas de recuperación tras errores transitorios, límite de intentos, Retry-After, presupuesto de tiempo y errores que no deben repetirse automáticamente. Prueba real por HTTP con siete respuestas incorrectas de Fácil y Media: HTTP 200, origen gemini, cero aciertos, siete errores, historial completo y 2658 caracteres, en 12,98 segundos. Repetir exactamente la solicitud recuperó la misma respuesta guardada. Esta consulta se hizo en una sesión propia de comprobación, sin alterar la partida del jugador.

El ajuste mejora la recuperación, pero no garantiza que Google esté siempre disponible. Referencias: [Reintentos de Gemini](https://aistudio.google.com/docs/troubleshooting#retry-strategy) y [Gemini 3.5 Flash-Lite](https://aistudio.google.com/docs/models/gemini-3.5-flash-lite).



## Tienda reconstruida desde el SVG de Figma — 13 de diciembre de 2026

Se descargó el frame 10:4 desde el navegador integrado ya autenticado. La copia se conserva en `docs/referencias/tienda-figma.svg`, junto con las medidas y adaptaciones de contenido en `docs/referencias/tienda-figma.md`. No se carga como textura ni como interfaz plana dentro de Godot.

La tienda usa contornos nativos con medidas del original: paneles con rectángulo exterior de 5 px, rectángulo interior y contorno redondeado de 3 px; radio interior de 28.5 px. Cada tarjeta mide 420 × 140, las columnas están separadas por 15 px y los dos contornos cóncavos usan radios de 23.5 y 24 px. Se recuperaron las estrellas huecas, las cuatro líneas ahusadas y los rombos del título. Los trazos incorporan textura fina con antialias y sombra interior; se documenta que los filtros de SVG y el dibujo nativo no son equivalentes píxel a píxel.

Los colores se toman de la referencia. Se neutraliza el azul de los iconos solo en la tienda. Comprar conserva el marco original de 225 × 50 e integra la moneda y el precio; Continuar reutiliza el mismo sistema de bordes. La descripción larga tiene espacio propio para evitar recortes. El fondo se atenúa al abrir la tienda; la vida, el progreso, el reloj y la barra de comodines del combate permanecen ocultos mientras se compra. El saldo sigue visible. Al continuar, el HUD del combate se restaura y muestra solo los comodines adquiridos.

Cada previsualización usa los marcos reales de preguntas y respuestas. La vida aparece solo en Recuperar corazón y Escudo; el reloj aparece en Congelar tiempo, Cambiar pregunta y Tutor. Recuperar corazón centra la demostración en el cambio de vida. Se corrigió el formato del reloj, que mostraba 01:76 en vez de 01:16. Las demostraciones no consultan la API, compran ni modifican la partida real.

Validación final: 64 comprobaciones de rediseño, 42 de tienda y 77 de integración HTTP contra SQLite aislado (183, cero fallos). La integración comprueba que comprar o recuperar un checkpoint mantenga limpio el HUD de la tienda y que, al continuar, vuelva el icono comprado. Se revisó visualmente a 1280 × 720 y a pantalla completa de 1920 × 1080. Compra con ratón de Recuperar corazón en la vista aislada: saldo 51 → 43, contador 0/1 → 1/1 y botón Agotado. El registro de ejecución gráfica quedó sin errores. La vista usa su propio archivo `user://test_tienda_visual.json`, sin sustituir el checkpoint del jugador.


## Acabado compartido, recuperación animada y ajustes de escala — 14 de diciembre de 2026

Se conservó la textura que el usuario aprobó y se extendió a los marcos de enunciado, respuestas, corazones y controles de menú/tutor. El acabado general agrega un grano estático muy suave, sin recibir input ni modificar el tiempo. Los contornos genéricos mantienen las medidas y los márgenes de sus estilos originales. La caché de trazos tiene un límite de 256 entradas para las geometrías animadas. Los nodos que se destruyen antes del decorado diferido se resuelven por identificador, evitando referencias a objetos liberados.

Comprar conserva los dos rectángulos y la cápsula: la sombra ahora sigue la cara interior del contorno redondeado y los trazos del botón son más finos. El icono de la ficha pasó a 105 × 105. La ficha se organiza como un único bloque de 364 × 311.5 dentro de su panel de 400 × 400: margen superior e inferior de 44.25 y eje horizontal compartido entre icono y compra. Hover y selección conservan el color base y solo aclaran levemente su luminosidad; los bordes no se vuelven verdes ni blancos.

La moneda del saldo, los precios, Comprar y el ejemplo de Doble puntos comparte dibujo nativo, paleta y proporción. El contador del saldo tiene mejor contraste y evita el contorno tipográfico grueso. Doble puntos muestra su moneda y la base duplicada dentro de la demostración, manteniendo la aclaración de que los bonos se suman aparte.

Recuperar vida inicia un fundido y un pequeño rebote en el corazón nuevo; completar un corazón parcial lo hace pulsar sin ocultar lo que ya estaba vivo. La vida lógica y el cobro se confirman de inmediato, independientemente del tiempo visual. La compra confirmada reproduce el ejemplo animado. Reiniciar una demostración o restaurar la vida desde un checkpoint cancela los tweens pendientes.

La primera revisión del enunciado dibujaba los rectángulos por encima de las esquinas. Se sustituyó después de comparar el SVG original: primero se dibujan los rectángulos, después las caras de las esquinas y sus contornos propios. El cambio se comparte con la previsualización. Esta mantiene escala uniforme, recalcula sus trazos al cambiar el tamaño de ventana y conserva un grosor mínimo de 0.9 píxeles para sus líneas finas.

Verificación final: 72 comprobaciones de tienda/rediseño, 163 de combate, 42 de compras, 27 de animaciones de respuesta y 77 de integración HTTP contra SQLite aislado (381, cero fallos). Las comprobaciones incluyen simetría de márgenes, eje común, previsualizaciones completas a 280 × 280, 354 × 350 y 500 × 500; recuperación animada sin duplicar vida y cancelación de animaciones antiguas. Se corrigió la espera de la prueba de checkpoint para esperar el cierre de la transición de nivel en lugar de asumir 0.8 s.

Revisión gráfica del enunciado y de la tienda en ventana de 1280 × 720 y ampliadas a pantalla completa. Se observaron las líneas dentro de los triángulos y el tablero de Doble puntos completo. Los registros gráficos de ambas vistas quedaron sin errores. Se cerró la comparación adicional del combate y se dejó abierta únicamente la tienda de prueba, que utiliza un archivo de guardado propio.

### Esquinas aprobadas y sombra interior del enunciado

Se descargó el frame Enunciado original desde Figma, conservado exclusivamente como referencia en `docs/referencias/enunciado-figma.svg`. El panel original mide 1445 × 235: rectángulo exterior de 5 px e interior a 11 px, triángulos de 44 px con borde exterior de 5 px. Se reconstruyeron los ingletes y el borde interior triangular con geometría nativa y reflexión simétrica; las líneas rectangulares quedan ocultas por las caras de las esquinas. El usuario aprobó este contorno antes de añadir la sombra.

La sombra se dibuja dentro del panel (banda de 10 px al tamaño principal) y recortada a los triángulos (desplazamiento interior de 9 px, reflejado en cada esquina), con negro al 10 % según la referencia. La previsualización usa el mismo dibujo y adapta el ancho de la sombra a su marco. No se añadió sombra exterior ni se modificó la geometría aprobada.

Se repitieron las 72 comprobaciones de tienda/rediseño después de añadir la sombra, sin fallos. Se revisó visualmente el combate en ventana y maximizado, y el ejemplo de tienda en ventana. Los dos registros gráficos quedaron sin errores. Las vistas utilizan fixtures SQLite y guardados de prueba propios, sin sustituir el checkpoint del jugador.

## Fase 3 · HU-09 a HU-12 · Valentina · 21/12/2026

**PostgreSQL 16, puerto 5433.** Desde `backend`, `python -m migraciones.fase3 --contenedor quiz-adventure-db-db-1 --dry-run` terminó en `ROLLBACK` y ambas tablas siguieron ausentes. Sin `--dry-run`, el script hizo `pg_dump -Fc` fuera del repositorio y validó el índice con `pg_restore -l` antes del `COMMIT`. Respaldo previo en la carpeta del usuario: `quiz-pre-fase3-20261221T163301556504Z.dump` (38 529 bytes). La segunda aplicación generó otro respaldo y omitió las dos tablas y cuatro índices existentes. Se comprobaron siete restricciones y el rechazo de referencias inválidas con reversión. Conteos finales: 2 cuentas originales, 0 grupos, 0 miembros, 40 preguntas, 14 versiones, 5 competencias, 9 temas, 3 criterios, 0 entregas y 10 Master pendientes. Sin cuentas de prueba en PostgreSQL. No se ensayó restauración completa.

**Backend.** `backend/tests/fixture_server.py` monta los mismos routers en Uvicorn con SQLite temporal y caché habitual. Pruebas acumuladas por historia: 3/3 (`test_docencia.py`), 5/5 (`test_reportes.py`), 9/9 (`test_estadistica.py`), 12/12 (`test_seguimiento.py`). Regresión en el entorno virtual: 68/68, incluidas las 56 anteriores. Se ejecutó el módulo `unittest` con la carga automática de dotenv anulada únicamente en el proceso de prueba. Para repetir desde `backend`:

```powershell
.\venv\Scripts\python.exe -c "import dotenv,runpy;dotenv.load_dotenv=lambda:False;runpy.run_module('unittest',run_name='__main__',alter_sys=True)" discover -s tests -v
```

- HU-09: sesiones, perfiles propios, lectura limitada a grupos propios, revocación con el mismo token, cuentas, grupos, matrículas y duplicados. Solicitudes directas con 401, 403, 404, 409 y 422 en el conjunto docente.
- HU-10: cruce entre dos docentes, filtro combinado y límites de mes, búsqueda sin tildes, paginación, membresía compartida, valores cero, ausencia de datos, parciales y entregas pendientes o revisadas sin efecto en cifras.
- HU-11: `[10, 20, 20, 30]`, media, mediana y moda 20, desviación raíz de 50, z con umbrales 4 y 5; conjuntos vacíos, únicos, constantes y multimodales. Tres variables contrastadas por HTTP, con filtros y exclusión de parciales del puntaje.
- HU-12: cambio de año, mínimo configurable, 80 puntos porcentuales de aumento entre dos meses con cinco turnos cada uno, acierto aislado sin tendencia, ayudas, clasificación pendiente y exclusión de pistas y resúmenes ajenos o fuera del periodo.

**Godot 4.7.1 estándar, headless, sin cambios en el juego.** Generales 635/635. `tests.probar_acceso_godot` pasó acceso 13/13, perfil 18/18 y checkpoint 39/39 (11 + 28). Integración sobre fixtures aislados en 8001 y 8003: general 76, comodines 26, avanzados 24, tutor 20, umbral 47, ambiente 18 y recuperación de tutor 3 + 9. Total comparable 223/223. Recuperación de ambiente sumó 6/6 adicionales: 229/229. Tutor simulado.

**Edge 159.0.4402.72 con Playwright.** `python -m tests.test_seguimiento` ejecuta la validación opcional de navegador con Node y Playwright disponibles en `NODE_PATH`. Para evitar la carga de dotenv se ejecutó `validar_edge()` con la misma anulación local de las pruebas anteriores. A 1280 × 720 y 375 × 812 se verificaron acceso y cierre, banco, búsqueda y ficha, cambio de variable, seguimiento, orientación y acceso exclusivo de administración a la gestión. El ancho del documento coincidió con el de la ventana, sin errores de consola. Nombre y resumen con etiquetas se mostraron como texto, sin crear imágenes. Hover de navegación: fondo `#247479`, borde `#82c6b3`, sin sombra. La prueba comprueba el color de texto calculado del panel `#ecf6ea`. La revisión visual con Juan Diego queda pendiente.

## HU-13 y título de administración · 21/12/2026

Juan Diego autorizó que Valentina adelantara el bloque asignado a Brian. Sin migraciones. Se anuló la carga de dotenv en los procesos de prueba.

- **Backend:** `backend/app/ranking.py`, `backend/app/main.py` y `backend/tests/test_ranking.py`. El comando de descubrimiento anterior pasó 74/74, incluidas seis pruebas nuevas con casos R-01 a R-15. SQLite temporal y Uvicorn: clasificación inicial, ceros, nombres iguales, empates entre páginas, posición propia, cierre reenviado de 220 puntos, parciales, entregas pendientes y revisadas, cuentas operativas, lista vacía, privacidad y texto HTML. Corrección de R-13: 21 unidades enteras de medio punto equivalen a 10,5 puntos. Verificados 401, 403, 404 y 422, incluidos filtros no permitidos.
- **PostgreSQL 16.16, puerto 5433:** `BEGIN READ ONLY` y `ROLLBACK`. Dos estudiantes, una partida y 20 puntos acumulados. Ejemplo en memoria con `VALUES`: 100, 100 y 90 producen 1, 1 y 3. Índice de estudiante existente; `EXPLAIN` eligió lectura secuencial con el volumen actual. Sin escrituras. Las pruebas HTTP se realizaron sobre SQLite.
- **Godot 4.7.1 estándar:** `game/scenes/main_menu.tscn`, `game/scripts/main_menu.gd`, `game/scripts/ranking.gd`, `game/tests/test_ranking.gd` y `backend/tests/probar_acceso_godot.py`. Los tres scripts GDScript pasaron `--check-only`. Generales 635/635, acceso 13/13, perfil 18/18, checkpoint 39/39 y ranking 18/18. Se verificaron 21 estudiantes, desplazamiento, navegación, fila propia, posición fuera de página, errores HTTP, sesión vencida, respuesta vacía y JSON inválido. Para repetir desde `backend` con `$godot` apuntando al ejecutable de consola:

```powershell
.\venv\Scripts\python.exe -c "import dotenv,runpy;dotenv.load_dotenv=lambda:False;runpy.run_module('tests.probar_acceso_godot',run_name='__main__',alter_sys=True)" $godot --ranking
```

- **Integración:** 229/229 sobre fixtures 8001 y 8003, con tutor simulado: general 76, comodines 26, avanzados 24, tutor 20, umbral 47, ambiente 18 + 6 y recuperación de tutor 3 + 9. En recorridos adicionales con el mismo fixture por recorrido, la preparación del checkpoint mantuvo el ranking en cero. Tras recuperar y cerrar, perfil, clasificación global y por grupo y ficha docente coincidieron en 85 puntos. Con `variable=puntaje`, media y mediana 85, una observación, sin z.
- **Edge 159.0.4402.72 y Playwright:** `backend/app/static/admin.html` en fixture, 1280 × 720 y 375 × 812. Título y encabezado antes y después del acceso y al salir, sección activa, pestaña Banco de preguntas, Ranking con dos páginas y filtro de grupo, etiqueta HTML literal sin crear imágenes, sin errores de consola ni desbordamiento del documento. Hover `#247479`, borde `#82c6b3`, sin sombra. La familia CSS conserva Crimson Pro con alternativas locales. Falta revisión estética de Juan Diego; las pruebas Godot fueron headless.
