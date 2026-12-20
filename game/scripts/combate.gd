extends Control

const Cuenta := preload("res://scripts/acceso.gd")
const Progreso := preload("res://scripts/checkpoint_cuenta.gd")
var _guardando_cuenta := false

func _con_cuenta() -> bool:
	return not Cuenta.token.is_empty() and Cuenta.origen == base_url

func _guardar_en_cuenta(datos: Dictionary) -> bool:
	if not Guardado.validar(datos):
		Progreso.error = "Checkpoint inválido. Se conserva el guardado anterior."
		return false
	_guardando_cuenta = true
	_guardado_listo = false
	_estado_guardado("Guardando en tu cuenta…")
	# Reiniciar puede haber interrumpido el envío del resultado anterior.
	if Progreso.revision == 0:
		await preload("res://scripts/resultados_perfil.gd").sincronizar(self)
	var ok := await Progreso.enviar(self, base_url, Cuenta.token, _sesion, datos)
	_guardando_cuenta = false
	return ok

@export var base_url: String = "http://127.0.0.1:8000"
@export var ruta_guardado: String = "user://checkpoint_v1.json"
@export var recuperar_checkpoint: bool = false
const ESPERA_HTTP := 8.0
const COLOR_CORRECTA := Color(0.2, 0.7, 0.3)
const COLOR_INCORRECTA := Color(0.75, 0.2, 0.2)
const SEGUNDOS_ANTES_DE_SIGUIENTE := 0.4
const PREGUNTA_SALIDA := 0.20
const PREGUNTA_ENTRADA := 0.28
const OPCION_ESCALON := 0.035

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
const Puntuacion := preload("res://scripts/puntuacion_partida.gd")
const Guardado := preload("res://scripts/guardado_checkpoint.gd")
const Tienda := preload("res://scripts/tienda_partida.gd")
var tienda := Tienda.new()

## Escena de combate: pide una pregunta al backend, la muestra con sus
## 4 opciones, y al responder valida contra el backend mostrando un
## destello de acierto o la fractura del marco al fallar.
##
## Sobre esa base implementa la progresion descrita en el documento de
## reglas: puntaje, corazones, cronometro de 150 s con penalizacion por
## lentitud, bloques de 5 preguntas por dificultad y bonus. Al resolver
## las 5 preguntas de un bloque se sube de dificultad, con sus aciertos y fallos.
## Si los corazones llegan a 0 la partida termina.
##
## La referencia del prototipo se puede ocultar con la tecla R mientras
## se ajusta el layout.

@onready var referencia: TextureRect = $ReferenciaPrototipo
@onready var enunciado_marco: Panel = $Enunciado
@onready var ambiente: Control = $FondoCombate/Ambiente
@onready var enunciado_label: Label = $Enunciado/Texto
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
@onready var indicador_saldo: HBoxContainer = $CapaVida/SaldoCompra
@onready var saldo_label: Label = $CapaVida/SaldoCompra/Cantidad
@onready var variacion_saldo: Label = $CapaVida/VariacionSaldo
@onready var recuperacion: Panel = $Recuperacion
@onready var mensaje_recuperacion: Label = $Recuperacion/Mensaje
@onready var checkpoint: Panel = $Checkpoint
@onready var titulo_checkpoint: Label = $Checkpoint/Ventana/Contenido/Titulo
@onready var destino_checkpoint: Label = $Checkpoint/Ventana/Contenido/Destino
@onready var continuar_checkpoint: Button = $Checkpoint/Ventana/Contenido/Acciones/Continuar
@onready var menu_checkpoint: Button = $Checkpoint/Ventana/Contenido/Acciones/Menu
@onready var vista_tienda: ScrollContainer = $Checkpoint/Ventana/Contenido/Tienda
@onready var barra_comodines: HBoxContainer = $CapaVida/Comodines
@onready var estado_comodin: Label = $CapaVida/EstadoComodin
@onready var tutor_panel: CanvasLayer = $Tutor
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
var economia := Puntuacion.new()
var puntaje: float:
	get:
		return economia.puntaje
var saldo_compra: int:
	get:
		return economia.saldo_compra
## Vida en cuadrados: tres piezas por corazon, nueve al iniciar.
var unidades_vida: int = 0
var aciertos_en_bloque: int = 0
var fallos_en_bloque: int = 0
var fallos_totales: int = 0
var lentas_totales: int = 0
var partida_terminada: bool = false
## Preguntas ya resueltas en toda la partida.
var respondidas_totales: int = 0
## Resultado de la pregunta en curso, para pintar su punto al avanzar.
var ultimo_acierto: bool = false

var _tipo_peticion: String = ""
var _accion_reintento: String = ""
var _resolucion_iniciada: bool = false
var _errores_carga: int = 0
var _generacion_carga: int = 0
var _repitiendo_banco: bool = false
var _bloque_pendiente: bool = false
var _checkpoint_activo: bool = false
var _transicion_bloque: bool = false
var _guardado_listo: bool = false
var _saliendo_escena: bool = false
var _compra_pendiente: Dictionary = {}
var _compras_habilitadas_desde: int = 0
var _sesion: String = Crypto.new().generate_random_bytes(16).hex_encode()
var _bloques_completados: Array[String] = []
var _cola_monedas: Array[int] = []
var _aviso_monedas_activo: bool = false
var _tween_pregunta: Tween
var _transicion_pregunta := false

# Cronometro de la pregunta en curso
var tiempo_restante: float = 0.0
var cronometro_activo: bool = false
var _congelacion_restante: float = 0.0
var _mitad_aplicada: bool = false
var _opciones_eliminadas: Array[int] = []
var _generacion_turno: int = 0
var _peticion_mitad: HTTPRequest
var _peticion_cambio: HTTPRequest
var _escudo_activo: bool = false
var _doble_activo: bool = false
var _escudo_absorbio_turno: bool = false
var _tutor_disponible: bool = false
var _estado_tutor_en_curso: bool = false
var _http_tutor: HTTPRequest
var _tutor_modo: String = ""
var _pista_tutor_texto: String = ""
var _pista_tutor_origen: String = ""
var _pregunta_snapshot: Dictionary = {}
var _historial: Array[Dictionary] = []
var _comodines_turno: Array[String] = []
var _descartadas_turno: Array[Dictionary] = []
var _desenlace: String = ""
var vista_resultados: Control


func _ready() -> void:
	if get_tree().current_scene == self and not _con_cuenta():
		hide()
		_volver_al_menu.call_deferred()
		return
	_preparar_botones_tienda()
	saldo_label.add_theme_font_override("font",get_theme_font("font","Button"))
	# El contenido de la escena sirve de referencia en el editor, no de
	# pregunta inicial. No debe dibujarse mientras llega la respuesta HTTP.
	enunciado_marco.modulate.a = 0.0
	respuestas_grid.modulate.a = 0.0
	enunciado_label.text = ""
	for boton in botones:
		boton.text = ""
		boton.disabled = true
	reglas = Reglas.new()
	add_child(reglas)
	economia.cambiada.connect(_refrescar_puntos)
	economia.movimiento_aplicado.connect(_mostrar_variacion_monedas)
	unidades_vida = reglas.unidades_iniciales()
	heroe_posicion_original = heroe.position
	enemigo_posicion_original = enemigo.position
	for combatiente in [heroe, enemigo]:
		var material := ShaderMaterial.new()
		material.shader = SHADER_DESENFOQUE
		combatiente.material = material
		_posicion_previa[combatiente] = combatiente.position
	http_request.timeout = ESPERA_HTTP
	http_request.request_completed.connect(_on_request_completed)
	$Recuperacion/Reintentar.pressed.connect(_reintentar)
	$Recuperacion/Menu.pressed.connect(_volver_al_menu)
	$PantallaFin/Menu.pressed.connect(_volver_al_menu)
	$PantallaFin/Reiniciar.pressed.connect(_reiniciar_partida)
	menu_checkpoint.pressed.connect(_salir_checkpoint)
	continuar_checkpoint.pressed.connect(_continuar_checkpoint)
	$Checkpoint/Ventana/Contenido/Finalizar.pressed.connect(_finalizar_sin_master)
	$Checkpoint/Ventana/Contenido/ReintentarGuardado.pressed.connect(_guardar_checkpoint)
	vista_tienda.compra_solicitada.connect(_comprar_comodin)
	barra_comodines.uso_solicitado.connect(_usar_comodin)
	tutor_panel.cerrado.connect(_cerrar_tutor)
	tutor_panel.reintentar.connect(_reintentar_tutor)
	$PantallaFin/Tutor.pressed.connect(_abrir_resumen_tutor)
	_cargar_estado_tutor()
	for i in botones.size():
		botones[i].pressed.connect(_on_respuesta_pressed.bind(i))
		botones[i].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	indicador_corazones.configurar(
		int(reglas.CORAZONES_INICIALES), unidades_vida
	)
	indicador_progreso.configurar(
		reglas.ORDEN_DIFICULTADES, reglas.PREGUNTAS_POR_BLOQUE
	)
	_refrescar_hud()
	if recuperar_checkpoint and not _recuperar_checkpoint():
		return
	_cargar_temas_y_empezar()


