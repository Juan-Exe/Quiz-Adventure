extends Control

const BASE_URL := "http://127.0.0.1:8000"
const COLOR_CORRECTA := Color(0.2, 0.7, 0.3)
const COLOR_INCORRECTA := Color(0.75, 0.2, 0.2)
const SEGUNDOS_ANTES_DE_SIGUIENTE := 0.4
const DURACION_FADE := 0.15

const DURACION_EMBESTIDA := 0.25
const DURACION_IMPACTO := 0.5

## Desenfoque de movimiento: cuanto se difumina el sprite por cada
## unidad de velocidad, y el tope para que no se vuelva ilegible.
## El factor esta calibrado para que la embestida, que alcanza unos
## 4500 px/s, llegue a un arrastre de 0.05 del ancho del sprite.
const DESENFOQUE_POR_VELOCIDAD := 0.0065
const DESENFOQUE_MAXIMO := 0.075

## Encuadre cinematografico del ataque, al estilo de Darkest Dungeon:
## la escena se acerca al combatiente que golpea, el HUD se retira y
## unas bandas oscuras cierran arriba y abajo.
##
## El acercamiento es corto y con salida rapida, porque la queja mas
## repetida sobre ese juego es que un zoom en cada accion acaba
## cansando. Aqui se mantiene moderado y las respuestas siguen
## visibles, de modo que no interrumpe la lectura.
const ZOOM_ATAQUE := 1.38
const ZOOM_ENTRADA := 0.16
const ZOOM_SALIDA := 0.28
## Parte del ancho que debe ocupar la zona del choque. Por debajo de
## esto el plano no cierra lo suficiente y la escena sigue leyendose
## como un plano general.
const ENCUADRE_OCUPACION := 0.85
## Pausa para leer que respuesta era la correcta antes de que el plano
## cerrado oculte los botones.
const SEGUNDOS_LEER_RESPUESTA := 0.65
## Temas probados sin exito en la busqueda actual. Evita recorrer en
## circulo combinaciones ya agotadas.
var _temas_sin_preguntas: Dictionary = {}
## La interfaz se desvanece mas despacio que el zoom, para que la
## transicion se lea como un fundido y no como un corte.
const FADE_UI_SALIDA := 0.3
const FADE_UI_ENTRADA := 0.38

const HEROE_IDLE := preload("res://assets/sprites/heroe/heroe_idle.png")
const HEROE_ATAQUE := preload("res://assets/sprites/heroe/heroe_ataque.png")
const HEROE_HERIDO := preload("res://assets/sprites/heroe/heroe_herido.png")
const ENEMIGO_IDLE := preload("res://assets/sprites/enemigo/enemigo_idle.png")
const ENEMIGO_ATAQUE := preload("res://assets/sprites/enemigo/enemigo_ataque.png")
const ENEMIGO_HERIDO := preload("res://assets/sprites/enemigo/enemigo_herido.png")

const Reglas := preload("res://scripts/reglas.gd")

## Escena de combate: pide una pregunta al backend, la muestra con sus
## 4 opciones, y al responder valida contra el backend marcando en
## verde/rojo el resultado.
##
## Sobre esa base implementa la progresion descrita en el documento de
## reglas: puntaje, corazones, cronometro de 150 s con penalizacion por
## lentitud, bloques de 5 preguntas por dificultad y bonus. Al acertar
## 5 preguntas de un bloque el enemigo cae y se sube de dificultad.
## Si los corazones llegan a 0 la partida termina.
##
## La referencia del prototipo se puede ocultar con la tecla R mientras
## se ajusta el layout.

@onready var referencia: TextureRect = $ReferenciaPrototipo
@onready var enunciado_label: Label = $Enunciado
@onready var http_request: HTTPRequest = $HTTPRequest
@onready var respuestas_grid: GridContainer = $Respuestas
@onready var heroe: TextureRect = $Heroe
@onready var enemigo: TextureRect = $Enemigo
## Los corazones viven en su propia capa para que el plano cerrado del
## ataque no los escale ni los empuje fuera de pantalla: durante el
## golpe del enemigo deben seguir visibles en su sitio.
@onready var indicador_corazones: Control = $CapaVida/Corazones
@onready var indicador_progreso: Control = $HUD/CentradorProgreso/Progreso
@onready var label_cronometro: Label = $HUD/Cronometro
@onready var label_aviso: Label = $HUD/Aviso
@onready var cinematica: Control = $Cinematica
@onready var pantalla_fin: Panel = $PantallaFin
@onready var titulo_fin: Label = $PantallaFin/Titulo
@onready var detalle_fin: Label = $PantallaFin/Detalle
@onready var botones: Array[Button] = [
	$Respuestas/Respuesta1,
	$Respuestas/Respuesta2,
	$Respuestas/Respuesta3,
	$Respuestas/Respuesta4,
]

