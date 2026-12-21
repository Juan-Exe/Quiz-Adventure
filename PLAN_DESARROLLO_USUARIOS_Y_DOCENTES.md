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
| Brian (Brayan) | Verificada el 20/12/2026 en Windows 11 Pro x64, revisión de97bbc. Git 2.51.0, Python 3.10.11, entorno nuevo, Docker Desktop 4.103.0, Compose 5.8.1 y Godot 4.7.1 Compatibility. | Gemini pendiente por falta de clave local. No se consultó al proveedor. |
| Valentina | **Etapa 0 verificada.** Windows 11 26300; base inicial limpia en `main` (`3b5dc84`). Docker Desktop (Engine 29.10.1, Compose 5.8.1), PostgreSQL 16.16 en 127.0.0.1:5433; PostgreSQL 18 nativo intacto en 5432. Contenedores ajenos de 8000 y 5433 detenidos con `restart=no`. Python 3.12.10 en `backend\venv`, seleccionado en PyCharm. Godot 4.7.1 estándar (GL Compatibility). API, documentación y administrador HTTP 200; 40 preguntas, 10 por dificultad. Gemini sin configurar; `GEMINI_MODEL` intacto.<br>**Pruebas:** unittest 44/44 (39 y 43 documentadas); Godot generales 635/635 y acceso 13/13. El conjunto de perfil (18/18), checkpoint (39/39) e integración (223/223) pasó completo solo al desactivar temporalmente la caché de sentencias SQLite.<br>**Validación manual de Valentina (▶ / Fn+F5):** bloqueo sin sesión, registro, acceso y avance en Fácil correctos. PostgreSQL conservó 5/5 respuestas en el checkpoint. Compra de 50/50: de 25 a 21 monedas y de 0/2 a 1/2. Cierre de sesión, reingreso, Continuar y aislamiento entre dos cuentas verificados. Recorrido Fácil > Media > Difícil, con derrota en el turno 11.<br>**Historial y Mi desempeño:** 1 partida finalizada, 20 puntos acumulados, 21/12/2026 00:55 UTC. 6 aciertos, 5 incorrectas, 0 por tiempo agotado. Los tiempos cotejados coinciden con el checkpoint (1.294 s, 4.450 s, 11.433 s y 14.591 s). Página 1/3 y «Competencia pendiente de clasificación». **Tutor sin clave:** resumen alternativo válido con 6 aciertos y 5 intentos perdidos, detalle de 11/11 turnos, botón Reintentar y página 1/2, sin bloqueo del juego. | Estabilizar el comando estándar de checkpoint. Confirmar si el botón Comprar de 50/50, atenuado tras reingresar con 1/2 y 21 monedas, impide la segunda compra. En «El tutor dice» (1/2) no se aprecia una explicación del fallo o de la falta de configuración. La guía omite que Jugar exige sesión. Hay enunciados sin tildes y con «cm2». Fase 2 en espera. |

**Evidencia de Brayan (20/12/2026).** PostgreSQL 16 aceptó conexiones. Los scripts cargaron 30 preguntas iniciales y 10 Master. La API respondió OK, /docs devolvió HTTP 200 y el administrador mostró las 40 preguntas, diez por nivel. Con guardados aislados, F5 abrió el menú. Al pulsar Jugar y responder 7 a la pregunta sobre la moda, se conservaron tres vidas, se acreditaron cuatro monedas y apareció la pregunta del perímetro. Sin errores observados en el recorrido. Pasaron las 25 pruebas del backend en SQLite y las 163 comprobaciones de combate. El estado del tutor indicó que no está configurado.

Actualizar este registro con sistema operativo, versiones, resultados y pendientes. Verificar Gemini por separado y señalar si falta la clave o si el proveedor no responde. No registrar secretos. Las pruebas en el equipo de Juan Diego no completan esta preparación individual.

### Estado inicial de esta organización

