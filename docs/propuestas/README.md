# Propuestas de resultados y tutor

Este directorio conserva las propuestas y su evolución como referencia de diseño. La versión aprobada ya se integró en el juego normal mediante `game/scripts/hud/resultados.gd`, `tutor_panel.gd` y `victoria.gd`. Las vistas de esta carpeta siguen siendo demostraciones aisladas con datos de ejemplo.

14 de diciembre de 2026. Vista de diseño aislada, editable en Godot. No reemplaza los resultados actuales ni el tutor real; no consume monedas, modifica checkpoints, consulta Gemini ni escribe guardados de partida.

## Propuesta 1: resultados de la aventura

Puntaje a la izquierda, personaje y cierre de la aventura. A la derecha, tres cifras principales y tabla por dificultad, seguidas del desglose de puntos. El tutor aparece como continuación del recorrido, con acceso a su devolución. El saldo conserva la moneda nativa. Las estadísticas tienen columnas alineadas y jerarquía propia, tomando de Metal Slug la lectura de un balance final sin adoptar su paleta, píxeles ni tipografía.

`resultados.png` muestra datos de ejemplo coherentes con las reglas actuales: Fácil 5/5, Media 5/5, Difícil 4/5; 14 aciertos rápidos y un fallo en Difícil. Base 72 + rapidez 14 + dos bloques perfectos 10 − fallo 3 = 93 puntos. El saldo de 78 ejemplifica 15 monedas gastadas. No representa una partida real del usuario. La integración definitiva debe leer la economía y el historial existentes, contemplar Master, derrota y abandono y distinguir tiempos agotados de errores.

## Propuesta 2: el tutor como personaje

`devolucion.png`: retrato a la izquierda, observación sobre una pregunta a la derecha. Se separan enunciado, respuesta observada, explicación y siguiente práctica. El ejemplo permite alternar una observación de fallo y otra de acierto. En la integración definitiva se mostrarían todos los turnos registrados y se señalaría cualquier historial parcial. No se atribuye al jugador un razonamiento que no se haya registrado.

`pista.png`: el tutor entra en primer plano desde el borde inferior, con la base del retrato fuera de pantalla y la mano delante de la viñeta. La caja tiene cola angular hacia el personaje y una placa con su nombre. La partida permanece detrás, congelada y desenfocada mediante un shader gaussiano, conservando su luminosidad. La pista orienta sin revelar la respuesta. El texto aparece progresivamente y el cierre restaura el enfoque con un fundido. El borde claro cálido es parte del recorte del personaje, inspirado en la presencia escénica de la referencia de Persona; los botones conservan el hover azul grisáceo de la tienda. No se añaden contornos blancos a los controles.

El retrato es una propuesta conceptual original, no un personaje definitivo. La voz escrita del tutor, la imagen y el resto de la interfaz pueden seguir ajustándose de manera independiente.

## Implementación y revisión

Fuente: `game/tests/propuestas/resultados_tutor.gd`. Todos los textos, botones, tablas, marcos, sombras y líneas son controles y geometría nativa. Se reutilizan los scripts existentes de panel, moneda, respuesta y enunciado, la fuente Crimson Pro y los fondos/personajes del proyecto. El único bitmap nuevo es el retrato en `game/tests/propuestas/assets/tutor-concepto.png`.

Abrir desde la raíz del proyecto, con Godot disponible en PATH:

```powershell
godot --path game --script res://tests/propuestas/resultados_tutor.gd
```

El argumento de usuario `--exportar`, después de `--`, guarda las tres vistas en esta carpeta mediante el render de Godot y después deja abierta la propuesta de resultados. Los controles superiores sirven solo para comparar las tres vistas de la propuesta. Los botones de menú/nueva aventura son accesos de demostración, sin navegación al juego real.

Validación: análisis de sintaxis de Godot sin errores; exportación de las tres vistas a 1920 × 1080; revisión interactiva a 1280 × 720. Se comprobó abrir la devolución desde resultados, cambiar la observación, abrir la pista, avanzar el texto y cerrar el diálogo dejando visible la pregunta. Los registros gráficos terminaron sin errores. Se revisó el ajuste de las cajas de texto tras heredar la fuente para evitar alturas mínimas iniciales incorrectas.

### Ajustes tras la revisión del usuario

Los títulos pasan a «Resultados» y «El tutor dice». Se eliminan «Después de la aventura» y «Una explicación, paso a paso». El acceso al tutor en resultados usa el icono del comodín en lugar del retrato en miniatura; se mantiene su tratamiento de tinta azul grisácea de la tienda.