func _process(delta: float) -> void:
	_actualizar_desenfoque(delta)

	if not cronometro_activo or _checkpoint_activo or _transicion_bloque:
		return
	_avanzar_reloj(delta)


func _avanzar_reloj(delta: float) -> void:
	if not cronometro_activo or _checkpoint_activo or _transicion_bloque:
		return
	var congelados := minf(delta,_congelacion_restante)
	_congelacion_restante = maxf(_congelacion_restante - congelados,0)
	tiempo_restante = maxf(tiempo_restante - (delta-congelados), 0.0)
	_refrescar_comodines()
	_refrescar_cronometro()
	if tiempo_restante <= 0.0:
		cronometro_activo = false
		_on_tiempo_agotado()


func _unhandled_input(event: InputEvent) -> void:
	if tutor_panel.abierto():return
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		referencia.visible = not referencia.visible


# --- HUD -------------------------------------------------------------

func _refrescar_hud() -> void:
	ambiente.establecer_dificultad(dificultad_actual)
	indicador_corazones.actualizar(unidades_vida)
	_refrescar_puntos()
	_refrescar_cronometro()
	_refrescar_comodines()


func _puede_usar_comodin() -> bool:
	return cronometro_activo and tiempo_restante>0 and pregunta_actual_id>0 and not peticion_en_curso and not _resolucion_iniciada and not recuperacion.visible and not _checkpoint_activo and not _transicion_bloque and not partida_terminada and not _saliendo_escena and not is_instance_valid(_peticion_mitad) and not is_instance_valid(_peticion_cambio) and not tutor_panel.abierto()


func _refrescar_comodines() -> void:
	barra_comodines.actualizar(tienda.inventario,_puede_usar_comodin(),_mitad_aplicada,_congelacion_restante>0,_escudo_activo,_doble_activo,_tutor_disponible,not _pista_tutor_texto.is_empty())
	if _checkpoint_activo:barra_comodines.hide()
	var pendientes: Array[String] = []
	if _escudo_activo:
		pendientes.append("Escudo activo")
	if _doble_activo:
		pendientes.append("Doble puntos activo")
	var lineas: Array[String] = []
	if not pendientes.is_empty():
		lineas.append(" · ".join(pendientes))
	if is_instance_valid(_peticion_cambio):
		lineas.append("Cambiando pregunta…")
	elif is_instance_valid(_peticion_mitad):
		lineas.append("Consultando 50/50…")
	elif _congelacion_restante>0:
		lineas.append("Tiempo congelado · %d s" % ceili(_congelacion_restante))
	estado_comodin.text = "\n".join(lineas)


func _usar_comodin(id: String) -> void:
	if id=="tutor" and _puede_usar_comodin() and not _pista_tutor_texto.is_empty():
		_abrir_pista_tutor()
		return
	if not _puede_usar_comodin() or not tienda.inventario.has(id) or tienda.inventario[id].disponibles<=0:
		return
	match id:
		"congelar":
			if _congelacion_restante>0 or not tienda.consumir(id):
				return
			_congelacion_restante = 30.0
			_registrar_uso("congelar")
			_refrescar_comodines()
		"mitad":
			if _mitad_aplicada:
				return
			_solicitar_mitad()
		"escudo":
			if _escudo_activo or not tienda.consumir(id):
				return
			_escudo_activo = true
			_registrar_uso("escudo")
			_refrescar_comodines()
		"doble":
			if _doble_activo or not tienda.consumir(id):
				return
			_doble_activo = true
			_registrar_uso("doble")
			_refrescar_comodines()
		"cambiar":
			_solicitar_cambio()
		"tutor":
			if _tutor_disponible:
				_abrir_pista_tutor()


func _solicitar_mitad() -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = ESPERA_HTTP
	_peticion_mitad = http
	cronometro_activo = false
	for boton in botones:
		boton.disabled = true
	http.request_completed.connect(_on_mitad_recibida.bind(http,_generacion_turno,pregunta_actual_id),CONNECT_ONE_SHOT)
	_refrescar_comodines()
	var url: String="%s/preguntas/%d/mitad" % [base_url,pregunta_actual_id]
	if _pregunta_snapshot.get("version","").length()==32:
		url+="?version="+_pregunta_snapshot.version
	if http.request(url) != OK:
		_on_mitad_recibida(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray(),http,_generacion_turno,pregunta_actual_id)


func _on_mitad_recibida(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray, http: HTTPRequest, generacion: int, pregunta: int) -> void:
	if is_instance_valid(http):
		http.queue_free()
	if http != _peticion_mitad or generacion != _generacion_turno or pregunta != pregunta_actual_id or partida_terminada or _saliendo_escena or _checkpoint_activo or _resolucion_iniciada:
		return
	_peticion_mitad = null
	var lector := JSON.new()
	var datos: Variant = null
	if lector.parse(cuerpo.get_string_from_utf8()) == OK:
		datos = lector.data
	var valido := resultado==HTTPRequest.RESULT_SUCCESS and codigo==200 and _mitad_valida(datos,pregunta)
	if valido and tienda.consumir("mitad"):
		_registrar_uso("mitad")
		_mitad_aplicada = true
		for opcion in datos.opciones_eliminadas:
			var indice := OPCIONES.find(opcion)
			_opciones_eliminadas.append(indice)
			botones[indice].modulate = Color(0.65,0.73,0.73,0.28)
	else:
		_mostrar_aviso("No se pudo usar 50/50. Inténtalo de nuevo.",Color("df9aa7"))
	for i in botones.size():
		botones[i].disabled = i in _opciones_eliminadas
	cronometro_activo = true
	_refrescar_comodines()


func _mitad_valida(datos: Variant, pregunta: int) -> bool:
	if not datos is Dictionary or not Guardado.entero(datos.get("id"),pregunta,pregunta):
		return false
	var eliminadas: Variant = datos.get("opciones_eliminadas")
	return eliminadas is Array and eliminadas.size()==2 and eliminadas[0] in OPCIONES and eliminadas[1] in OPCIONES and eliminadas[0]!=eliminadas[1]


func _solicitar_cambio() -> void:
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = ESPERA_HTTP
	_peticion_cambio = http
	cronometro_activo = false
	for boton in botones:
		boton.disabled = true
	var excluidas: Array = ya_usadas_por_combo.get(_clave_combo(),[]).duplicate()
	if not pregunta_actual_id in excluidas:
		excluidas.append(pregunta_actual_id)
	var url := "%s/preguntas/aleatoria/%s/%s?ya_usadas=%s" % [base_url,dificultad_actual,tema_actual.uri_encode(),",".join(excluidas.map(func(id):return str(id)))]
	http.request_completed.connect(_on_cambio_recibido.bind(http,_generacion_turno,pregunta_actual_id),CONNECT_ONE_SHOT)
	_refrescar_comodines()
	if http.request(url)!=OK:
		_on_cambio_recibido(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray(),http,_generacion_turno,pregunta_actual_id)


