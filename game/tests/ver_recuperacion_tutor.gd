extends "res://tests/ver_tutor.gd"
## Demostración con Gemini real y SQLite en 8005. No usa el guardado habitual.
const API_RECUPERACION := "http://127.0.0.1:8005"
const GUARDADO_VISUAL := "user://test_recuperacion_tutor_visual.json"

func consulta(ruta: String, metodo: HTTPClient.Method=HTTPClient.METHOD_GET, datos: Dictionary={}) -> Dictionary:
	var http:=HTTPRequest.new()
	root.add_child(http)
	http.timeout=8
	var cuerpo: String="" if metodo==HTTPClient.METHOD_GET else JSON.stringify(datos)
	if http.request(API_RECUPERACION+ruta,["Content-Type: application/json"],metodo,cuerpo)!=OK:
		quit(1)
		return {}
	var respuesta: Array=await http.request_completed
	http.queue_free()
	if respuesta[0]!=HTTPRequest.RESULT_SUCCESS or respuesta[1]!=200:
		push_error("Revisar el servidor aislado de Gemini en 8005")
		quit(1)
		return {}
	return JSON.parse_string(respuesta[3].get_string_from_utf8())

func preparar() -> void:
	var sembrar: bool="preparar" in OS.get_cmdline_user_args()
	Engine.time_scale=20 if sembrar else 1
	DisplayServer.window_set_title("Quiz Adventure · Checkpoint recuperado (Gemini)")
	var estado:=await consulta("/_test/estado")
	if estado.get("aislado")!=true:
		quit(1)
		return
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url=API_RECUPERACION
	g.ruta_guardado=GUARDADO_VISUAL
	g.recuperar_checkpoint=not sembrar
	if sembrar:
		g.Guardado.new(GUARDADO_VISUAL).descartar()
	root.add_child(g)
	current_scene=g
	if not sembrar:
		if await esperar(func():return g._checkpoint_activo and g._tutor_disponible):
			print("VISTA_CHECKPOINT_RECUPERADO_LISTA")
		return
	for i in 10:
		if not await resolver():
			return
		if g._checkpoint_activo and i<9:
			g.continuar_checkpoint.pressed.emit()
	if not await esperar(func():return g._tutor_disponible):
		return
	g.vista_tienda.tarjetas.tutor.boton.pressed.emit()
	g.continuar_checkpoint.pressed.emit()
	if not await esperar(func():return g.cronometro_activo):
		return
	Engine.time_scale=1
	g._usar_comodin("tutor")
	if not await esperar(func():return not is_instance_valid(g._http_tutor)):
		return
	if g._pista_tutor_texto.is_empty():
		push_error("No se pudo generar la pista previa: "+g.tutor_panel.contenido.text)
		quit(1)
		return
	# Si se sortea el mismo id al recuperar, también tendrá otra versión.
	# Esta edición solo afecta al fixture SQLite de la demostración.
	var ruta: String="/preguntas/%d" % g.pregunta_actual_id
	var pregunta:=await consulta(ruta)
	var cambios: Dictionary={}
	for campo in ["tema","dificultad","enunciado","respuesta_a","respuesta_b","respuesta_c","respuesta_d","correcta"]:
		cambios[campo]=pregunta[campo]
	cambios.enunciado+=" Considera la cantidad total."
	await consulta(ruta,HTTPClient.METHOD_PUT,cambios)
	print("CHECKPOINT_REAL_PREPARADO_CON_PISTA_PREVIA")
	quit()
