# Plan de desarrollo de Quiz Adventure

El desarrollo continuará mediante historias de usuario, divididas en tres fases. Cada historia tendrá criterios de aceptación y pruebas verificables. Una fase se considerará terminada cuando sus historias cumplan los criterios y las pruebas confirmen que las funciones anteriores siguen funcionando.

La **fase 0 se considera completada**: frontend, estética, mecánicas, economía de partida, checkpoints, tienda, comodines y tutor de IA constituyen la base que se conservará.

## Metodología de colaboración y responsables

Juan Diego coordina el proyecto. Brian y Valentina —también llamada Vale— desarrollarán sus bloques con el asistente, siguiendo este orden:

| Orden | Bloque | Historias | Responsable | Transición al terminar |
| --- | --- | --- | --- | --- |
| 1 | Fase 1: usuarios, acceso y progreso persistente | HU-01 a HU-04 | Brian | Detenerse y anunciar que sigue Valentina con la fase 2. |
| 2 | Fase 2: CRUD y clasificación de preguntas | HU-05 a HU-08 | Valentina | Anunciar que sigue Valentina con el acceso y el bloque de profesores de la fase 3. |
| 3 | Fase 3: acceso de profesores, panel, estadísticas y seguimiento | HU-09 a HU-12 | Valentina | Detenerse y anunciar que sigue Brian con el ranking. |
| 4 | Fase 3: tabla de ranking | HU-13 | Brian | Cerrar el plan y dejar el resultado preparado para revisión con Juan Diego. |

### Reglas de trabajo entre participantes

- Cuando un participante se identifique, retomar su bloque correspondiente y el avance registrado; no pedir que vuelva a explicar el plan.
- Mantener el orden indicado. Que Brian tenga asignado el ranking no permite adelantarlo antes del bloque docente de Valentina.
- Trabajar por historias de usuario, comprobar sus criterios de aceptación y realizar las pruebas correspondientes antes de declararlas terminadas.
- Al cambiar de responsable, dejar un cierre con historias completadas, pruebas ejecutadas y resultados, pendientes, archivos relevantes y siguiente persona. Después detener la implementación hasta que intervenga quien corresponde.
- Entre la fase 2 y el bloque docente de la fase 3, la responsable sigue siendo Valentina. Anunciar esa continuidad; no transferir todavía el trabajo a Brian.
- Una petición genérica de continuar no cambia el reparto, el orden ni la responsabilidad del bloque.
- Juan Diego puede indicar expresamente cambios en el reparto o en el alcance; registrarlos antes de continuar.
- Conservar en todos los bloques la paleta, fuente, diseños, texturas, detalles y cohesión visual aprobados. Los ajustes posteriores se revisarán con Juan Diego.

### Preparación individual antes de implementar

La primera vez que Brian o Valentina interactúen con el proyecto, el asistente debe enseñarles a ejecutarlo paso a paso mediante [GUIA_INICIO_EQUIPO.md](GUIA_INICIO_EQUIPO.md). Antes de comenzar sus historias, deben tener PostgreSQL, backend y juego funcionando en su propio PC. Resolver los errores de instalación antes de avanzar y respetar después el orden de responsables.

| Persona | Preparación de su PC | Evidencia pendiente |
| --- | --- | --- |
| Brian | Pendiente de acompañamiento y verificación individual. | Herramientas, API, cuatro niveles con preguntas y partida local con respuesta. |
| Valentina | Pendiente de acompañamiento y verificación individual. | Herramientas, API, cuatro niveles con preguntas y partida local con respuesta. |

Actualizar este registro con sistema operativo, versiones, resultados y pendientes. Verificar Gemini por separado y señalar si falta la clave o si el proveedor no responde. No registrar secretos. Las pruebas en el equipo de Juan Diego no completan esta preparación individual.

### Estado inicial de esta organización

| Bloque | Estado registrado |
| --- | --- |
| Fase 0 | Completada según lo indicado por Juan Diego. |
| Fase 1 — Brian | Pendiente. Es el siguiente bloque previsto. |
| Fase 2 — Valentina | Pendiente; depende del cierre de la fase 1. |
| Fase 3, profesores — Valentina | Pendiente; depende del cierre de la fase 2. |
| Fase 3, ranking — Brian | Pendiente; depende del cierre del bloque docente. |

Actualizar este estado y registrar el avance por historia al trabajar. Antes de implementar, contrastar el registro con el código y las pruebas existentes para no repetir ni atribuir trabajo que todavía no se haya verificado.