func _on_cambio_recibido(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray, http: HTTPRequest, generacion: int, pregunta: int) -> void:
	if is_instance_valid(http):
		http.queue_free()
	if http != _peticion_cambio or generacion != _generacion_turno or pregunta != pregunta_actual_id or partida_terminada or _saliendo_escena or _checkpoint_activo or _resolucion_iniciada:
		return
	_peticion_cambio = null
	var lector := JSON.new()
	var datos: Variant = null
	if lector.parse(cuerpo.get_string_from_utf8())==OK:
		datos = lector.data
	var valido := resultado==HTTPRequest.RESULT_SUCCESS and codigo==200 and _pregunta_valida(datos)
	if valido:
		valido = int(datos.id)!=pregunta and not int(datos.id) in ya_usadas_por_combo.get(_clave_combo(),[])
	if valido and tienda.consumir("cambiar"):
		_marcar_pregunta_usada()
		peticion_en_curso = true
		var descartadas:=_descartadas_turno.duplicate(true)
		if not _pregunta_snapshot.is_empty():
			descartadas.append(_pregunta_snapshot.duplicate(true))
		var usos:=_comodines_turno.duplicate()
		usos.append("cambiar")
		_mostrar_pregunta_animada(datos,tiempo_restante,descartadas,usos)
	else:
		for i in botones.size():
			botones[i].disabled = i in _opciones_eliminadas
		cronometro_activo = true
		_mostrar_aviso("No hay otra pregunta disponible. Conservas el comodín." if codigo==404 else "No se pudo cambiar la pregunta. Inténtalo de nuevo.",Color("df9aa7"))
		_refrescar_comodines()


func _limpiar_comodines_turno(reiniciar_persistentes: bool = false) -> void:
	if _tutor_modo=="pista" or reiniciar_persistentes:
		_cancelar_peticion_tutor()
		tutor_panel.ocultar()
		_tutor_modo=""
	_generacion_turno += 1
	if is_instance_valid(_peticion_mitad):
		_peticion_mitad.cancel_request()
		_peticion_mitad.queue_free()
	_peticion_mitad = null
	if is_instance_valid(_peticion_cambio):
		_peticion_cambio.cancel_request()
		_peticion_cambio.queue_free()
	_peticion_cambio = null
	_congelacion_restante = 0
	_mitad_aplicada = false
	_opciones_eliminadas.clear()
	_pista_tutor_texto=""
	_pista_tutor_origen=""
	_comodines_turno.clear()
	_descartadas_turno.clear()
	_escudo_absorbio_turno = false
	if reiniciar_persistentes:
		_escudo_activo = false
		_doble_activo = false
	for boton in botones:
		boton.modulate = Color.WHITE
	_refrescar_comodines()


func _registrar_uso(id: String) -> void:
	if not id in _comodines_turno:
		_comodines_turno.append(id)


func _registrar_historial(motivo: String) -> void:
	if _pregunta_snapshot.get("version","").length()!=32:
		return
	_historial.append({"orden":respondidas_totales,"pregunta":_pregunta_snapshot.duplicate(true),
		"rapida": tiempo_restante >= reglas.umbral_segundos(),
		"seleccion":OPCIONES[indice_elegido_actual] if indice_elegido_actual>=0 else "",
		"motivo":motivo,"tiempo":snappedf(clampf(reglas.LIMITE_TIEMPO-tiempo_restante,0,150),0.001),
		"comodines":_comodines_turno.duplicate(),"descartadas":_descartadas_turno.duplicate(true)})


func _cargar_estado_tutor() -> void:
	if _estado_tutor_en_curso:
		return
	_estado_tutor_en_curso=true
	var http:=HTTPRequest.new()
	add_child(http)
	http.timeout=ESPERA_HTTP
	http.request_completed.connect(func(resultado,codigo,_cabeceras,cuerpo):
		http.queue_free()
		_estado_tutor_en_curso=false
		var json:=JSON.new()
		_tutor_disponible=false
		if resultado==HTTPRequest.RESULT_SUCCESS and codigo==200 and json.parse(cuerpo.get_string_from_utf8())==OK:
			if json.data is Dictionary and json.data.get("disponible") is bool:
				_tutor_disponible=json.data.disponible
		_refrescar_comodines()
		_refrescar_tienda()
	,CONNECT_ONE_SHOT)
	if http.request(base_url+"/tutor/estado")!=OK:
		http.queue_free()
		_estado_tutor_en_curso=false


func _abrir_pista_tutor() -> void:
	_tutor_modo="pista"
	cronometro_activo=false
	_refrescar_comodines()
	if not _pista_tutor_texto.is_empty():
		tutor_panel.mostrar("Pista del tutor",_pista_tutor_texto,_pista_tutor_origen,false,true)
	else:
		_solicitar_tutor()


func _abrir_resumen_tutor() -> void:
	if not partida_terminada:
		return
	_tutor_modo="resumen"
	_solicitar_tutor()


func _resumen_factual() -> String:
	return "Aciertos: %d · Intentos perdidos: %d\nDetalle disponible: %d de %d turnos." % [respondidas_totales-fallos_totales,fallos_totales,_historial.size(),respondidas_totales]


func _solicitar_tutor() -> void:
	if is_instance_valid(_http_tutor):
		return
	var es_pista:=_tutor_modo=="pista"
	var payload: Dictionary
	if es_pista:
		var version: String=_pregunta_snapshot.get("version","")
		if version.length()!=32:
			tutor_panel.mostrar("Pista del tutor","No está disponible la versión original de esta pregunta. Conservas el comodín.","",false,true)
			return
		payload={"sesion":_sesion,"turno":respondidas_totales+1,"version":version}
	else:
		var turnos: Array[Dictionary]=[]
		for turno in _historial:
			var descartadas: Array[String]=[]
			for pregunta in turno.descartadas:
				if pregunta.get("version","").length()==32:
					descartadas.append(pregunta.version)
			turnos.append({"orden":turno.orden,"version":turno.pregunta.version,"seleccion":turno.seleccion,"motivo":turno.motivo,"tiempo":turno.tiempo,"comodines":turno.comodines,"descartadas":descartadas})
		if turnos.is_empty():
			tutor_panel.mostrar("Devolución del tutor",_resumen_factual()+"\n\nEsta partida no conserva el detalle de las preguntas necesario para el análisis de IA. Las partidas nuevas sí lo registran.","Resultado de la partida",false,false)
			return
		payload={"sesion":_sesion,"desenlace":_desenlace,"total_turnos":respondidas_totales,"turnos":turnos}
	tutor_panel.mostrar("Pista del tutor" if es_pista else "El tutor dice","El tutor está preparando tu orientación…" if es_pista else _resumen_factual()+"\n\nEl tutor está revisando tu recorrido…","" if es_pista else "Resultado conservado",false,es_pista,true)
	var http:=HTTPRequest.new()
	add_child(http)
	http.timeout=55
	_http_tutor=http
	http.request_completed.connect(_on_tutor_recibido.bind(http,_tutor_modo,_generacion_turno,pregunta_actual_id),CONNECT_ONE_SHOT)
	if http.request(base_url+("/tutor/pista" if es_pista else "/tutor/resumen"),["Content-Type: application/json"],HTTPClient.METHOD_POST,JSON.stringify(payload))!=OK:
		_on_tutor_recibido(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray(),http,_tutor_modo,_generacion_turno,pregunta_actual_id)