| Bloque | Estado registrado |
| --- | --- |
| Fase 0 | Completada según lo indicado por Juan Diego. |
| Fase 1 — Brian | Completada. HU-01 a HU-04 e integración verificadas en el equipo de Brayan. |
| Fase 2 — Valentina | HU-05 a HU-08 completadas y verificadas. Queda la revisión editorial de Master. |
| Fase 3, profesores — Valentina | HU-09 a HU-12 completadas y verificadas el 21/12/2026. |
| Fase 3, ranking — Valentina | Juan Diego autoriza expresamente el 21/12/2026 que Valentina adelante HU-13, originalmente asignada a Brian, y ajuste el título de `/admin` en esta sesión. Implementación e integración verificadas. Revisión visual final con Juan Diego pendiente. |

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

**Brayan · HU-01 verificada localmente el 20/12/2026.** El menú permite crear una cuenta, entrar, volver del combate y cerrar sesión. Se conserva Jugar como invitado. El servidor normaliza el correo y garantiza su unicidad. El registro admite solo estudiantes, rechaza campos extra y protege contraseñas de 8 a 128 caracteres con Argon2id. El token permanece en memoria del juego. El servidor conserva su huella y lo invalida al cerrar sesión o cumplirse 12 horas.

- Archivos principales en backend: `app/acceso.py`, `app/main.py`, `requirements.txt` y `tests/{fixture_server,test_acceso,probar_acceso_godot}.py`. En Godot: `scenes/main_menu.tscn`, `scripts/main_menu.gd`, `scripts/acceso.gd` y `tests/test_acceso.gd`. Se reutilizan Crimson Pro, el marco de tienda y el acabado nativo.
- Desde backend, tras instalar requirements.txt, ejecutar `python -m unittest discover -s tests -v` con el entorno virtual. Pasaron 30 pruebas, incluidas 5 de acceso. Se comprobaron altas, duplicados, campos incompletos, rechazo de permisos extra, credenciales erróneas, caducidad, revocación, acceso sin token y aislamiento entre dos cuentas.
- Con el mismo entorno, `python -m tests.probar_acceso_godot <ruta_del_ejecutable_de_consola>` pasó 10 comprobaciones contra SQLite temporal. En Godot, las pruebas de navegación (5), combate (163) y guardado (28) pasaron sin fallos. Se revisaron visualmente menú y formulario a 1280 × 720.
- PostgreSQL 16 verificó alta, inicio, consulta y cierre en una transacción revertida. Se confirmó la ausencia de la cuenta temporal. La API local rechazó la consulta anónima con HTTP 401 y conservó las 40 preguntas.
- Alcance: se protegen la consulta y el cierre de sesión. El administrador local preexistente conserva sus permisos anteriores. Los archivos locales de invitado y estudiante se separan para evitar sobrescrituras. Quedan pendientes el perfil e historial (HU-02), los checkpoints validados por cuenta (HU-03) y el desempeño (HU-04).

### HU-02. Perfil e historial de partidas

*Como estudiante, quiero consultar mis puntos y mis partidas anteriores para conocer mi progreso.*

**Criterios de aceptación:**

- El perfil muestra puntos acumulados, partidas finalizadas y resultados individuales.
- Cada partida conserva su fecha, desenlace, puntaje y dificultades recorridas.
- Una partida finalizada acredita su puntaje una sola vez.
- Comprar comodines modifica las monedas de la partida según las reglas existentes.
- Una partida en curso no se contabiliza como una nueva partida finalizada.

**Pruebas:** finalizar una partida; iniciar otra; cerrar y volver a entrar; consultar resultados anteriores; repetir el envío de un resultado y comprobar que no duplica los puntos.

**Brayan · HU-02 verificada localmente el 20/12/2026.** Mi perfil muestra el total, la cantidad y cinco resultados por página con fecha de registro en UTC, desenlace, puntaje y ruta. Se conserva el acceso como invitado sin acreditar puntos. El cierre se envía después de los bonos. Si falla la conexión, el juego reintenta al abrir o actualizar el perfil de la misma cuenta.