var heroe_posicion_original: Vector2
var enemigo_posicion_original: Vector2

const SHADER_DESENFOQUE := preload(
	"res://assets/shaders/desenfoque_movimiento.gdshader"
)
## Posicion del fotograma anterior, para medir la velocidad de cada
## combatiente y traducirla en desenfoque.
var _posicion_previa: Dictionary = {}

const OPCIONES := ["a", "b", "c", "d"]

var reglas: Reglas

var pregunta_actual_id: int = -1
var peticion_en_curso: bool = false
var indice_elegido_actual: int = -1

var dificultad_actual: String = "facil"
var tema_actual: String = ""
# ya_usadas_por_combo["facil|musica"] = [1, 4, 9]
var ya_usadas_por_combo: Dictionary = {}
var temas_por_dificultad: Dictionary = {}
var dificultades_consultadas: int = 0

# Estado de la partida
var puntaje: int = 0
## Vida en cuadros: cada corazon son tres, asi que la partida
## arranca con nueve. Un fallo apaga los que marque su dificultad.
var cuadros_vida: int = 0
var aciertos_en_bloque: int = 0
var fallos_en_bloque: int = 0
var fallos_totales: int = 0
var lentas_totales: int = 0
var partida_terminada: bool = false
## Preguntas ya resueltas en toda la partida.
var respondidas_totales: int = 0
## Resultado de la pregunta en curso, para pintar su punto al avanzar.
var ultimo_acierto: bool = false

# Cronometro de la pregunta en curso
var tiempo_restante: float = 0.0
var cronometro_activo: bool = false


func _ready() -> void:
	reglas = Reglas.new()
	cuadros_vida = reglas.cuadros_iniciales()
	heroe_posicion_original = heroe.position
	enemigo_posicion_original = enemigo.position
	for combatiente in [heroe, enemigo]:
		var material := ShaderMaterial.new()
		material.shader = SHADER_DESENFOQUE
		combatiente.material = material
		_posicion_previa[combatiente] = combatiente.position
	http_request.request_completed.connect(_on_request_completed)
	for i in botones.size():
		botones[i].pressed.connect(_on_respuesta_pressed.bind(i))
		botones[i].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	indicador_corazones.configurar(
		int(reglas.CORAZONES_INICIALES), cuadros_vida
	)
	indicador_progreso.configurar(
		reglas.ORDEN_DIFICULTADES, reglas.PREGUNTAS_POR_BLOQUE
	)
	_refrescar_hud()
	_cargar_temas_y_empezar()


func _process(delta: float) -> void:
	_actualizar_desenfoque(delta)

	if not cronometro_activo:
		return
	tiempo_restante = maxf(tiempo_restante - delta, 0.0)
	_refrescar_cronometro()
	if tiempo_restante <= 0.0:
		cronometro_activo = false
		_on_tiempo_agotado()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		referencia.visible = not referencia.visible


# --- HUD -------------------------------------------------------------

func _refrescar_hud() -> void:
	indicador_corazones.actualizar(cuadros_vida)
	_refrescar_cronometro()


func _refrescar_cronometro() -> void:
	# El cronometro solo se asoma cuando el tiempo aprieta: mientras haya
	# margen de sobra no aparece, para no cargar la pantalla.
	var apremia := cronometro_activo and tiempo_restante <= reglas.umbral_segundos()
	if not apremia:
		if label_cronometro.modulate.a > 0.0:
			_desvanecer_cronometro()
		return

	var total := int(ceilf(tiempo_restante))
	label_cronometro.text = "%d:%02d" % [total / 60, total % 60]
	if label_cronometro.modulate.a < 1.0:
		create_tween().tween_property(label_cronometro, "modulate:a", 1.0, 0.25)