## Condiciones comunes del plan

- Mantener la estética, la tipografía y los componentes visuales aprobados.
- Conservar las reglas del juego, incluidos los 75 segundos exactos, Master, los checkpoints y el consumo de comodines.
- Separar los puntos acumulados del perfil, el puntaje de cada partida y las monedas disponibles durante esa partida.
- Validar en el servidor las operaciones que modifican puntos, resultados, permisos y clasificaciones.
- Registrar el desempeño observado sin presentar los puntos del juego como un puntaje oficial de Saber Pro.
- Probar cada historia y ejecutar una revisión de integración al finalizar cada fase.

## Fase 1. Usuarios, acceso y progreso persistente

**Responsable: Brian.**

**Objetivo:** permitir que cada estudiante tenga una cuenta y conserve sus puntos, partidas y datos de desempeño.

### HU-01. Registro e inicio de sesión

*Como estudiante, quiero registrarme e iniciar sesión para que mi actividad quede asociada a mi cuenta.*

**Criterios de aceptación:**

- El registro solicita nombre visible, correo y contraseña, y evita cuentas duplicadas.
- El usuario puede iniciar y cerrar sesión.
- Los errores de acceso se muestran con mensajes claros.
- Las contraseñas se almacenan protegidas.
- El registro de un estudiante no permite obtener permisos de profesor o administrador.

**Pruebas:** registro válido; correo duplicado; campos incompletos; contraseña incorrecta; cierre de sesión; intento de acceder a funciones protegidas sin autenticación.

### HU-02. Perfil e historial de partidas

*Como estudiante, quiero consultar mis puntos y mis partidas anteriores para conocer mi progreso.*

**Criterios de aceptación:**

- El perfil muestra puntos acumulados, partidas finalizadas y resultados individuales.
- Cada partida conserva su fecha, desenlace, puntaje y dificultades recorridas.
- Una partida finalizada acredita su puntaje una sola vez.
- Comprar comodines modifica las monedas de la partida según las reglas existentes.
- Una partida en curso no se contabiliza como una nueva partida finalizada.

**Pruebas:** finalizar una partida; iniciar otra; cerrar y volver a entrar; consultar resultados anteriores; repetir el envío de un resultado y comprobar que no duplica los puntos.

### HU-03. Checkpoints asociados al usuario

*Como estudiante, quiero recuperar mi partida guardada para continuar desde el último checkpoint válido.*

**Criterios de aceptación:**

- El checkpoint pertenece a la cuenta que lo generó.
- Conserva vida, monedas, dificultad, compras, usos de comodines e historial disponible para el tutor.
- Recuperarlo no vuelve a conceder puntos ni bonos ya registrados.
- La derrota cierra la partida e impide recuperarla como una partida activa.
- Cambiar de cuenta no permite cargar el checkpoint de otro usuario.

**Pruebas:** cerrar y recuperar una partida; repetir la recuperación; cambiar de cuenta; recuperar después de comprar una pista; perder toda la vida; simular una interrupción durante el guardado.

### HU-04. Registro del desempeño

*Como estudiante, quiero que se conserve mi desempeño por competencia para identificar cómo avanzo.*

**Criterios de aceptación:**

- Cada respuesta registra pregunta y versión, competencia, dificultad, resultado, tiempo y comodines utilizados.
- Se distinguen acierto, respuesta incorrecta y tiempo agotado.
- Una pregunta descartada mediante un comodín no se registra como fallo.
- Los historiales incompletos se identifican como parciales.
- Los registros anteriores a la clasificación de la fase 2 se conservan pendientes de clasificación, sin inventarles una competencia.

**Pruebas:** responder bien y mal; agotar el tiempo; cambiar una pregunta; utilizar el tutor; recuperar un historial parcial y comprobar que no aparecen respuestas inexistentes.

**Cierre de fase:** completar el recorrido registro → partida → checkpoint → recuperación → resultado → cierre de sesión, comprobando la separación de datos entre dos cuentas.

**Entrega:** informar a Brian que la fase 1 terminó, documentar las pruebas y detenerse porque sigue Valentina con el CRUD de la fase 2.

## Fase 2. CRUD y clasificación de preguntas

**Responsable: Valentina (Vale).**

**Objetivo:** sustituir la clasificación abierta por un catálogo controlado y mejorar la calidad del banco de preguntas.