func _on_tutor_recibido(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray, http: HTTPRequest, modo: String, generacion: int, pregunta: int) -> void:
	if is_instance_valid(http):
		http.queue_free()
	if http!=_http_tutor or modo!=_tutor_modo or not tutor_panel.abierto() or _saliendo_escena:
		return
	_http_tutor=null
	var es_pista:=modo=="pista"
	if es_pista and (generacion!=_generacion_turno or pregunta!=pregunta_actual_id or partida_terminada):
		return
	var json:=JSON.new()
	var datos: Variant=null
	if json.parse(cuerpo.get_string_from_utf8())==OK:
		datos=json.data
	var valido:=resultado==HTTPRequest.RESULT_SUCCESS and codigo==200 and datos is Dictionary
	if valido:
		valido=datos.get("sesion")==_sesion and datos.get("texto") is String and not datos.texto.strip_edges().is_empty() and datos.texto.length()<=25000 and datos.get("origen") in ["gemini","simulado"]
	if valido and es_pista:
		valido=datos.get("version")==_pregunta_snapshot.get("version") and datos.get("turno")==respondidas_totales+1
	if not valido:
		var detalle: String="El tutor no está disponible. Puedes reintentar sin perder el resultado." if not es_pista else "No se pudo obtener la pista. Conservas el comodín."
		if datos is Dictionary and datos.get("detail") is String:
			detalle+="\n"+datos.detail.left(500)
		tutor_panel.mostrar("Pista del tutor" if es_pista else "Devolución del tutor",detalle if es_pista else _resumen_factual()+"\n\n"+detalle,"",true,es_pista)
		return
	var origen: String="Gemini · Orientación generada con IA" if datos.origen=="gemini" else "Prueba simulada · sin consulta a Gemini"
	if es_pista:
		if not tienda.consumir("tutor"):
			return
		_registrar_uso("tutor")
		_pista_tutor_texto=datos.texto
		_pista_tutor_origen=origen
		tutor_panel.mostrar("Pista del tutor",datos.texto,origen,false,true)
		_refrescar_comodines()
	else:
		tutor_panel.mostrar("El tutor dice",datos.texto,origen+(" · Historial parcial" if datos.get("parcial",false) else ""),false,false)


func _cancelar_peticion_tutor() -> void:
	if is_instance_valid(_http_tutor):
		_http_tutor.cancel_request()
		_http_tutor.queue_free()
	_http_tutor=null


func _cerrar_tutor() -> void:
	_cancelar_peticion_tutor()
	var es_pista:=_tutor_modo=="pista"
	_tutor_modo=""
	if es_pista and not partida_terminada and not _checkpoint_activo and not _resolucion_iniciada:
		cronometro_activo=true
	_refrescar_comodines()
	if es_pista and not barra_comodines.cantidades.tutor.pieza.disabled:
		barra_comodines.cantidades.tutor.pieza.grab_focus()
	elif partida_terminada:
		if is_instance_valid(vista_resultados):vista_resultados.boton_tutor.grab_focus()


func _reintentar_tutor() -> void:
	if _tutor_modo in ["pista","resumen"]:
		_solicitar_tutor()


func _refrescar_puntos() -> void:
	saldo_label.text = str(saldo_compra)


func _mostrar_variacion_monedas(movimiento: Dictionary) -> void:
	var cambio: int = movimiento["delta_saldo_monedas"]
	# Al estar en cero se sigue indicando la penalizacion del fallo,
	# aunque el saldo se mantenga en cero y no se genere deuda.
	if cambio == 0 and str(movimiento["motivo"]).begins_with("fallo_"):
		cambio = movimiento["cambio_monedas"]
	if cambio == 0:
		return
	_cola_monedas.append(cambio)
	if not _aviso_monedas_activo:
		_animar_siguiente_movimiento()


func _animar_siguiente_movimiento() -> void:
	if _cola_monedas.is_empty():
		_aviso_monedas_activo = false
		variacion_saldo.text = ""
		variacion_saldo.modulate.a = 0.0
		return
	_aviso_monedas_activo = true
	var cambio: int = _cola_monedas.pop_front()
	variacion_saldo.text = ("+" if cambio > 0 else "−") + str(absi(cambio))
	variacion_saldo.add_theme_color_override("font_color",
		Color("#A8D8C8") if cambio > 0 else Color("#DF9AA7"))
	variacion_saldo.position = saldo_label.position + indicador_saldo.position + Vector2(0, -44)
	variacion_saldo.modulate.a = 0.0
	var inicio_y := variacion_saldo.position.y
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(variacion_saldo, "modulate:a", 1.0, 0.16)
	tween.parallel().tween_property(variacion_saldo, "position:y", inicio_y - 12.0, 0.16)
	tween.tween_interval(0.38)
	tween.tween_property(variacion_saldo, "modulate:a", 0.0, 0.48)
	tween.parallel().tween_property(variacion_saldo, "position:y", inicio_y - 44.0, 0.48)
	tween.tween_callback(_animar_siguiente_movimiento)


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


# --- Carga inicial y recuperacion ------------------------------------

func _cargar_temas_y_empezar() -> void:
	if peticion_en_curso or partida_terminada:
		return
	peticion_en_curso = true
	cronometro_activo = false
	dificultades_consultadas = 0
	_errores_carga = 0
	_generacion_carga += 1
	temas_por_dificultad.clear()
	for boton in botones:
		boton.disabled = true
	for dificultad in reglas.ORDEN_DIFICULTADES:
		var http := HTTPRequest.new()
		http.timeout = ESPERA_HTTP
		add_child(http)
		http.request_completed.connect(
			_on_temas_recibidos.bind(dificultad, http, _generacion_carga), CONNECT_ONE_SHOT
		)
		var error := http.request("%s/preguntas/temas/%s" % [base_url, dificultad])
		if error != OK:
			_on_temas_recibidos(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray(), dificultad, http, _generacion_carga)


func _on_temas_recibidos(
	result: int, response_code: int, _headers: PackedStringArray,
	body: PackedByteArray, dificultad: String, http: HTTPRequest, generacion: int
) -> void:
	http.queue_free()
	if generacion != _generacion_carga:
		return
	dificultades_consultadas += 1
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var lector := JSON.new()
		var temas: Variant = null
		if lector.parse(body.get_string_from_utf8()) == OK:
			temas = lector.data
		var validos := temas is Array
		if validos:
			for tema in temas:
				if not tema is String or tema.strip_edges().is_empty():
					validos = false
		if validos:
			if not temas.is_empty():
				temas_por_dificultad[dificultad] = temas
		else:
			_errores_carga += 1
	else:
		_errores_carga += 1
	if dificultades_consultadas != reglas.ORDEN_DIFICULTADES.size():
		return
	peticion_en_curso = false
	if _errores_carga > 0:
		_mostrar_error("No se pudo consultar el banco de preguntas. Verifica la conexión con el servidor y reintenta.", "temas")
		return
	# Los tres bloques normales son obligatorios; Master es opcional.
	var faltantes: Array[String] = []
	for requerida in reglas.ORDEN_DIFICULTADES.slice(0, 3):
		if not temas_por_dificultad.has(requerida):
			faltantes.append(reglas.etiqueta(requerida))
	if not faltantes.is_empty():
		_mostrar_error("Faltan preguntas para completar la aventura: %s." % ", ".join(faltantes), "temas")
		return
	if _bloque_pendiente:
		await _completar_bloque()
	if partida_terminada or recuperacion.visible or _checkpoint_activo:
		return
	_elegir_siguiente_combo()
	pedir_pregunta()


func _mostrar_error(mensaje: String, accion: String) -> void:
	peticion_en_curso = false
	_tipo_peticion = ""
	cronometro_activo = false
	_accion_reintento = accion
	for boton in botones:
		boton.disabled = true
	checkpoint.hide()
	mensaje_recuperacion.text = mensaje
	recuperacion.show()
	_refrescar_comodines()
	$Recuperacion/Reintentar.grab_focus()