func _desvanecer_cronometro() -> void:
	create_tween().tween_property(label_cronometro, "modulate:a", 0.0, 0.2)


func _mostrar_aviso(texto: String, color: Color) -> void:
	label_aviso.text = texto
	label_aviso.add_theme_color_override("font_color", color)
	var tween := create_tween()
	tween.tween_property(label_aviso, "modulate:a", 1.0, 0.12)
	tween.tween_interval(0.9)
	tween.tween_property(label_aviso, "modulate:a", 0.0, 0.3)


# --- Carga inicial ---------------------------------------------------

func _cargar_temas_y_empezar() -> void:
	for dificultad in reglas.ORDEN_DIFICULTADES:
		var http := HTTPRequest.new()
		add_child(http)
		var url := "%s/preguntas/temas/%s" % [BASE_URL, dificultad]
		http.request_completed.connect(
			_on_temas_recibidos.bind(dificultad, http), CONNECT_ONE_SHOT
		)
		http.request(url)


func _on_temas_recibidos(
	result: int,
	response_code: int,
	_headers: PackedStringArray,
	body: PackedByteArray,
	dificultad: String,
	http: HTTPRequest
) -> void:
	http.queue_free()
	dificultades_consultadas += 1

	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var temas: Variant = JSON.parse_string(body.get_string_from_utf8())
		if temas is Array and temas.size() > 0:
			temas_por_dificultad[dificultad] = temas

	# Cuando ya consultamos las 4 dificultades (tengan o no temas), arrancamos
	# con la primera dificultad del orden que si tenga contenido.
	if dificultades_consultadas == reglas.ORDEN_DIFICULTADES.size() \
			and pregunta_actual_id == -1 and not peticion_en_curso:
		for dificultad_disponible in reglas.ORDEN_DIFICULTADES:
			if temas_por_dificultad.has(dificultad_disponible):
				dificultad_actual = dificultad_disponible
				break
		if temas_por_dificultad.is_empty():
			enunciado_label.text = "No hay preguntas cargadas en el backend"
		else:
			_refrescar_hud()
			_elegir_siguiente_combo()
			pedir_pregunta()


func _elegir_siguiente_combo() -> void:
	var temas: Array = temas_por_dificultad.get(dificultad_actual, [])
	if temas.is_empty():
		return
	tema_actual = temas[randi() % temas.size()]


func _clave_combo() -> String:
	return "%s|%s" % [dificultad_actual, tema_actual]


# --- Peticiones ------------------------------------------------------

func pedir_pregunta() -> void:
	if peticion_en_curso or partida_terminada:
		return
	if tema_actual == "":
		return
	peticion_en_curso = true
	for boton in botones:
		boton.disabled = true

	var usadas: Array = ya_usadas_por_combo.get(_clave_combo(), [])
	var ya_usadas_str := ",".join(usadas.map(func(id): return str(id)))

	var url := "%s/preguntas/aleatoria/%s/%s" % [
		BASE_URL, dificultad_actual, tema_actual.uri_encode()
	]
	if ya_usadas_str != "":
		url += "?ya_usadas=%s" % ya_usadas_str

	var error := http_request.request(url)
	if error != OK:
		peticion_en_curso = false


func _on_respuesta_pressed(indice: int) -> void:
	if peticion_en_curso or pregunta_actual_id == -1 or partida_terminada:
		return
	cronometro_activo = false
	peticion_en_curso = true
	indice_elegido_actual = indice
	for boton in botones:
		boton.disabled = true

	var url := "%s/preguntas/%d/responder" % [BASE_URL, pregunta_actual_id]
	var cuerpo := JSON.stringify({"opcion": OPCIONES[indice]})
	var headers := ["Content-Type: application/json"]

	var error := http_request.request(url, headers, HTTPClient.METHOD_POST, cuerpo)
	if error != OK:
		peticion_en_curso = false


