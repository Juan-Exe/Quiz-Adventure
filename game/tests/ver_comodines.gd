extends SceneTree
## Demostración aislada: compra real y siguiente pregunta lista para usar iconos.
var g: Control

func _initialize() -> void:
	call_deferred("preparar")

func esperar(condicion: Callable) -> bool:
	var hasta:=Time.get_ticks_msec()+15000
	while not condicion.call():
		if Time.get_ticks_msec()>hasta:
			push_error("Iniciar el fixture de preguntas en 127.0.0.1:8002")
			quit(1)
			return false
		await process_frame
	return true

func preparar() -> void:
	var avanzados := "--avanzados" in OS.get_cmdline_user_args()
	Engine.time_scale=5
	DisplayServer.window_set_title("Quiz Adventure · Comodines (prueba)")
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url="http://127.0.0.1:8002"
	g.ruta_guardado="user://test_comodines_visual.json"
	if avanzados:
		DisplayServer.window_set_title("Quiz Adventure · Comodines avanzados (prueba)")
		g.ruta_guardado="user://test_avanzados_visual.json"
	g.Guardado.new(g.ruta_guardado).descartar()
	root.add_child(g)
	current_scene=g
	var cantidad := 15 if avanzados else 5
	for i in cantidad:
		if not await esperar(func():return g.cronometro_activo):
			return
		g._on_respuesta_pressed(0)
		if not await esperar(func():return g.respondidas_totales==i+1 and (g.cronometro_activo or g._checkpoint_activo)):
			return
		if g._checkpoint_activo and i+1<cantidad:
			if i+1==10:
				await comprar("escudo")
				await comprar("doble")
			g.continuar_checkpoint.pressed.emit()
	if avanzados:
		await comprar("cambiar")
	else:
		await comprar("mitad")
		await comprar("congelar")
	g.continuar_checkpoint.pressed.emit()
	if not await esperar(func():return g.cronometro_activo):
		return
	Engine.time_scale=1
	g.tiempo_restante=145 if avanzados else 72
	g._refrescar_hud()
	print("VISTA_COMODINES_LISTA")

func comprar(id: String) -> void:
	var hasta:=Time.get_ticks_msec()+650
	while Time.get_ticks_msec()<hasta:
		await process_frame
	g.vista_tienda.tarjetas[id].boton.pressed.emit()