func _reintentar() -> void:
	if peticion_en_curso or partida_terminada or _accion_reintento.is_empty():
		return
	var accion := _accion_reintento
	_accion_reintento = ""
	recuperacion.hide()
	match accion:
		"temas":
			_cargar_temas_y_empezar()
		"respuesta":
			_enviar_respuesta()
		"pregunta":
			_temas_sin_preguntas.clear()
			_repitiendo_banco = false
			pedir_pregunta()
		"guardado":
			if _recuperar_checkpoint():
				_cargar_temas_y_empezar()
		"cierre_derrota":
			_game_over()
		"cierre_victoria":
			_victoria()
		"cierre_finalizar":
			_finalizar_sin_master()


func _volver_al_menu() -> void:
	if _saliendo_escena:
		return
	_saliendo_escena = true
	_limpiar_comodines_turno(true)
	http_request.cancel_request()
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	menu.ruta_guardado = ruta_guardado
	menu.base_url = base_url
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	queue_free()


func _reiniciar_partida() -> void:
	if not partida_terminada or _saliendo_escena:
		return
	if not _con_cuenta():
		_volver_al_menu()
		return
	_saliendo_escena = true
	var consulta := HTTPRequest.new()
	consulta.timeout = 8
	consulta.max_redirects = 0
	add_child(consulta)
	var valida := false
	if consulta.request(base_url + "/acceso/sesion", ["Authorization: Bearer " + Cuenta.token]) == OK:
		var respuesta: Array = await consulta.request_completed
		valida = respuesta[0] == HTTPRequest.RESULT_SUCCESS and respuesta[1] == 200
	consulta.queue_free()
	if not valida or not _con_cuenta():
		_saliendo_escena = false
		_volver_al_menu()
		return
	var siguiente: Control = load("res://scenes/combate.tscn").instantiate()
	siguiente.base_url = base_url
	siguiente.ruta_guardado = ruta_guardado
	get_tree().root.add_child(siguiente)
	get_tree().current_scene = siguiente
	queue_free()


func _elegir_siguiente_combo() -> void:
	var temas: Array = temas_por_dificultad.get(dificultad_actual, [])
	if not temas.is_empty():
		tema_actual = temas[randi() % temas.size()]


func _clave_combo() -> String:
	return "%s|%s" % [dificultad_actual, tema_actual]


# --- Peticiones ------------------------------------------------------

func pedir_pregunta() -> void:
	if peticion_en_curso or partida_terminada or _checkpoint_activo or _transicion_bloque:
		return
	if tema_actual.is_empty():
		_mostrar_error("No hay temas disponibles para este bloque.", "temas")
		return
	peticion_en_curso = true
	cronometro_activo = false
	_tipo_peticion = "pregunta"
	for boton in botones:
		boton.disabled = true
	var usadas: Array = ya_usadas_por_combo.get(_clave_combo(), [])
	var url := "%s/preguntas/aleatoria/%s/%s" % [base_url, dificultad_actual, tema_actual.uri_encode()]
	if not usadas.is_empty():
		url += "?ya_usadas=%s" % ",".join(usadas.map(func(id): return str(id)))
	if http_request.request(url) != OK:
		_mostrar_error("No se pudo solicitar una pregunta. Reintenta la conexión.", "pregunta")


func _on_respuesta_pressed(indice: int) -> void:
	if peticion_en_curso or pregunta_actual_id == -1 or partida_terminada or _resolucion_iniciada or recuperacion.visible or _checkpoint_activo or _transicion_bloque:
		return
	if indice < 0 or indice >= OPCIONES.size():
		return
	if is_instance_valid(_peticion_mitad) or is_instance_valid(_peticion_cambio) or tutor_panel.abierto() or indice in _opciones_eliminadas:
		return
	indice_elegido_actual = indice
	_enviar_respuesta()


func _enviar_respuesta() -> void:
	_congelacion_restante = 0
	cronometro_activo = false
	peticion_en_curso = true
	_tipo_peticion = "respuesta"
	for boton in botones:
		boton.disabled = true
	_refrescar_comodines()
	var url := "%s/preguntas/%d/responder" % [base_url, pregunta_actual_id]
	var intento: Dictionary={"opcion": OPCIONES[indice_elegido_actual]}
	if _pregunta_snapshot.get("version","").length()==32:
		intento.version=_pregunta_snapshot.version
	var cuerpo := JSON.stringify(intento)
	if http_request.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, cuerpo) != OK:
		_mostrar_error("No se pudo comprobar tu respuesta. Se conserva tu elección para reintentar.", "respuesta")


func _on_request_completed(
	result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray
) -> void:
	if partida_terminada or _tipo_peticion.is_empty():
		return
	var tipo := _tipo_peticion
	if result != HTTPRequest.RESULT_SUCCESS:
		_mostrar_error("No se pudo conectar con el servidor. Tu progreso se conserva en esta partida; puedes reintentar.", tipo)
		return
	if response_code == 404 and tipo == "pregunta":
		peticion_en_curso = false
		_tipo_peticion = ""
		_reintentar_con_otro_tema()
		return
	if response_code == 404:
		_mostrar_error("Esta pregunta ya no está disponible. Reintenta para cargar otra sin penalización.", "pregunta")
		return
	if response_code != 200:
		_mostrar_error("El servidor no pudo completar la solicitud. Puedes reintentar.", tipo)
		return
	var lector := JSON.new()
	var json: Variant = null
	if lector.parse(body.get_string_from_utf8()) == OK:
		json = lector.data
	if tipo == "pregunta" and _pregunta_valida(json):
		_tipo_peticion = ""
		_mostrar_pregunta_animada(json)
	elif tipo == "respuesta" and _resultado_valido(json):
		_tipo_peticion = ""
		peticion_en_curso = false
		_procesar_resultado(json)
	else:
		_mostrar_error("El servidor devolvió datos inválidos. Puedes reintentar sin perder vidas ni puntos.", tipo)


func _pregunta_valida(datos: Variant) -> bool:
	if not datos is Dictionary:
		return false
	if datos.has("version") and (not datos.version is String or datos.version.length()!=32):
		return false
	var id: Variant = datos.get("id")
	if not (id is int or id is float) or id <= 0 or float(id) != floorf(float(id)):
		return false
	if not datos.get("enunciado") is String or datos["enunciado"].strip_edges().is_empty():
		return false
	if datos.get("dificultad") != dificultad_actual or datos.get("tema") != tema_actual:
		return false
	if not datos.get("respuestas") is Dictionary:
		return false
	for opcion in OPCIONES:
		var texto: Variant = datos["respuestas"].get(opcion)
		if not texto is String or texto.strip_edges().is_empty():
			return false
	return true


func _resultado_valido(datos: Variant) -> bool:
	if not datos is Dictionary or not datos.get("correcta") is bool:
		return false
	return datos.get("opcion_correcta") in OPCIONES


func _reintentar_con_otro_tema() -> void:
	var temas: Array = temas_por_dificultad.get(dificultad_actual, [])
	_temas_sin_preguntas[_clave_combo()] = true
	for tema in temas:
		if not _temas_sin_preguntas.has("%s|%s" % [dificultad_actual, tema]):
			tema_actual = tema
			pedir_pregunta()
			return
	# Se permite una sola vuelta adicional sin exclusiones. Si el banco
	# fue vaciado durante la partida se ofrece recuperacion, no un bucle.
	if _repitiendo_banco or temas.is_empty():
		_mostrar_error("No quedan preguntas disponibles para este bloque. Revisa el banco y reintenta.", "pregunta")
		return
	_repitiendo_banco = true
	for tema in temas:
		ya_usadas_por_combo.erase("%s|%s" % [dificultad_actual, tema])
	_temas_sin_preguntas.clear()
	tema_actual = temas[0]
	pedir_pregunta()