func _on_request_completed(
	result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		peticion_en_curso = false
		enunciado_label.text = "Error de conexion con el backend"
		return

	if response_code == 404:
		# Se agotaron las preguntas de este tema+dificultad: probamos otro tema.
		peticion_en_curso = false
		_reintentar_con_otro_tema()
		return

	if response_code != 200:
		peticion_en_curso = false
		enunciado_label.text = "Error de conexion con el backend"
		return

	var json: Variant = JSON.parse_string(body.get_string_from_utf8())
	if json == null:
		peticion_en_curso = false
		return

	if json.has("respuestas"):
		_mostrar_pregunta_animada(json)
	elif json.has("correcta"):
		peticion_en_curso = false
		_procesar_resultado(json)


func _reintentar_con_otro_tema() -> void:
	var temas: Array = temas_por_dificultad.get(dificultad_actual, [])
	if temas.is_empty():
		peticion_en_curso = false
		return

	# El tema actual acaba de responder "sin preguntas", asi que se
	# apunta y se prueba el siguiente. Antes se elegia al azar y con
	# dos o tres preguntas por tema la partida volvia una y otra vez a
	# combinaciones agotadas, quedandose esperando para siempre.
	_temas_sin_preguntas[_clave_combo()] = true

	for tema in temas:
		if not _temas_sin_preguntas.has("%s|%s" % [dificultad_actual, tema]):
			tema_actual = tema
			pedir_pregunta()
			return

	# Agotada la dificultad entera: se permite repetir preguntas antes
	# que dejar la partida bloqueada.
	for tema in temas:
		ya_usadas_por_combo.erase("%s|%s" % [dificultad_actual, tema])
		_temas_sin_preguntas.erase("%s|%s" % [dificultad_actual, tema])
	tema_actual = temas[randi() % temas.size()]
	pedir_pregunta()


func _mostrar_pregunta_animada(json: Dictionary) -> void:
	_restaurar_botones()

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(enunciado_label, "modulate:a", 0.0, DURACION_FADE)
	tween.tween_property(respuestas_grid, "modulate:a", 0.0, DURACION_FADE)
	tween.chain().tween_callback(func():
		# La busqueda dio fruto: se olvida que temas fallaron, para que
		# la proxima empiece de cero.
		_temas_sin_preguntas.clear()
		pregunta_actual_id = json["id"]
		enunciado_label.text = json["enunciado"]
		var respuestas: Dictionary = json["respuestas"]
		for i in botones.size():
			botones[i].text = respuestas[OPCIONES[i]]
			botones[i].disabled = false
		peticion_en_curso = false
		_iniciar_cronometro()
		_refrescar_hud()
	)
	tween.chain().set_parallel(true)
	tween.tween_property(enunciado_label, "modulate:a", 1.0, DURACION_FADE)
	tween.tween_property(respuestas_grid, "modulate:a", 1.0, DURACION_FADE)


# --- Cronometro ------------------------------------------------------

func _iniciar_cronometro() -> void:
	tiempo_restante = reglas.LIMITE_TIEMPO
	cronometro_activo = true
	_refrescar_cronometro()


func _on_tiempo_agotado() -> void:
	# Agotar el tiempo equivale a responder incorrectamente: ataca el enemigo.
	if partida_terminada or pregunta_actual_id == -1:
		return
	for boton in botones:
		boton.disabled = true
	indice_elegido_actual = -1
	_mostrar_aviso("TIEMPO AGOTADO", Color(0.95, 0.45, 0.3))
	_registrar_fallo()
	await _secuencia_ataque_enemigo()
	_avanzar_tras_respuesta()


# --- Resultado -------------------------------------------------------

func _procesar_resultado(json: Dictionary) -> void:
	var correcta: bool = json["correcta"]
	var opcion_correcta: String = json["opcion_correcta"]
	var indice_correcto := OPCIONES.find(opcion_correcta)

	var clave := _clave_combo()
	if not ya_usadas_por_combo.has(clave):
		ya_usadas_por_combo[clave] = []
	ya_usadas_por_combo[clave].append(pregunta_actual_id)

	if correcta:
		_pintar_boton(indice_elegido_actual, COLOR_CORRECTA)
		_registrar_acierto()
		# El plano se cierra sobre el combate y oculta los botones, asi
		# que antes se deja ver un instante cual era la respuesta buena.
		await get_tree().create_timer(SEGUNDOS_LEER_RESPUESTA).timeout
		await _secuencia_ataque_heroe()
	else:
		_pintar_boton(indice_elegido_actual, COLOR_INCORRECTA)
		_pintar_boton(indice_correcto, COLOR_CORRECTA)
		_registrar_fallo()
		await get_tree().create_timer(SEGUNDOS_LEER_RESPUESTA).timeout
		await _secuencia_ataque_enemigo()

	_avanzar_tras_respuesta()


func _registrar_acierto() -> void:
	# El puntaje se sigue llevando internamente aunque todavia no se
	# muestre ni se registre: las reglas lo exigen y lo usaran los
	# checkpoints para comprar comodines.
	var ganados := reglas.puntos_acierto(dificultad_actual)
	if tiempo_restante > reglas.umbral_segundos():
		ganados += reglas.BONUS_RAPIDA
	else:
		# Responder pasado el umbral descuenta puntos aunque se acierte.
		ganados -= int(reglas.PENALIZACION_LENTITUD)
		lentas_totales += 1

	puntaje += ganados
	aciertos_en_bloque += 1
	respondidas_totales += 1
	ultimo_acierto = true
	indicador_progreso.registrar(true)
	_refrescar_hud()


func _registrar_fallo() -> void:
	puntaje = maxi(puntaje - reglas.puntos_fallo(dificultad_actual), 0)
	cuadros_vida = maxi(cuadros_vida - reglas.dano_cuadros(dificultad_actual), 0)
	fallos_en_bloque += 1
	fallos_totales += 1
	respondidas_totales += 1
	ultimo_acierto = false
	# El punto se pinta en rojo y el marcador avanza: la fila refleja
	# las preguntas vistas, acertadas o no. Lo que no avanza es el
	# bloque, porque solo los aciertos derrotan al enemigo.
	indicador_progreso.registrar(false)
	_refrescar_hud()


func _avanzar_tras_respuesta() -> void:
	if cuadros_vida <= 0:
		_game_over()
		return

	if aciertos_en_bloque >= reglas.PREGUNTAS_POR_BLOQUE:
		await _completar_bloque()
		if partida_terminada:
			return

	await get_tree().create_timer(SEGUNDOS_ANTES_DE_SIGUIENTE).timeout
	_elegir_siguiente_combo()
	pedir_pregunta()


func _completar_bloque() -> void:
	# Cinco aciertos derrotan al enemigo del bloque y dan paso al
	# siguiente nivel. El cambio de dificultad no se anuncia con texto:
	# la fila de puntos ya muestra en que bloque esta el jugador.
	if fallos_en_bloque == 0:
		puntaje += reglas.BONUS_BLOQUE_SIN_ERRORES
	_refrescar_hud()
	await get_tree().create_timer(0.6).timeout

	var siguiente := _siguiente_dificultad()
	if siguiente == "":
		_victoria()
		return

	dificultad_actual = siguiente
	aciertos_en_bloque = 0
	fallos_en_bloque = 0
	tema_actual = ""
	# Si el bloque costo fallos se gastaron mas preguntas que puntos
	# tiene el grupo, asi que el marcador se alinea al inicio del
	# siguiente en vez de arrastrar el desfase.
	var indice_bloque := reglas.ORDEN_DIFICULTADES.find(siguiente)
	respondidas_totales = indice_bloque * reglas.PREGUNTAS_POR_BLOQUE
	indicador_progreso.saltar_a_bloque(indice_bloque)
	_refrescar_hud()


func _siguiente_dificultad() -> String:
	var indice := reglas.ORDEN_DIFICULTADES.find(dificultad_actual)
	for i in range(indice + 1, reglas.ORDEN_DIFICULTADES.size()):
		var candidata: String = reglas.ORDEN_DIFICULTADES[i]
		if temas_por_dificultad.has(candidata):
			return candidata
	return ""


func _game_over() -> void:
	_cerrar_partida()
	_mostrar_pantalla_fin("GAME OVER", "Te quedaste sin corazones", COLOR_INCORRECTA.lightened(0.35))


func _victoria() -> void:
	_cerrar_partida()

	# La partida perfecta exige terminar sin fallos y todas las respuestas rapidas.
	var perfecta := fallos_totales == 0 and lentas_totales == 0
	if perfecta:
		puntaje += reglas.BONUS_PARTIDA_PERFECTA
	_refrescar_hud()
	_mostrar_pantalla_fin(
		"VICTORIA",
		"Partida perfecta" if perfecta else "Superaste la aventura",
		Color(0.55, 0.88, 0.62)
	)


func _cerrar_partida() -> void:
	partida_terminada = true
	cronometro_activo = false
	for boton in botones:
		boton.disabled = true


## Cubre la escena con la pantalla de cierre. El resultado va aqui y no
## en el enunciado, que es el sitio de las preguntas.
func _mostrar_pantalla_fin(titulo: String, detalle: String, color: Color) -> void:
	titulo_fin.text = titulo
	titulo_fin.add_theme_color_override("font_color", color)
	detalle_fin.text = detalle
	pantalla_fin.modulate.a = 0.0
	pantalla_fin.visible = true
	create_tween().tween_property(pantalla_fin, "modulate:a", 1.0, 0.45)


# --- Encuadre cinematografico ----------------------------------------

## Cierra el plano sobre quien ataca: acerca la escena, la desplaza
## hacia el y retira el HUD tras las bandas oscuras.
##
## La raiz es un Control y no hay camara, asi que el acercamiento se
## consigue escalando la propia escena desde el punto donde ocurre el
## golpe. El pivote se fija en el atacante para que el zoom no arrastre
## la accion fuera de pantalla.
func _entrar_en_plano(hacia_el_heroe: bool) -> void:
	# El escalado parte del centro: con el pivote sobre el atacante la
	# escena se despega del borde opuesto y asoma el fondo de la
	# ventana. El encuadre se lleva luego al punto del choque con un
	# desplazamiento aparte, acotado por el margen que deja el zoom.
	pivot_offset = size * 0.5

	# El plano no se centra en el atacante sino donde se encuentran los
	# dos: ahi es donde ocurre el golpe, y asi ninguno queda fuera.
	var centro_choque: float
	if hacia_el_heroe:
		var llegada := enemigo_posicion_original.x - heroe.size.x * 0.6
		centro_choque = (llegada + enemigo_posicion_original.x + enemigo.size.x) * 0.5
	else:
		var llegada := heroe_posicion_original.x + heroe.size.x * 0.6
		centro_choque = (heroe_posicion_original.x + llegada + enemigo.size.x) * 0.5

	var margen := (ZOOM_ATAQUE - 1.0) * size.x * 0.5
	var desvio := clampf((size.x * 0.5 - centro_choque) * ZOOM_ATAQUE, -margen, margen)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE * ZOOM_ATAQUE, ZOOM_ENTRADA)
	tween.tween_property(self, "position:x", desvio, ZOOM_ENTRADA)
	tween.tween_property(cinematica, "modulate:a", 1.0, ZOOM_ENTRADA)

	# Con el plano cerrado la interfaz queda recortada por los bordes,
	# asi que se funde a negro y la pantalla se reserva al combate. El
	# fundido es mas lento que el zoom para que se lea como transicion.
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(enunciado_label, "modulate:a", 0.0, FADE_UI_SALIDA)
	tween.tween_property(respuestas_grid, "modulate:a", 0.0, FADE_UI_SALIDA)
	for elemento in _ui_que_se_retira(hacia_el_heroe):
		tween.tween_property(elemento, "modulate:a", 0.0, FADE_UI_SALIDA)