- La API valida la sesión, consulta las versiones originales y recalcula puntos en unidades de medio punto, vida, compras y bonos. El total se obtiene de las partidas finalizadas. La clave única de partida se conserva al recuperar el checkpoint. El reenvío idéntico devuelve el resultado previo. Un contenido distinto o una cuenta diferente recibe HTTP 409.
- Backend: `app/perfil.py`, `app/main.py`, `tests/fixture_server.py`, `tests/test_perfil.py` y `tests/probar_acceso_godot.py`. Godot: `scenes/main_menu.tscn`, `scripts/{acceso,main_menu,perfil,combate,resultados_perfil}.gd` y `tests/test_perfil.gd`. Marco, tipografía, héroe y controles nativos compartidos.
- En backend con el entorno virtual, `python -m unittest discover -s tests -v` pasó 34 pruebas. Se comprobaron derrota, salida sin Master, victoria perfecta, medios puntos, acceso, cuentas separadas, cierres inválidos y duplicados. PostgreSQL 16 confirmó 220 puntos por una victoria perfecta enviada dos veces. Se revirtió la transacción y se comprobó que no quedaron datos de prueba.
- `python -m tests.probar_acceso_godot <ejecutable_de_consola> --perfil` pasó 14 comprobaciones con SQLite temporal. Simulación de turnos, compra, doble recuperación, caída del servidor y reintento, reenvío, nueva partida, cierre y reingreso conservaron un resultado de 15 puntos con 11 monedas. Sin la opción de perfil pasaron las 10 comprobaciones de acceso.
- Regresión Godot sin fallos: combate 163, puntuación 45, guardado 28, tienda 42, umbral 113, navegación 5, tutor 19 y presentación final 10. Revisión visual del perfil a 1280 × 720 con siete resultados ficticios.
- Límites: la fecha es la de recepción del cierre. El cliente aporta tiempos e identificador de partida. La validación de consistencia no certifica el reloj del dispositivo. Los historiales incompletos sin versiones suficientes no se acreditan. Quedan pendientes HU-03 (checkpoints por cuenta) y HU-04 (desempeño).

### HU-03. Checkpoints asociados al usuario

*Como estudiante, quiero recuperar mi partida guardada para continuar desde el último checkpoint válido.*

**Criterios de aceptación:**

- El checkpoint pertenece a la cuenta que lo generó.
- Conserva vida, monedas, dificultad, compras, usos de comodines e historial disponible para el tutor.
- Recuperarlo no vuelve a conceder puntos ni bonos ya registrados.
- La derrota cierra la partida e impide recuperarla como una partida activa.
- Cambiar de cuenta no permite cargar el checkpoint de otro usuario.

**Pruebas:** cerrar y recuperar una partida; repetir la recuperación; cambiar de cuenta; recuperar después de comprar una pista; perder toda la vida; simular una interrupción durante el guardado.

**Brayan · HU-03 verificada localmente el 20/12/2026.** Cada estudiante tiene un checkpoint activo en PostgreSQL. La API obtiene el propietario de la sesión y comprueba las versiones de preguntas, vida, inventario, usos, compras y movimientos antes de confirmar. Cada revisión sustituye el estado completo en una transacción. Una repetición idéntica conserva la revisión y una escritura desactualizada se rechaza. El resultado y el cierre del checkpoint se confirman juntos. Al iniciar otra aventura se solicita confirmación antes de descartar el progreso activo.