func _mostrar_pregunta_animada(json: Dictionary, tiempo_conservado: float = -1.0, descartadas: Array = [], usos: Array = []) -> void:
	if is_instance_valid(_tween_pregunta):
		_tween_pregunta.kill()
	_transicion_pregunta = true
	peticion_en_curso = true
	cronometro_activo = false
	for boton in botones:
		boton.disabled = true
	_refrescar_comodines()
	var tween := create_tween()
	_tween_pregunta = tween
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if pregunta_actual_id>0:
		tween.tween_property(enunciado_marco, "modulate:a", 0.0, PREGUNTA_SALIDA)
		tween.parallel().tween_property(respuestas_grid, "modulate:a", 0.0, PREGUNTA_SALIDA)
	else:
		# La primera pregunta solo entra: no hay una anterior que retirar.
		enunciado_marco.modulate.a = 0.0
		respuestas_grid.modulate.a = 0.0
	tween.tween_callback(func():
		# Cambiar el contenido solo cuando ya desapareció la pregunta anterior.
		_restaurar_botones()
		_limpiar_comodines_turno()
		_pregunta_snapshot=json.duplicate(true)
		_descartadas_turno.assign(descartadas)
		_comodines_turno.assign(usos)
		_temas_sin_preguntas.clear()
		_repitiendo_banco = false
		pregunta_actual_id = int(json["id"])
		_resolucion_iniciada = false
		enunciado_label.text = json["enunciado"]
		enunciado_label.call("ajustar_texto")
		var largas := false
		for i in botones.size():
			botones[i].text = json["respuestas"][OPCIONES[i]]
			botones[i].modulate.a = 0.0
			largas = largas or botones[i].text.length() > 70
		respuestas_grid.offset_top = enunciado_marco.get_rect().end.y+30.0-size.y if largas else -326.0
		respuestas_grid.offset_bottom = -90.0 if largas else -126.0
		for boton in botones:
			boton.ajustar_texto.call_deferred()
		if tiempo_conservado>=0:
			tiempo_restante = tiempo_conservado
		else:
			tiempo_restante = reglas.LIMITE_TIEMPO
		respuestas_grid.modulate.a = 1.0
		_refrescar_hud()
	)
	tween.tween_property(enunciado_marco, "modulate:a", 1.0, PREGUNTA_ENTRADA).from(0.0)
	for i in botones.size():
		tween.parallel().tween_property(botones[i], "modulate:a", 1.0, PREGUNTA_ENTRADA).from(0.0).set_delay(OPCION_ESCALON*(i+1))
	tween.tween_callback(func():
		_transicion_pregunta = false
		if partida_terminada or _saliendo_escena or _checkpoint_activo or recuperacion.visible:
			return
		for boton in botones:
			boton.disabled = false
		peticion_en_curso = false
		cronometro_activo = true
		_refrescar_hud()
	)


# --- Cronometro y resultado ------------------------------------------

func _iniciar_cronometro() -> void:
	tiempo_restante = reglas.LIMITE_TIEMPO
	cronometro_activo = true
	_refrescar_cronometro()


func _marcar_pregunta_usada() -> void:
	var clave := _clave_combo()
	if not ya_usadas_por_combo.has(clave):
		ya_usadas_por_combo[clave] = []
	if not pregunta_actual_id in ya_usadas_por_combo[clave]:
		ya_usadas_por_combo[clave].append(pregunta_actual_id)


func _on_tiempo_agotado() -> void:
	if _congelacion_restante>0 or is_instance_valid(_peticion_mitad) or is_instance_valid(_peticion_cambio) or tutor_panel.abierto():
		return
	if partida_terminada or pregunta_actual_id == -1 or _resolucion_iniciada or peticion_en_curso or recuperacion.visible or _checkpoint_activo or _transicion_bloque:
		return
	_resolucion_iniciada = true
	cronometro_activo = false
	for boton in botones:
		boton.disabled = true
	indice_elegido_actual = -1
	_marcar_pregunta_usada()
	_mostrar_aviso("TIEMPO AGOTADO", Color(0.95, 0.45, 0.3))
	_registrar_fallo()
	await _secuencia_ataque_enemigo()
	_avanzar_tras_respuesta()


func _procesar_resultado(json: Dictionary) -> void:
	if _resolucion_iniciada or partida_terminada or _checkpoint_activo or _transicion_bloque:
		return
	_resolucion_iniciada = true
	var correcta: bool = json["correcta"]
	var indice_correcto := OPCIONES.find(json["opcion_correcta"])
	_marcar_pregunta_usada()
	if correcta:
		_pintar_boton(indice_elegido_actual, COLOR_CORRECTA)
		_registrar_acierto()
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
	var ganados := float(reglas.puntos_acierto(dificultad_actual))
	if _doble_activo:
		ganados *= 2.0
		_registrar_uso("doble")
	# El instante exacto de 75 s cuenta como rápido, según la regla del autor.
	if tiempo_restante >= reglas.umbral_segundos():
		ganados += reglas.BONUS_RAPIDA
	else:
		ganados -= reglas.PENALIZACION_LENTITUD
		lentas_totales += 1
	if not economia.acreditar("respuesta:%d" % (respondidas_totales + 1), ganados, "acierto_%s" % dificultad_actual):
		return
	_doble_activo = false
	aciertos_en_bloque += 1
	respondidas_totales += 1
	ultimo_acierto = true
	_registrar_historial("acierto")
	indicador_progreso.registrar(true)
	_refrescar_hud()


func _registrar_fallo() -> void:
	if not economia.penalizar("respuesta:%d" % (respondidas_totales + 1), reglas.puntos_fallo(dificultad_actual), "fallo_%s" % dificultad_actual):
		return
	_escudo_absorbio_turno = _escudo_activo
	if _escudo_activo:
		_registrar_uso("escudo")
		_escudo_activo = false
		_mostrar_aviso("ESCUDO · Daño bloqueado",Color("a8d8c8"))
	else:
		unidades_vida = maxi(unidades_vida - reglas.dano_unidades(dificultad_actual), 0)
	fallos_en_bloque += 1
	fallos_totales += 1
	respondidas_totales += 1
	ultimo_acierto = false
	_registrar_historial("tiempo" if indice_elegido_actual<0 else "error")
	indicador_progreso.registrar(false)
	_refrescar_hud()


func _avanzar_tras_respuesta() -> void:
	if partida_terminada or _checkpoint_activo or _transicion_bloque:
		return
	if unidades_vida <= 0:
		_game_over()
		return
	if aciertos_en_bloque + fallos_en_bloque >= reglas.PREGUNTAS_POR_BLOQUE:
		await _completar_bloque()
		return
	await get_tree().create_timer(SEGUNDOS_ANTES_DE_SIGUIENTE).timeout
	_elegir_siguiente_combo()
	pedir_pregunta()


func _completar_bloque() -> void:
	if partida_terminada or _checkpoint_activo or _transicion_bloque:
		return
	if aciertos_en_bloque + fallos_en_bloque < reglas.PREGUNTAS_POR_BLOQUE:
		return
	_transicion_bloque = true
	cronometro_activo = false
	for boton in botones:
		boton.disabled = true
	if not dificultad_actual in _bloques_completados:
		_bloques_completados.append(dificultad_actual)
		if fallos_en_bloque == 0:
			economia.acreditar("bono_bloque:%s" % dificultad_actual, reglas.BONUS_BLOQUE_SIN_ERRORES, "bloque_sin_fallos")
		_refrescar_hud()
		await _anunciar_bloque_completado()
	var siguiente := _siguiente_dificultad()
	_transicion_bloque = false
	_bloque_pendiente = false
	if siguiente.is_empty():
		_victoria()
		return
	_abrir_checkpoint(siguiente)


func _anunciar_bloque_completado() -> void:
	# El aviso pertenece al cierre del nivel, nunca al contenido de la tienda.
	var aviso := Label.new()
	aviso.name = "NivelCompletado"
	aviso.text = "%s completado" % {"facil":"Fácil","intermedio":"Media","dificil":"Difícil","master":"Master"}[dificultad_actual]
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	aviso.add_theme_font_size_override("font_size",86)
	aviso.add_theme_color_override("font_color",Color("e1f3eb"))
	aviso.add_theme_color_override("font_shadow_color",Color(0.15,0.23,0.25,0.6))
	aviso.add_theme_constant_override("shadow_offset_y",2)
	aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso.z_index = 120
	aviso.modulate.a = 0.0
	add_child(aviso)
	aviso.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var salida := create_tween().set_parallel()
	salida.tween_property(enunciado_marco,"modulate:a",0.0,0.22)
	salida.tween_property(respuestas_grid,"modulate:a",0.0,0.22)
	await salida.finished
	var fundido := create_tween()
	fundido.tween_property(aviso,"modulate:a",1.0,0.35)
	fundido.tween_interval(0.7)
	fundido.tween_property(aviso,"modulate:a",0.0,0.35)
	await fundido.finished
	aviso.queue_free()