## Partes del HUD que se ocultan durante el plano.
##
## Cuando el golpe lo recibe el heroe los corazones se quedan: es el
## momento en que pierden un cuadro y esconderlos desperdiciaria la
## unica animacion que cuenta ese dano.
func _ui_que_se_retira(ataca_el_heroe: bool) -> Array:
	var partes: Array = [indicador_progreso, label_cronometro, label_aviso]
	if ataca_el_heroe:
		partes.append(indicador_corazones)
	return partes


## Devuelve la escena a su encuadre normal.
func _salir_de_plano() -> void:
	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, ZOOM_SALIDA)
	tween.tween_property(self, "position:x", 0.0, ZOOM_SALIDA)
	tween.tween_property(cinematica, "modulate:a", 0.0, ZOOM_SALIDA)

	# La interfaz vuelve con un fundido algo mas largo que el de
	# salida, de modo que reaparece ya con el encuadre asentado.
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(enunciado_label, "modulate:a", 1.0, FADE_UI_ENTRADA)
	tween.tween_property(respuestas_grid, "modulate:a", 1.0, FADE_UI_ENTRADA)
	# Se restauran los corazones si se habian retirado; en caso
	# contrario el tween no cambia nada. El cronometro queda fuera a
	# proposito: su opacidad la decide el tiempo restante, y forzarlo
	# aqui lo haria asomar con la pregunta recien empezada.
	for elemento in [indicador_progreso, indicador_corazones]:
		tween.tween_property(elemento, "modulate:a", 1.0, FADE_UI_ENTRADA)


