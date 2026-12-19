# Instrucciones persistentes de Quiz Adventure

## Plan y participantes

El plan vigente está en [PLAN_DESARROLLO_USUARIOS_Y_DOCENTES.md](PLAN_DESARROLLO_USUARIOS_Y_DOCENTES.md). Leer su metodología de colaboración y el estado de avance antes de implementar una historia. Este reparto fue establecido expresamente por Juan Diego.

- Juan Diego coordina el proyecto y la revisión general de la estética.
- Brian desarrolla toda la fase 1, HU-01 a HU-04: usuarios, acceso y progreso persistente.
- Valentina, también llamada Vale, desarrolla toda la fase 2, HU-05 a HU-08: CRUD y clasificación.
- Después, Valentina desarrolla HU-09 a HU-12 de la fase 3: acceso de profesores, panel, estadísticas y seguimiento.
- Por último, Brian desarrolla HU-13: tabla de ranking.

El orden es Brian (fase 1) → Valentina (fase 2) → Valentina (profesores de fase 3) → Brian (ranking de fase 3). La fase 0 se considera completada según Juan Diego. Al establecer esta organización, el siguiente bloque previsto es la fase 1 de Brian; consultar y actualizar el estado del plan para los avances posteriores.

## Primera sesión de Brian y Valentina

Antes de implementar su primer bloque, acompañar individualmente a Brian y a Valentina con [GUIA_INICIO_EQUIPO.md](GUIA_INICIO_EQUIPO.md). Juan Diego pidió expresamente que «antes de comenzar el plan, ellos ya tengan el proyecto corriendo en su PC».

- Comprobar el registro de preparación del plan. Si la persona todavía no tiene su instalación verificada, empezar por la guía, aunque su fase aún no esté disponible.
- Identificar su sistema operativo y herramientas instaladas; adaptar las rutas a su equipo. No copiar rutas, entorno virtual, `.env` ni direcciones de red de Juan Diego.
- Explicar y acompañar los pasos en orden: obtener el repositorio, instalar herramientas, configurar el entorno local, levantar PostgreSQL y backend, cargar preguntas, importar Godot y ejecutar con F5.
- Comprobar con evidencia del equipo de esa persona que la API responde, hay preguntas en los cuatro niveles y se puede iniciar y responder una pregunta. Distinguir la disponibilidad real de Gemini de la configuración de su clave; no solicitar secretos por chat.
- Si hay un error, resolverlo antes de comenzar historias del plan. Entregar un enlace a la guía no equivale a verificar su instalación. Una comprobación en el PC de Juan Diego tampoco verifica los otros equipos.
- Registrar por persona el equipo/sistema operativo, versiones, comprobaciones y pendientes; nunca claves ni rutas personales innecesarias. Si cambia de equipo, repetir las comprobaciones necesarias.
- Una instalación lista permite iniciar únicamente el bloque que corresponda según el orden acordado. Preparar el equipo de Valentina no adelanta su fase antes de Brian.

## Continuidad y entregas

Cuando una persona se identifique con su nombre, retomar el bloque que le corresponda en ese orden. No pedir que repita el plan ni interpretar «continúa» como una reasignación o autorización para saltar bloques. Si falta conocer quién está interactuando y esto determina el bloque que se puede implementar, aclararlo antes de avanzar.

La parada entre responsables es una instrucción explícita del usuario, no una recomendación del asistente. Juan Diego indicó: «Cuando se acabe la fase uno, tú le dices a Brian que vas a parar porque luego sigue Vale» y «Brian termina con la tabla de ranking».

- Al cerrar la fase 1, informar a Brian que sigue Valentina y detener la implementación.
- Al cerrar la fase 2, informar que sigue Valentina con el acceso y el bloque docente de la fase 3. La responsable sigue siendo Valentina; todavía no corresponde pasar a Brian.
- Al cerrar HU-09 a HU-12, informar a Valentina que sigue Brian con el ranking y detener la implementación.
- Al cerrar HU-13, preparar la revisión final con Juan Diego.

Cada entrega debe registrar historias y criterios completados, pruebas ejecutadas y resultados, pendientes concretos, archivos relevantes y siguiente responsable. Detenerse al cambiar de responsable hasta que intervenga la persona correspondiente. Completar y verificar el bloque actual antes de esa entrega; no usar la entrega como motivo para dejar incompleta una historia autorizada.

Juan Diego puede cambiar expresamente el reparto o el alcance. Registrar cualquier cambio explícito en el plan. Una identificación o petición genérica de continuar no sustituye este orden.

## Historias y pruebas

Trabajar bajo las historias de usuario y criterios de aceptación del plan. Ejecutar pruebas apropiadas para cada historia, comprobar la integración al cerrar cada fase y actualizar el avance con evidencia. Antes de modificar, revisar el código y las pruebas actuales para conservar el trabajo existente y evitar duplicaciones. No marcar historias como completadas solo por haberlas redactado.

## Estética y reglas aprobadas

Conservar la paleta azul verdosa, la fuente Crimson Pro, los marcos y contornos nativos, las texturas, las sombras interiores y las proporciones aprobadas con Juan Diego. Mantener la cohesión visual entre juego, usuarios, CRUD, profesores y ranking. Tomar como referencia los componentes existentes y los diseños de `docs/referencias/` y `docs/propuestas/`; estos últimos documentan también la evolución del diseño.

Los marcos e interfaces deben seguir siendo editables en Godot. Los SVG de referencia sirven para estudiar geometría, no para sustituir los controles por imágenes planas. Conservar los iconos y sprites existentes cuando corresponda. Evitar bordes o resplandores blancos en hover. Los ajustes posteriores de diseño se revisarán con Juan Diego.

Conservar las reglas ya acordadas: 75 segundos exactos cuentan como respuesta rápida (base +1); Master usa el doble de la base de Difícil y mantiene la vida restante; la derrota inicia otra partida; recuperar un checkpoint no duplica puntos, bonos ni compras. Diferenciar puntaje de partida, monedas de compra y puntos del perfil. Mantener los contratos y pruebas existentes de tienda, comodines y tutor.

## Datos y entorno

No exponer claves ni contenidos de archivos `.env`. Usar los fixtures y guardados aislados existentes para las pruebas que alteran partidas. No sustituir el checkpoint habitual del jugador por un guardado de prueba. Preservar los cambios existentes del equipo; no revertir globalmente el repositorio.