Las cinco competencias genéricas de Saber Pro son **Lectura Crítica, Razonamiento Cuantitativo, Competencias Ciudadanas, Comunicación Escrita e Inglés**. [Fuente: ICFES](https://www.icfes.gov.co/evaluaciones-icfes/acerca-del-examen-saber-pro/).

### HU-05. Catálogo de competencias

*Como responsable del contenido, quiero seleccionar una competencia válida para mantener organizado el banco de preguntas.*

**Criterios de aceptación:**

- El CRUD presenta las cinco competencias mediante un selector.
- No permite crear variantes por errores de escritura, mayúsculas o tildes.
- Los temas o subcategorías pertenecen a una competencia.
- El servidor rechaza clasificaciones inexistentes aunque se envíen fuera del formulario.

**Pruebas:** guardar preguntas en cada competencia; intentar enviar una categoría inventada; comprobar que las variantes de escritura no generan categorías duplicadas.

### HU-06. Creación, edición y publicación de preguntas

*Como profesor autorizado, quiero administrar preguntas con campos y validaciones claras para publicar contenido utilizable en el juego.*

**Criterios de aceptación:**

- El formulario organiza competencia, tema, dificultad, enunciado, opciones, respuesta correcta y explicación.
- Las preguntas de selección múltiple requieren cuatro opciones y una respuesta correcta.
- Una pregunta incompleta puede mantenerse como borrador, pero no publicarse.
- Solo los roles autorizados pueden crear, editar, publicar o desactivar contenido.
- Desactivar una pregunta impide usarla en partidas nuevas sin borrar resultados anteriores.

**Pruebas:** crear y editar una pregunta válida; omitir campos; publicar sin respuesta correcta; intentar modificar contenido con una cuenta de estudiante; desactivar una pregunta ya utilizada.

### HU-07. Migración y conservación de versiones

*Como responsable del banco, quiero organizar las preguntas existentes sin alterar las partidas que ya las utilizaron.*

**Criterios de aceptación:**

- Se identifican las categorías actuales y se revisa su correspondencia con el catálogo.
- Las preguntas ambiguas quedan pendientes de revisión.
- Una edición conserva la versión utilizada en partidas anteriores.
- Los resultados y el tutor consultan el contenido que el estudiante respondió.
- Las preguntas pendientes o inválidas no entran en partidas nuevas.

**Pruebas:** migrar categorías equivalentes; revisar una clasificación ambigua; editar una pregunta después de responderla y comprobar que su historial y devolución mantienen la versión original.

### HU-08. Actividades adecuadas a cada competencia

*Como profesor, quiero que el tipo de actividad corresponda a la competencia para interpretar correctamente sus resultados.*

**Criterios de aceptación:**

- Se identifica qué capacidad practica cada actividad.
- Se diferencia la práctica conceptual de la evaluación de una producción escrita.
- Para evaluar textos se define previamente un formato, una rúbrica y un procedimiento de revisión.
- Una actividad pendiente de evaluación no recibe automáticamente un acierto o un fallo ni se mezcla con resultados ya calificados.

Comunicación Escrita requiere esta distinción porque el módulo oficial utiliza una respuesta abierta mediante un texto argumentativo. [Fuente: ICFES](https://www.icfes.gov.co/evaluaciones-icfes/acerca-del-examen-saber-pro/guias-de-orientacion-examen-saber-pro/).

**Pruebas:** comprobar la clasificación de las actividades; verificar la rúbrica cuando corresponda; confirmar que una respuesta escrita pendiente no altera porcentajes, puntos ni estadísticas de actividades calificadas.

**Cierre de fase:** revisar el banco migrado, completar operaciones del CRUD y jugar con preguntas clasificadas, comprobando su aparición correcta en el perfil y en el tutor.

**Continuidad:** informar que sigue Valentina con el acceso de profesores y las historias HU-09 a HU-12 de la fase 3. El ranking de Brian se desarrolla después.

## Fase 3. Profesores, estadísticas y ranking

**Responsabilidad mixta:** Valentina desarrolla HU-09 a HU-12; Brian desarrolla HU-13 después del cierre del bloque docente.

**Objetivo:** ofrecer una sesión de profesores para consultar estudiantes, analizar su desempeño y revisar la clasificación.

### HU-09. Acceso de profesores

*Como profesor, quiero acceder a un espacio de consulta para revisar la información académica de los estudiantes.*

**Criterios de aceptación:**

- El rol de profesor se asigna mediante una cuenta autorizada.
- El profesor puede consultar los estudiantes del ámbito habilitado para su cuenta.
- Los permisos se verifican también en el servidor.
- El estudiante conserva acceso a su propia información y al ranking habilitado.

**Pruebas:** acceso con cada rol; modificación manual de identificadores; intento de consultar estudiantes fuera del ámbito autorizado; revocación del rol de profesor.

### HU-10. Panel de estudiantes

*Como profesor, quiero buscar estudiantes y abrir sus perfiles para revisar sus resultados generales y por competencia.*

**Criterios de aceptación:**

- El listado muestra nombre visible, puntos acumulados, partidas finalizadas y actividad reciente.
- Permite buscar y filtrar por estudiante, competencia y periodo.
- El perfil presenta historial, aciertos, errores, tiempos agotados, tiempos de respuesta y ayudas utilizadas.
- Se distinguen los valores cero de la ausencia de datos.
- Los filtros afectan de forma consistente todas las cifras mostradas.

**Pruebas:** buscar usuarios; combinar filtros; abrir perfiles sin actividad; revisar historiales parciales; contrastar las cifras con las partidas registradas.

### HU-11. Estadísticas y puntuación estandarizada interna

*Como profesor, quiero consultar estadísticas calculadas con reglas explícitas para comparar resultados de forma consistente.*

**Criterios de aceptación:**

- Se muestran media, mediana, moda, mínimo, máximo, desviación estándar y cantidad de observaciones.
- Se indica qué variable se analiza: puntaje de partida, porcentaje de aciertos o tiempo de respuesta.
- Las comparaciones utilizan el mismo periodo, competencia y grupo de referencia.
- La puntuación estandarizada interna utiliza una fórmula documentada: **z = (valor del estudiante − media del grupo) / desviación estándar del grupo**.
- Si no hay suficientes observaciones o la desviación es cero, se informa sin realizar una división inválida.
- No se presenta esa puntuación como una conversión al resultado oficial del ICFES.

**Pruebas:** utilizar datos conocidos —por ejemplo, 10, 20, 20 y 30 tienen media, mediana y moda de 20—; probar conjuntos vacíos, un solo resultado, valores iguales y conjuntos con varias modas.

### HU-12. Seguimiento por competencia

*Como profesor, quiero identificar tendencias del desempeño para orientar las actividades de práctica.*

**Criterios de aceptación:**

- Se muestran resultados por competencia y su evolución entre periodos.
- Cada indicador incluye la cantidad de preguntas o actividades que lo sustenta.
- Se establece un mínimo configurable de observaciones antes de señalar tendencias.
- Se puede distinguir el desempeño con y sin ayudas.
- Las observaciones del tutor se presentan como orientación, junto a los datos observados.

**Pruebas:** comparar periodos; revisar competencias con pocas respuestas; separar actividades con ayudas; comprobar que un acierto aislado no se presenta como dominio demostrado.

**Entrega del bloque docente:** después de validar HU-09 a HU-12, documentar los resultados y detenerse. Informar a Valentina que sigue Brian con la tabla de ranking.

### HU-13. Tabla de ranking

**Responsable: Brian.**

*Como estudiante o profesor, quiero consultar una clasificación para conocer la posición de los usuarios según sus puntos.*

**Criterios de aceptación:**

- El ranking muestra puesto, nombre visible y puntos acumulados.
- Se ordena de mayor a menor puntaje y permite consultar todos los puestos mediante paginación.
- Los empates comparten puesto; por ejemplo, 100, 100 y 90 puntos producen los puestos 1, 1 y 3.
- El orden visual de usuarios empatados es estable.
- Las partidas duplicadas, incompletas y cuentas de prueba no generan puntuaciones indebidas.
- El estudiante puede localizar su posición aunque no aparezca en la primera página.

**Pruebas:** clasificación inicial; usuarios sin puntos; empates; actualización tras una partida; consulta entre páginas; repetición del envío de resultados sin alterar el ranking.

**Cierre de fase:** comprobar el recorrido completo entre estudiante y profesor: jugar, guardar, consultar el resultado, revisar estadísticas y verificar la actualización del ranking.

**Entrega final:** Brian cierra el ranking y deja las pruebas, el estado del plan y los pendientes preparados para revisión con Juan Diego.

## Criterio de finalización del plan

El plan estará cumplido cuando las tres fases superen sus pruebas de aceptación e integración, los datos permanezcan consistentes entre cuenta, partida, tutor, panel docente y ranking, y la revisión visual confirme que los nuevos sistemas conservan la estética aprobada del juego.