# --- Animaciones -----------------------------------------------------

## Difumina a cada combatiente segun lo rapido que se este moviendo.
##
## Se mide el desplazamiento real entre fotogramas y se traduce en el
## arrastre que aplica el shader, de modo que el sprite se emborrona
## al embestir y recupera la nitidez al frenar, sin que la animacion
## tenga que avisar de nada.
func _actualizar_desenfoque(delta: float) -> void:
	if delta <= 0.0:
		return
	for combatiente in [heroe, enemigo]:
		var material := combatiente.material as ShaderMaterial
		if material == null:
			continue

		var previa: Vector2 = _posicion_previa.get(combatiente, combatiente.position)
		var velocidad: Vector2 = (combatiente.position - previa) / delta
		_posicion_previa[combatiente] = combatiente.position

		# El arrastre va en coordenadas UV, asi que la velocidad en
		# pixeles se divide por el tamano del sprite.
		var arrastre := Vector2.ZERO
		if combatiente.size.x > 0.0 and combatiente.size.y > 0.0:
			arrastre = Vector2(
				velocidad.x / combatiente.size.x, velocidad.y / combatiente.size.y
			) * DESENFOQUE_POR_VELOCIDAD
		arrastre = arrastre.limit_length(DESENFOQUE_MAXIMO)

		material.set_shader_parameter("desplazamiento", arrastre)