- Implementación en `backend/app/{checkpoints,perfil,main}.py` y `game/scripts/{checkpoint_cuenta,acceso,main_menu,combate}.gd`. Pruebas en `backend/tests/{fixture_server,test_checkpoints,probar_acceso_godot}.py` y `game/tests/{test_checkpoint_cuenta,test_perfil}.gd`.
- Desde backend, con el entorno del proyecto, `python -m tests.probar_acceso_godot <ejecutable_de_consola> --checkpoint` ejecutó dos procesos de Godot con la misma base SQLite temporal y tutor simulado. Pasaron 7 comprobaciones de preparación y 14 de recuperación. Se interrumpió una compra antes de confirmarla y se simuló la pérdida de la respuesta después de confirmarla. El reintento cobró la pista una vez. Al reabrir Media se conservaron 7/9 de vida, 47 puntos, 37 monedas, 10 turnos y una pista disponible. Otra cuenta no vio Continuar. Tras usar la pista y guardar Difícil se recuperaron los 15 turnos y el uso, sin reponer la pista. La derrota en Master impidió continuar incluso tras volver a entrar.
- `python -m unittest discover -s tests -v` pasó 38 pruebas, incluidas las 4 de checkpoints. Se rechazaron operaciones ajenas, revisiones anteriores y datos inválidos sin reemplazar el guardado confirmado. PostgreSQL 16 comprobó dos cuentas, reenvío, cierre y una única acreditación de 220 puntos. La transacción de prueba se revirtió y se verificó la ausencia de sus datos.
- Regresión Godot sin fallos: acceso 10, perfil 14, combate 163, puntuación 45, guardado 28, tienda 42, umbral 113, navegación 5, tutor 19 y presentación final 10.
- Alcance: los invitados conservan el guardado local. Los archivos anteriores de estudiante no se borran ni se importan automáticamente porque el servidor no puede verificar su propietario. Se recupera el último checkpoint confirmado, no el turno en curso. Si un cierre queda pendiente por falta de conexión, el equipo bloquea su recuperación local y el servidor confirma el cierre al sincronizar el resultado. Queda pendiente HU-04 y la integración final de la fase.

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

### Entrega de la fase 1 — Brayan, 20/12/2026

Se verificaron el acceso (HU-01), el perfil con puntos e historial (HU-02), la recuperación por cuenta (HU-03) y el desempeño (HU-04).

**HU-04 completada**

- En `backend/app/desempeno.py`, `perfil.py` y `checkpoints.py` se guarda cada turno por partida y orden con pregunta, versión, competencia de la versión, dificultad, selección, resultado, milisegundos y comodines. El servidor valida el resultado y conserva la referencia al descarte sin penalizarlo. El cierre y la acreditación admiten reintentos sin duplicar datos.
- En `game/scripts/resultados_perfil.gd`, `perfil.gd` y `desempeno.gd` se sincronizan los registros y se consultan desde Perfil → Ver desempeño. La API autenticada expone `GET /perfil/desempeno` y `POST /perfil/parciales`. Un historial parcial conserva solo los turnos conocidos y su envío no acredita puntos.

**Evidencias locales**

- Pasaron 43 pruebas del backend. En `backend/tests/test_desempeno.py` se verificaron versiones tras edición, reintentos, datos inválidos, separación de cuentas e historiales antiguos. Tras volver a iniciar sesión, un parcial con los turnos 2 y 5 de cinco conservó solo esos dos.
- Godot 4.7.1 con `python -m tests.probar_acceso_godot` y la ruta del ejecutable de consola desde backend. Pasaron 10 comprobaciones de acceso, 18 con `--perfil` y 31 con `--checkpoint` en dos procesos. Casos en `game/tests/test_acceso.gd`, `test_perfil.gd` y `test_checkpoint_cuenta.gd`.
- Registro, partida, checkpoint, reapertura, recuperación, resultado y cierre de sesión con dos cuentas aisladas. Se probó el tutor simulado y el cambio de pregunta en Master. La sustituta agotó el tiempo. Se registraron 14 aciertos, 2 errores y 1 tiempo agotado en 17 turnos, con un único resultado de 85 puntos. La otra cuenta quedó sin datos. Al volver a entrar, el checkpoint cerrado permaneció cerrado.
- PostgreSQL local en una transacción de prueba revertida. Al reenviar 20 aciertos se conservaron 20 respuestas y 220 puntos una sola vez. Se verificó el aislamiento de la segunda cuenta y la ausencia de registros temporales tras la reversión.
- Regresión Godot sin fallos. Combate 163, puntuación 45, guardado 28, tienda 42, umbral de tiempo 113, navegación 5, tutor 19, presentación final 10, comodines 37, comodines avanzados 43, rediseño de tienda 72 y respuestas animadas 27.

**Entrega a Valentina**

La fase 1 queda cerrada. La fase 2 deberá aportar el catálogo y asociar `competencia_id` a la versión de pregunta. Los registros sin clasificación quedan pendientes. Las pruebas con tutor simulado verifican el registro de uso. La disponibilidad del proveedor externo sigue sin comprobarse por falta de configuración. El CRUD, el bloque docente y el ranking quedan fuera de esta entrega.