Para la pista se instancia directamente `combate.tscn` en un SubViewport de 1920 × 1080. Antes de entrar al árbol se retira su controlador de partida y se eliminan HTTPRequest, recuperación, tienda y paneles finales; se conservan los controles gráficos, el ambiente y sus posiciones originales. El procesamiento y la entrada de esa escena están desactivados: no inicia una partida ni consulta servicios. Se aplican únicamente contenidos de muestra. No se reconstruyen ni se desplazan a mano el enunciado, las respuestas o los personajes.

`game/tests/propuestas/desenfoque_partida.gdshader` filtra la textura de esa escena, sin velo oscuro. El diálogo y el tutor se dibujan después, sin ese material. Al cerrar, el parámetro de desenfoque vuelve a cero sin cambiar las posiciones. La mano se dibuja sobre el marco, dejando libre el comienzo del texto; la parte inferior del retrato queda recortada por la ventana.

Se actualizaron las tres exportaciones y se repitió la revisión interactiva: abrir pista, cerrar y comprobar el mismo encuadre nítido; abrir devolución y volver a pista. El registro `propuestas_final_error.log` quedó vacío. La propuesta sigue aislada y pendiente de conectarse al tutor y a los resultados reales.

### Viñeta regular, controles mínimos y centrado

La viñeta pasa a un cuerpo rectangular con bordes paralelos y chaflanes de 14 px iguales. Solo sobresale una cola lateral pequeña hacia el tutor. El contorno interior se calcula con un desplazamiento geométrico de 8 px del exterior, evitando dibujar a mano otro polígono con ángulos distintos. Se conserva el acabado texturizado y el retrato queda delante.

Se retiran los botones con texto «Seguir leyendo» y «Volver a la pregunta». Un triángulo inferior avanza la conversación; si se pulsa mientras aparece el texto, lo completa primero. Al terminar las dos páginas de ejemplo, otro avance cierra el diálogo. Una X en la esquina superior derecha permite cerrarlo en cualquier momento. Ambos son botones nativos con un área de 52 × 52, tooltip, foco y activación de teclado; el dibujo usa la paleta azul grisácea. El triángulo tiene un movimiento vertical sutil. El cierre mantiene el fundido y restaura el enfoque de la partida.

Todo el lienzo de 1920 × 1080 se ajusta con escala uniforme y se centra según el tamaño real del viewport; el espacio sobrante se reparte de forma simétrica. La composición de resultados se elevó 34.5 px para equilibrar los márgenes visibles superior e inferior; su saldo ahora es un grupo HBox centrado. En la devolución se equilibraron esos márgenes, se aumentó la distancia entre el título y el cuerpo y se reservó un espacio propio bajo el retrato para «EL TUTOR». El retrato termina 28 px antes del comienzo de esa etiqueta y queda separado del panel de explicación.

Se reexportaron las tres propuestas a 1920 × 1080. Revisión interactiva adicional a 1280 × 800: composición centrada, triángulo que muestra la segunda página, X que cierra la viñeta y devuelve la nitidez sin mover el combate, nombre del tutor separado de su dibujo. El análisis de sintaxis de Godot no mostró errores y `propuestas_controles_error.log` quedó vacío. Se dejó abierta la pista revisada.

## Retrato: generación y prompt

Creado con la herramienta integrada de generación de imágenes, con fondo transparente. No se utilizó CLI ni una clave de API del proyecto.

Prompt utilizado:

> Use case: illustration-story. Create ONE original character portrait asset for a medieval educational fantasy game called Quiz Adventure: a friendly wise wandering tutor mage, chest/waist up, three-quarter view looking toward the RIGHT, expressive kindly confident face, slightly open mouth as if giving advice, one hand raised in an explanatory gesture. Original design, not an existing anime character. Angular hand-inked cartoon/cel illustration with crisp dark charcoal outlines and flat two-tone shadows, matching an indie 2D medieval knight game. Large asymmetrical pointed hat, layered cloth robes, simple small book held against body. Restrained desaturated palette: slate teal #4B6D79, deep blue-green #17343C, muted sage #A8C0B5, charcoal #313C3D, pale warm bone #E1E5D5 only for beard/hair and narrow edge accents. Warm subdued skin. No bright blue, purple, golden metal, neon, realistic rendering, no UI, no lettering, no border rectangle, no scenery, no ground, no particles. Entire silhouette including hat and explanatory hand inside canvas, small margin, composition vertical 3:4. Transparent background, actual alpha. A thin irregular bone-colored cutout edge around the silhouette can suggest a dialogue character sticker, but not a glowing halo. Image is a character asset only; all interface will be implemented as native Godot controls.