func _secuencia_ataque_heroe() -> void:
	var destino := Vector2(
		enemigo_posicion_original.x - heroe.size.x * 0.6, heroe_posicion_original.y
	)

	_entrar_en_plano(true)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(heroe, "position", destino, DURACION_EMBESTIDA)
	await tween.finished

	heroe.texture = HEROE_ATAQUE
	enemigo.texture = ENEMIGO_HERIDO
	await get_tree().create_timer(DURACION_IMPACTO).timeout

	# Los sprites vuelven a reposo antes de emprender el regreso: el
	# golpe ya ocurrio, y retroceder con la pose de ataque se lee como
	# si el personaje caminara de espaldas golpeando.
	heroe.texture = HEROE_IDLE
	enemigo.texture = ENEMIGO_IDLE
	_salir_de_plano()

	var tween_vuelta := create_tween()
	tween_vuelta.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween_vuelta.tween_property(heroe, "position", heroe_posicion_original, DURACION_EMBESTIDA)
	await tween_vuelta.finished


func _secuencia_ataque_enemigo() -> void:
	var destino := Vector2(
		heroe_posicion_original.x + heroe.size.x * 0.6, enemigo_posicion_original.y
	)

	_entrar_en_plano(false)

	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(enemigo, "position", destino, DURACION_EMBESTIDA)
	await tween.finished

	enemigo.texture = ENEMIGO_ATAQUE
	heroe.texture = HEROE_HERIDO
	await get_tree().create_timer(DURACION_IMPACTO).timeout

	# Igual que en el ataque del heroe: reposo antes de retroceder.
	enemigo.texture = ENEMIGO_IDLE
	heroe.texture = HEROE_IDLE
	_salir_de_plano()

	var tween_vuelta := create_tween()
	tween_vuelta.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween_vuelta.tween_property(enemigo, "position", enemigo_posicion_original, DURACION_EMBESTIDA)
	await tween_vuelta.finished


func _pintar_boton(indice: int, color: Color) -> void:
	if indice < 0:
		return
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = color
	estilo.border_width_left = 3
	estilo.border_width_top = 3
	estilo.border_width_right = 3
	estilo.border_width_bottom = 3
	estilo.border_color = color.lightened(0.2)
	botones[indice].add_theme_stylebox_override("disabled", estilo)


func _restaurar_botones() -> void:
	for boton in botones:
		boton.remove_theme_stylebox_override("disabled")