func _preparar_botones_tienda() -> void:
	var marco:=preload("res://scripts/hud/marco_panel_tienda.gd")
	for boton in [continuar_checkpoint,menu_checkpoint,$Checkpoint/Ventana/Contenido/Finalizar]:
		var contorno:=marco.new()
		contorno.variante=1
		contorno.show_behind_parent=true
		boton.add_child(contorno)
		for estado in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
			boton.add_theme_color_override(estado,Color("313c3d"))

func _presentar_checkpoint(activo: bool) -> void:
	indicador_corazones.visible=not activo
	indicador_progreso.visible=not activo
	label_cronometro.visible=not activo
	$CapaVida/EstadoComodin.visible=not activo
	if activo:barra_comodines.hide()


func _abrir_checkpoint(siguiente: String) -> void:
	_cargar_estado_tutor()
	_checkpoint_activo = true
	cronometro_activo = false
	pregunta_actual_id = -1
	_resolucion_iniciada = true
	_limpiar_comodines_turno()
	for boton in botones:
		boton.disabled = true
	var nombres := {"facil": "Fácil", "intermedio": "Media", "dificil": "Difícil", "master": "Master"}
	titulo_checkpoint.text = "%s completado" % nombres[dificultad_actual]
	destino_checkpoint.text = "Siguiente desafío: %s" % nombres[siguiente]
	continuar_checkpoint.text = "Continuar"
	continuar_checkpoint.tooltip_text = "Continuar a %s" % nombres[siguiente]
	enunciado_marco.modulate.a = 0.0
	respuestas_grid.modulate.a = 0.0
	var elige_master := siguiente == "master"
	$Checkpoint/Ventana/Contenido/Finalizar.visible = elige_master
	$Checkpoint/Ventana/Contenido/Riesgo.visible = false
	if elige_master:
		destino_checkpoint.text = "Puedes cerrar tu aventura o aceptar el desafío Master."
		$Checkpoint/Ventana/Contenido/Riesgo.text = "Conservas %d de 9 cuadrados de vida.\nMaster: 16 puntos base por acierto; 6 cuadrados de daño por fallo." % unidades_vida
		continuar_checkpoint.tooltip_text = $Checkpoint/Ventana/Contenido/Riesgo.text
	checkpoint.modulate.a = 0.0
	checkpoint.show()
	_presentar_checkpoint(true)
	_guardar_checkpoint()
	continuar_checkpoint.grab_focus()
	create_tween().tween_property(checkpoint, "modulate:a", 1.0, 0.25)


func _salir_checkpoint() -> void:
	if _checkpoint_activo and _guardado_listo and not _guardando_cuenta and _compra_pendiente.is_empty() and not partida_terminada:
		_volver_al_menu()


func _continuar_checkpoint() -> void:
	if not _checkpoint_activo or not _guardado_listo or _transicion_bloque or peticion_en_curso or partida_terminada or recuperacion.visible:
		return
	var siguiente := _siguiente_dificultad()
	if siguiente.is_empty():
		return
	_checkpoint_activo = false
	checkpoint.hide()
	_presentar_checkpoint(false)
	if not temas_por_dificultad.has(siguiente) or temas_por_dificultad[siguiente].is_empty():
		if siguiente == "master":
			_abrir_checkpoint(siguiente)
			$Checkpoint/Ventana/Contenido/Riesgo.text = "No hay preguntas de Master disponibles. Puedes finalizar la aventura."
			return
		_bloque_pendiente = true
		_mostrar_error("Falta contenido para %s. No se omite este bloque ni se concede una victoria incompleta." % reglas.etiqueta(siguiente), "temas")
		return
	_bloque_pendiente = false
	dificultad_actual = siguiente
	aciertos_en_bloque = 0
	fallos_en_bloque = 0
	tema_actual = ""
	_temas_sin_preguntas.clear()
	_repitiendo_banco = false
	indicador_progreso.saltar_a_bloque(reglas.ORDEN_DIFICULTADES.find(siguiente))
	_refrescar_hud()
	_elegir_siguiente_combo()
	pedir_pregunta()


func _finalizar_sin_master() -> void:
	if not _checkpoint_activo or not _guardado_listo or not _compra_pendiente.is_empty() or dificultad_actual != "dificil" or partida_terminada:
		return
	if _bloques_completados.size() != 3:
		return
	if not _cerrar_partida("finalizar"):
		return
	_mostrar_pantalla_fin("VICTORIA", "Completaste Fácil, Media y Difícil", Color(0.55, 0.88, 0.62))


func _datos_checkpoint() -> Dictionary:
	var resultados: Array[bool] = []
	for i in respondidas_totales:
		resultados.append(indicador_progreso._resultados.get(i, false))
	return {
		"sesion": _sesion, "bloques": _bloques_completados.duplicate(),
		"dificultad": dificultad_actual, "vida": unidades_vida,
		"aciertos_bloque": aciertos_en_bloque, "fallos_bloque": fallos_en_bloque,
		"fallos": fallos_totales, "lentas": lentas_totales,
		"respondidas": respondidas_totales, "resultados": resultados,
		"usadas": ya_usadas_por_combo.duplicate(true), "economia": economia.exportar(),
		"inventario": tienda.exportar(),
		"efectos_pendientes": {"escudo":_escudo_activo,"doble":_doble_activo},
		"historial": _historial.duplicate(true),
	}


func _guardar_checkpoint() -> void:
	if _guardando_cuenta or not _checkpoint_activo or partida_terminada:
		return
	if _con_cuenta() and Progreso.requiere_menu:
		_volver_al_menu()
		return
	if not _compra_pendiente.is_empty():
		_confirmar_compra_pendiente()
		return
	var guardado := Guardado.new(ruta_guardado)
	if _con_cuenta():
		_guardado_listo = await _guardar_en_cuenta(_datos_checkpoint())
		guardado.error = Progreso.error
	else:
		_guardado_listo = guardado.guardar(_datos_checkpoint())
	_estado_guardado("Progreso guardado" if _guardado_listo else guardado.error)


func _estado_guardado(mensaje: String) -> void:
	var estado: Label = $Checkpoint/Ventana/Contenido/EstadoGuardado
	estado.visible = not _guardado_listo
	estado.text = mensaje
	estado.add_theme_color_override("font_color", Color("a8d8c8") if _guardado_listo else Color("df9aa7"))
	continuar_checkpoint.disabled = not _guardado_listo
	menu_checkpoint.disabled = not _guardado_listo
	menu_checkpoint.visible = not (_con_cuenta() and Progreso.requiere_menu)
	$Checkpoint/Ventana/Contenido/ReintentarGuardado.visible = not _guardado_listo and not _guardando_cuenta
	$Checkpoint/Ventana/Contenido/ReintentarGuardado.text = "Reintentar compra" if not _compra_pendiente.is_empty() else "Reintentar guardado"
	$Checkpoint/Ventana/Contenido/Finalizar.disabled = not _guardado_listo
	_refrescar_tienda()
	if not _guardado_listo and not _guardando_cuenta:
		if _con_cuenta() and Progreso.requiere_menu:
			estado.text = Progreso.error
			$Checkpoint/Ventana/Contenido/ReintentarGuardado.text = "Volver al menú"
		$Checkpoint/Ventana/Contenido/ReintentarGuardado.grab_focus()


func _refrescar_tienda() -> void:
	vista_tienda.actualizar(tienda,_bloques_completados.size(),saldo_compra,unidades_vida,not _guardado_listo or not _compra_pendiente.is_empty(),_tutor_disponible)


