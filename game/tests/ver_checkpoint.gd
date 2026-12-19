extends SceneTree
## Vista manual con combate y API reales, exclusivamente contra el fixture 8001.
## --script res://tests/ver_checkpoint.gd -- cp1 (o cp3)
var g: Control

func _initialize() -> void:
	call_deferred("preparar")

func esperar(condicion: Callable) -> bool:
	var limite := Time.get_ticks_msec() + 15000
	while not condicion.call():
		if Time.get_ticks_msec() > limite:
			push_error("La vista requiere el fixture aislado en 127.0.0.1:8001")
			quit(1)
			return false
		await process_frame
	return true

func preparar() -> void:
	Engine.time_scale = 5.0
	g = load("res://scenes/combate.tscn").instantiate()
	g.base_url = "http://127.0.0.1:8001"
	if "--fixture-8002" in OS.get_cmdline_user_args():
		g.base_url = "http://127.0.0.1:8002"
	if "--fixture-8003" in OS.get_cmdline_user_args():
		g.base_url = "http://127.0.0.1:8003"
	g.ruta_guardado = "user://test_checkpoint_visual.json"
	if "--tienda" in OS.get_cmdline_user_args():
		g.ruta_guardado = "user://test_tienda_visual.json"
		DisplayServer.window_set_title("Quiz Adventure · Tienda (prueba)")
		if "--1920" in OS.get_cmdline_user_args():
			g.ruta_guardado = "user://test_tienda_visual_1920.json"
			DisplayServer.window_set_title("Quiz Adventure · Tienda (1920)")
	g.Guardado.new(g.ruta_guardado).descartar()
	root.add_child(g)
	current_scene = g
	var cantidad := 15 if "cp3" in OS.get_cmdline_user_args() else (10 if "cp2" in OS.get_cmdline_user_args() else 5)
	for i in cantidad:
		if not await esperar(func():return g.cronometro_activo):
			return
		g._on_respuesta_pressed(1 if i == 0 and "--tienda" in OS.get_cmdline_user_args() else 0)
		if not await esperar(func():return g.respondidas_totales == i + 1 and (g.cronometro_activo or g._checkpoint_activo)):
			return
		if g._checkpoint_activo and i + 1 < cantidad:
			g.continuar_checkpoint.pressed.emit()
	Engine.time_scale = 1.0
	print("VISTA_CHECKPOINT_LISTA: ", cantidad / 5)