### Ajuste posterior de fase 1 — Sesión obligatoria y salida voluntaria

Por solicitud de Brayan, se reemplaza el acceso de invitado descrito en los registros anteriores. Los guardados locales antiguos se conservan sin ofrecerlos en el menú. En `game/scripts/main_menu.gd` se exige sesión y se verifica el progreso con el servidor antes de jugar o continuar. En `game/scripts/combate.gd` se verifica la sesión al reiniciar. En `game/scenes/combate.tscn` el checkpoint ofrece Continuar y Volver al menú una vez confirmado el guardado. Volver conserva la sesión y la partida sin finalizarla. Se mantiene Finalizar aventura antes de Master.

Pruebas aisladas de Godot sin fallos en el equipo de Brayan. Navegación 3, acceso 11, perfil 18, checkpoint por cuenta 36 e integración general 76. Se comprobó el bloqueo sin sesión y con sesión inválida, la salida y recuperación con 5 respuestas y 25 puntos, y el bloqueo de salida durante una compra sin confirmar.

### Ajuste de HU-01 — Recordar una cuenta en Windows

En `game/scripts/sesion_local.gd` y `acceso.gd` el juego recuerda una sola cuenta por perfil de Windows. DPAPI protege el token y el origen en user://. Se consulta la sesión al abrir, antes de habilitar la cuenta. El cierre borra el registro local incluso si falla la conexión. En ese caso el servidor puede conservar la sesión hasta su vencimiento. No se almacena la contraseña.

En `backend/app/acceso.py` el inicio con `?recordar=true` dura 30 días desde la autenticación. Sin esa opción, o con el servidor anterior, dura 12 horas. El servidor local anterior seguía activo al realizar las pruebas. La nueva duración requiere reiniciarlo e iniciar sesión de nuevo.

Pasaron 44 pruebas de backend y 73 comprobaciones aisladas de Godot (3 navegación, 13 acceso, 18 perfil y 39 checkpoint). Se verificaron dos procesos de Godot, restauración de la cuenta y del progreso, cambio de cuenta, rechazo de sesión inválida, cierre conectado y cierre local sin servidor.

## Fase 2. CRUD y clasificación de preguntas

**Responsable: Valentina (Vale).**

**Objetivo:** sustituir la clasificación abierta por un catálogo controlado y mejorar la calidad del banco de preguntas.