func _comprar_comodin(id: String) -> void:
	if not _checkpoint_activo or not _guardado_listo or partida_terminada or not _compra_pendiente.is_empty() or Time.get_ticks_msec() < _compras_habilitadas_desde:
		return
	var compra := tienda.preparar_compra(id,_bloques_completados.size(),economia,unidades_vida)
	if not compra.exito:
		_estado_guardado(compra.mensaje)
		return
	_compras_habilitadas_desde = Time.get_ticks_msec() + 600
	_compra_pendiente = compra
	_confirmar_compra_pendiente()


func _confirmar_compra_pendiente() -> void:
	if _compra_pendiente.is_empty() or not _checkpoint_activo or partida_terminada:
		return
	var datos := _datos_checkpoint()
	for campo in ["inventario", "economia", "vida"]:
		datos[campo] = _compra_pendiente[campo]
	var guardado := Guardado.new(ruta_guardado)
	if _con_cuenta():
		_guardado_listo = await _guardar_en_cuenta(datos)
	else:
		_guardado_listo = guardado.guardar(datos)
	if not _guardado_listo:
		_estado_guardado("Compra sin confirmar. Reintenta para verificarla sin volver a pagar.")
		return
	# El guardado confirmado ya contiene el producto y su cobro.
	var id: String = _compra_pendiente.id
	economia.restaurar(_compra_pendiente.economia)
	tienda.restaurar(_compra_pendiente.inventario)
	unidades_vida = int(_compra_pendiente.vida)
	_compra_pendiente.clear()
	_refrescar_hud()
	economia.movimiento_aplicado.emit(economia.movimientos.back())
	_estado_guardado("%s · compra guardada" % Tienda.articulo(id).nombre)
	vista_tienda.previsualizacion.animar_compra(id)
	# Evita que el segundo evento de un doble clic compre otra unidad.
	vista_tienda.actualizar(tienda,_bloques_completados.size(),saldo_compra,unidades_vida,true)
	await get_tree().create_timer(0.6,true,false,true).timeout
	_refrescar_tienda()


func _recuperar_checkpoint() -> bool:
	var guardado := Guardado.new(ruta_guardado)
	var d := Progreso.datos.duplicate(true) if _con_cuenta() else guardado.cargar()
	if _con_cuenta() and (not Progreso.disponible or not Guardado.validar(d)):
		guardado.error = "Vuelve a consultar el progreso de tu cuenta."
		d = {}
	if d.is_empty():
		_mostrar_error("No se pudo recuperar el checkpoint. " + guardado.error + " Vuelve al menú para iniciar una nueva aventura.", "guardado")
		return false
	# cargar() valida el conjunto completo antes de tocar la partida.
	economia.restaurar(d.economia)
	tienda.restaurar(d.get("inventario",Tienda.vacio()))
	var efectos: Dictionary = d.get("efectos_pendientes",{"escudo":false,"doble":false})
	_escudo_activo = efectos.escudo
	_doble_activo = efectos.doble
	_historial.assign(d.get("historial",[]))
	_sesion = d.sesion
	_bloques_completados.assign(d.bloques)
	dificultad_actual = d.dificultad
	ambiente.establecer_dificultad(dificultad_actual,true)
	unidades_vida = int(d.vida)
	aciertos_en_bloque = int(d.aciertos_bloque)
	fallos_en_bloque = int(d.fallos_bloque)
	fallos_totales = int(d.fallos)
	lentas_totales = int(d.lentas)
	respondidas_totales = int(d.respondidas)
	ya_usadas_por_combo = d.usadas.duplicate(true)
	for resultado in d.resultados:
		indicador_progreso.registrar(resultado)
	_bloque_pendiente = true
	_refrescar_hud()
	return true


func _siguiente_dificultad() -> String:
	var indice := reglas.ORDEN_DIFICULTADES.find(dificultad_actual)
	if indice >= 0 and indice + 1 < reglas.ORDEN_DIFICULTADES.size():
		return reglas.ORDEN_DIFICULTADES[indice + 1]
	return ""


func _game_over() -> void:
	if not _cerrar_partida("derrota"):
		return
	_mostrar_pantalla_fin("GAME OVER", "Te quedaste sin corazones", COLOR_INCORRECTA.lightened(0.35))


func _victoria() -> void:
	if partida_terminada:
		return
	if _bloques_completados.size() != reglas.ORDEN_DIFICULTADES.size():
		_mostrar_error("La ruta está incompleta. Revisa el banco de preguntas.", "temas")
		return
	if not _cerrar_partida("victoria"):
		return
	var total_exigido: int = reglas.PREGUNTAS_POR_BLOQUE * reglas.ORDEN_DIFICULTADES.size()
	var perfecta := fallos_totales == 0 and lentas_totales == 0 and respondidas_totales == total_exigido
	if perfecta:
		economia.acreditar("bono_partida_perfecta", reglas.BONUS_PARTIDA_PERFECTA, "partida_perfecta")
	_refrescar_hud()
	_mostrar_pantalla_fin("VICTORIA", "Partida perfecta" if perfecta else "Superaste la aventura", Color(0.55, 0.88, 0.62))


func _cerrar_partida(tipo: String) -> bool:
	var guardado := Guardado.new(ruta_guardado)
	if not _con_cuenta() and not guardado.descartar():
		_mostrar_error("No se pudo cerrar el progreso guardado. Reintenta para evitar recuperar una partida terminada.", "cierre_" + tipo)
		return false
	if _con_cuenta():
		Progreso.limpiar()
	partida_terminada = true
	_desenlace=tipo
	cronometro_activo = false
	peticion_en_curso = false
	_tipo_peticion = ""
	_checkpoint_activo = false
	checkpoint.hide()
	_limpiar_comodines_turno(true)
	for boton in botones:
		boton.disabled = true
	return true


func _mostrar_pantalla_fin(titulo: String, detalle: String, color: Color) -> void:
	titulo_fin.text = titulo
	titulo_fin.add_theme_color_override("font_color", color)
	detalle_fin.text = detalle
	# Los nodos originales conservan sus señales de navegación y su estado.
	# La presentación nueva usa esos mismos botones como acciones.
	for hijo in pantalla_fin.get_children():
		if hijo is Control:hijo.hide()
	pantalla_fin.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for elemento in [indicador_corazones,indicador_progreso,label_cronometro,label_aviso,barra_comodines,estado_comodin,indicador_saldo]:elemento.hide()
	variacion_saldo.hide()
	vista_resultados=preload("res://scripts/hud/resultados.gd").new()
	pantalla_fin.add_child(vista_resultados)
	vista_resultados.mostrar(self,titulo,detalle)
	if partida_terminada:
		preload("res://scripts/resultados_perfil.gd").registrar(self)
	pantalla_fin.show()
	if titulo=="VICTORIA":
		vista_resultados.hide()
		var celebracion=preload("res://scripts/hud/victoria.gd").new()
		add_child(celebracion)
		celebracion.terminada.connect(func():
			if is_instance_valid(vista_resultados):
				vista_resultados.show()
				vista_resultados.boton_tutor.grab_focus()
		)
		celebracion.mostrar(detalle)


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
	tween.tween_property(enunciado_marco, "modulate:a", 0.0, FADE_UI_SALIDA)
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
	tween.tween_property(enunciado_marco, "modulate:a", 1.0, FADE_UI_ENTRADA)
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
	heroe.texture = HEROE_IDLE if _escudo_absorbio_turno else HEROE_HERIDO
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
	if indice < 0 or indice >= botones.size():
		return
	botones[indice].get_node("MarcoDecorativo").establecer_resultado(color)
	botones[indice].add_theme_color_override("font_disabled_color",Color("f1f6f3"))


func _restaurar_botones() -> void:
	for boton in botones:
		boton.get_node("MarcoDecorativo").limpiar_resultado()
		boton.remove_theme_color_override("font_disabled_color")
