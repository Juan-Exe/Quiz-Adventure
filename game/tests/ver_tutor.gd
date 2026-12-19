extends SceneTree
## Gemini real sobre preguntas SQLite de prueba. Nunca usa el checkpoint habitual.
var g: Control

func _initialize() -> void:
	call_deferred("preparar")

func esperar(condicion: Callable) -> bool:
	var hasta:=Time.get_ticks_msec()+60000
	while not condicion.call():
		if Time.get_ticks_msec()>hasta:
			push_error("Revisar el servidor de demostración del tutor en 8004")
			quit(1)
			return false
		await process_frame
	return true

func resolver() -> bool:
	if not await esperar(func():return g.cronometro_activo):
		return false
	var n: int=g.respondidas_totales
	g._on_respuesta_pressed(0)
	return await esperar(func():return g.respondidas_totales==n+1 and (g.cronometro_activo or g._checkpoint_activo or g.partida_terminada))

func preparar() -> void:
	Engine.time_scale=5
	DisplayServer.window_set_title("Quiz Adventure · Tutor Gemini (prueba)")
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url="http://127.0.0.1:8004"
	g.ruta_guardado="user://test_tutor_visual.json"
	g.Guardado.new(g.ruta_guardado).descartar()
	root.add_child(g)
	current_scene=g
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
	print("VISTA_PISTA_TUTOR_LISTA")
	await g.tutor_panel.cerrado
	Engine.time_scale=5
	for i in 10:
		if not await resolver():
			return
		if g._checkpoint_activo:
			g.continuar_checkpoint.pressed.emit()
	Engine.time_scale=1
	g.get_node("PantallaFin/Tutor").pressed.emit()
	if not await esperar(func():return not is_instance_valid(g._http_tutor)):
		return
	print("VISTA_RESUMEN_TUTOR_LISTA")