Las cinco competencias genéricas de Saber Pro son **Lectura Crítica, Razonamiento Cuantitativo, Competencias Ciudadanas, Comunicación Escrita e Inglés**. [Fuente: ICFES](https://www.icfes.gov.co/evaluaciones-icfes/acerca-del-examen-saber-pro/).

### Paso 0 de Valentina: migración y reporte del banco

`backend/tests/fixture_server.py`: SQLite temporal por servidor, WAL y `busy_timeout` de 15 000 ms verificados. Se comprobó que el archivo desaparece después de `engine.dispose()`. Sin cambiar la caché de sentencias, Godot 4.7.1 pasó 11 comprobaciones de preparación y 28 de recuperación con `tests.probar_acceso_godot --checkpoint`.

PostgreSQL 5433: respaldo externo en formato personalizado con `pg_dump`, índice comprobado con `pg_restore -l`. Auditoría `SELECT tema, dificultad, COUNT(*) FROM preguntas GROUP BY 1,2`: en orden Fácil/Intermedio/Difícil, aritmética 3/2/2, álgebra 1/2/2, estadística, geometría y proporcionalidad 2/2/2 cada una. Master: 10 con el tema literal `razonamiento cuantitativo`.

Desde `backend`, `python -m migraciones.fase2 --contenedor quiz-adventure-db-db-1 --dry-run` terminó en ROLLBACK; se verificó que `estado` seguía ausente. Aplicación sin `--dry-run`: 40 publicadas, 30 clasificadas, 10 pendientes. Segunda aplicación: cero inserciones y actualizaciones. Se conservaron las 14 versiones sin reescribirlas. **Sin explicación: todos los IDs del 1 al 40 inclusive.**

**Pendientes de revisión manual en `/admin`**: buscar «pendiente», elegir competencia y tema específico, indicar capacidad y añadir explicación. Guardar una pregunta publicada la habilita si supera la validación. Si se quiere revisar antes de habilitarla, desactivarla primero y publicarla al terminar. Las diez Master están excluidas de partidas nuevas; sus versiones históricas siguen disponibles.

| ID | Enunciado original |
| --- | --- |
| 31 | Un articulo cuesta $80.000. Se aumenta su precio un 25% y luego se descuenta un 20% sobre el nuevo valor. Cual es el precio final? |
| 32 | En un grupo de 40 estudiantes, 24 estudian ingles y 18 estudian frances. Si 8 estudian ambos idiomas, cuantos no estudian ninguno? |
| 33 | Si 3 maquinas producen 120 piezas en 4 horas, cuantas piezas producen 5 maquinas en 6 horas al mismo ritmo? |
| 34 | La media de 5 numeros es 14. Si se elimina uno de ellos la media de los 4 restantes es 15. Que numero se elimino? |
| 35 | Una poblacion de bacterias se duplica cada 3 horas. Si inicialmente hay 500 bacterias, cuantas habra despues de 12 horas? |
| 36 | Un trabajo se termina en 12 dias con 6 operarios. Cuantos dias tomaria con 9 operarios trabajando al mismo ritmo? |
| 37 | El area de un circulo aumenta cuando su radio se duplica. En que factor se multiplica el area original? |
| 38 | En una encuesta a 200 personas, el 35% prefiere el producto A y el 45% el producto B. Cuantas personas no prefieren ninguno de los dos? |
| 39 | Si el 15% de un numero es 45, cual es el 40% de ese mismo numero? |
| 40 | Un vehiculo recorre 150 km en 2 horas y luego 180 km en 3 horas. Cual es su velocidad promedio en todo el recorrido? |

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

### Cierre de fase 2 — Valentina

**HU-05 completada.** `backend/app/catalogo.py`, `models.py`, `schemas.py` y `routes/preguntas.py` definen las cinco competencias LC, RC, CC, CE e ING y nueve temas iniciales. `/admin` ofrece selectores vinculados. Se guardó una pregunta por competencia y se rechazaron códigos alterados, temas ajenos e inexistentes. Las rutas públicas de juego siguen utilizando cadenas normalizadas.

**HU-06 completada.** `acceso.py`, `crear_autor.py` y `static/admin.html` reutilizan las sesiones opacas y Argon2id. Solo profesor y admin consultan las respuestas del banco y lo modifican. El token del panel permanece en memoria. El formulario admite borradores con clasificación, dificultad y explicación. Publicar exige además capacidad, enunciado y, en selección múltiple, cuatro opciones distintas y una correcta. Una edición publicada se valida antes de guardar. `DELETE` queda reservado a borradores nunca usados; el resto se desactiva. Se verificaron 401, 403, 422 y 409 por HTTP, incluidos intentos de enviar `rol`, `competencia_id` y `estado`, y la exclusión de borradores e inactivas.

**HU-07 completada.** `backend/migraciones/fase2.py`, `app/versiones.py`, `desempeno.py` y `game/scripts/desempeno.gd` conservan la versión de cada turno y muestran su competencia o el aviso pendiente. `perfil.py` y `tutor.py` continúan leyendo los campos históricos. Se respondió una pregunta, se registró el turno, se cambió enunciado, competencia y correcta, y se desactivó: historial y resumen del tutor conservaron el original. Se probó también una versión antigua sin campos nuevos. El informe del Paso 0 enumera las 10 pendientes y las 40 sin explicación.

**HU-08 completada.** `app/escritas.py`, `main.py` y el panel separan la práctica conceptual de la producción escrita. Rúbrica 1: texto argumentativo, propuesta pedagógica editable, no una rúbrica literal del ICFES. Consultar `GET /escritas` y `GET /rubricas/1`; editar mediante `PUT /rubricas/1` o en el panel. El estudiante envía `POST /escritas/{pregunta_id}/entregas` y consulta `GET /perfil/escritas`. Un autor consulta `GET /entregas-texto` y revisa con `POST /entregas-texto/{id}/revisar`, una valoración de 0 a 3 por criterio original y comentarios. La entrega conserva la consigna y la rúbrica recibidas. Se verificó que editar la rúbrica no altera la entrega y que ni el envío pendiente ni la revisión modifican puntos, historial ni los 15 turnos calificados que sirven de base para los porcentajes. No se añadió redacción en Godot.

**Evidencia de integración.**

- Backend Python 3.12: 56/56 ejecuciones de `unittest discover -s tests`, incluidas las heredadas en tutor. Servidores HTTP y cuentas aislados en SQLite temporal sin modificar la caché. Pruebas en `backend/tests/{fixture_server,test_preguntas,test_perfil,test_desempeno}.py`. El alta local se verificó en SQLite. Tutor con generador simulado; no se validó Gemini en vivo.
- `test_seleccion_exclusion_y_conteos` en `test_preguntas.py`, heredada por `PruebasTutor`, espera diez Master sintéticas clasificadas. `test_master_pendiente` verifica el escenario real de diez pendientes: conteo cero, temas vacíos y aleatoria 404. En PostgreSQL 5433 se verificaron por consulta de solo lectura 40 preguntas, 5 competencias, 10/10/10/0 jugables, 14 versiones históricas, 3 criterios y cero entregas. La migración ampliada de HU-08 también pasó simulación, aplicación y repetición sin cambios.
- Godot 4.7.1, modo headless: 635/635 generales; acceso 13/13, perfil 18/18 y checkpoint 39/39 con `tests.probar_acceso_godot`. Integración 223/223: base 76, comodines 26, avanzados 24, tutor 20, umbral 47, ambiente 18 y recuperación de tutor 3 + 9. Se corrigieron dos supuestos antiguos autorizados: `game/tests/test_checkpoint_cuenta.gd` comprueba la clasificación de los 17 turnos y `test_recuperacion_tutor.gd` inicia sesión con autor del fixture para editar. Los tres scripts modificados pasaron `--check-only`.
- Edge con Playwright en fixture: acceso, creación, publicación, desactivación de respuesta abierta y cierre de sesión. Sin desbordamiento horizontal a 375 y 1280 px. Un enunciado con etiqueta HTML se mostró como texto, sin crear imágenes.

**Operación y pendientes.** El respaldo `quiz-pre-fase2-0e17ad3feec24c3aa11877e61e244ca7.dump` está fuera del repositorio, en la carpeta del usuario. Reiniciar el backend si sigue activo un proceso anterior. No se creó ningún autor en PostgreSQL: desde `backend` y con el entorno del proyecto, ejecutar localmente `python -m app.crear_autor` con un correo nuevo y contraseña privada. Completar la revisión editorial de Master antes de probar ese nivel en el banco real. Revisar con Juan Diego el acabado visual. Continúa Valentina con HU-09 a HU-12 cuando confirme. HU-13 sigue reservada a Brian.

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

### Entrega docente de Valentina · 21/12/2026

**HU-09.** `backend/migraciones/fase3.py` añade grupos y pertenencias. `backend/app/docencia.py`, `crear_autor.py` y `main.py` reutilizan las sesiones y los roles. Solo administración asigna o revoca el rol docente y gestiona grupos y matrículas. El profesor consulta el historial de estudiantes actualmente matriculados en sus grupos. Un cambio de grupo modifica el acceso al historial completo. Revocar el rol bloquea la siguiente consulta; los grupos se conservan para reasignarlos. Al promover un estudiante se retiran sus matrículas. El perfil propio permanece disponible. La cola global de revisión de textos de HU-08 conserva sus permisos de autor por decisión de Valentina.

**HU-10.** `backend/app/reportes.py` y `static/admin.html` incorporan búsqueda por nombre, grupo, competencia y mes o fechas UTC, historial paginado, puntos, partidas, actividad, tiempos y ayudas. Con competencia se suman una vez las partidas finalizadas que la incluyeron; el detalle muestra solo turnos correspondientes. Un parcial aporta únicamente turnos conocidos. Los cierres antiguos sin detalle conservan sus puntos. Las versiones sin competencia figuran en `sin_clasificar`. Se distinguen cero y ausencia de observaciones. Los reportes excluyen las entregas escritas en cualquier estado.

**HU-11.** `backend/app/estadistica.py` calcula media, mediana, modas, extremos y desviación poblacional con una observación por estudiante con datos. El valor individual es el puntaje medio de cierres, el porcentaje de aciertos sobre todos los turnos observados o el tiempo medio en segundos, incluidos los tiempos agotados. Combinar puntaje y competencia devuelve 422. Sin repeticiones se indica ausencia de moda. La fórmula z del criterio se aplica antes del redondeo, solo con grupo suficiente y desviación positiva. Se identifica como medida interna.

**HU-12.** Seguimiento mensual UTC de hasta 24 meses, con preguntas distintas, turnos, partidas, parciales, uso de los seis comodines y cambio en puntos porcentuales. `backend/app/config_docente.py` lee `DOCENCIA_MINIMO_OBSERVACIONES` (5 por defecto, mínimo permitido 2): estudiantes para z y turnos en cada mes consecutivo para tendencia. Solo se muestran resúmenes guardados con clave y sesión coincidentes con partidas autorizadas, rotulados como orientación. No se solicita generación a Gemini.

**Verificación y pendientes.** Véase [PRUEBAS.md](PRUEBAS.md) para migración, pruebas HTTP, Godot y Edge. Las diez Master permanecen pendientes de revisión. Valentina creará localmente la cuenta de administración (`python -m app.crear_autor --rol admin` desde `backend`), y podrá asignar profesores y grupos en `/admin`. La revisión estética final corresponde a Juan Diego. Se detiene la implementación: sigue Brian con HU-13. La integración final de fase sigue pendiente.

### HU-13. Tabla de ranking

**Responsable en esta sesión: Valentina**, por reasignación expresa de Juan Diego. Esta excepción prevalece sobre el reparto original y su regla de entrega.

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

**Entrega final de Valentina · 21/12/2026.** Se adelanta el bloque originalmente asignado a Brian con autorización expresa de Juan Diego. Los seis criterios de HU-13 se verificaron con el alcance aprobado para esta sesión. Evidencia y archivos en [PRUEBAS.md](PRUEBAS.md).

- `GET /ranking` requiere sesión. Los tres roles ven la clasificación global, incluidos estudiantes sin grupo. Profesor y administración pueden limitarla a un grupo autorizado. El alcance global solo abre la clasificación; las fichas y las estadísticas mantienen sus permisos. Sin filtros por competencia o periodo.
- Se suman los medios puntos de los cierres validados, una vez por partida. Los estudiantes sin partidas participan con cero. Los empates comparten puesto (1, 1, 3). Se ordena por puntos descendentes, `lower(nombre)` e identificador internos ascendentes. SQLite y PostgreSQL pueden ordenar las tildes de forma distinta según la intercalación y conversión de mayúsculas. Páginas de 20 por defecto, máximo 100. `mi_posicion` se calcula antes del corte.
- Solo participan cuentas de rol estudiante. Una cuenta de prueba registrada con ese rol también participa por decisión expresa. Se muestra el nombre visible tal como fue registrado. El ranking omite identificadores, correos de cuenta y credenciales. Se recomienda evitar datos privados en el nombre visible.
- Godot incluye Ranking desde el menú. `/admin` conserva «Banco de preguntas» como pestaña interna y muestra «Módulo de administración» en el acceso y las secciones, incluida Ranking.
- Cierre integrado: checkpoint sin puntos acreditados, recuperación, cierre con 85 puntos y coincidencia entre perfil, ranking global, grupo, ficha y estadísticas de una partida. Sigue Juan Diego con la revisión estética, incluida la ventana nativa de Godot. Se conserva el pendiente editorial de las diez Master.

## Criterio de finalización del plan

El plan estará cumplido cuando las tres fases superen sus pruebas de aceptación e integración, los datos permanezcan consistentes entre cuenta, partida, tutor, panel docente y ranking, y la revisión visual confirme que los nuevos sistemas conservan la estética aprobada del juego.
