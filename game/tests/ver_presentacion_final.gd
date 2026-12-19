extends SceneTree
## Revisión gráfica sobre SQLite aislado y tutor simulado, sin guardado del jugador.
var g: Control
func _initialize() -> void:call_deferred("preparar")
func esperar(condicion: Callable) -> bool:
	var hasta=Time.get_ticks_msec()+15000
	while not condicion.call():
		if Time.get_ticks_msec()>hasta:
			push_error("Revisar fixture 8002 para la presentacion final")
			quit(1)
			return false
		await process_frame
	return true
func preparar() -> void:
	var modo="pista" if "pista" in OS.get_cmdline_user_args() else "victoria"
	var http=HTTPRequest.new()
	root.add_child(http)
	http.request("http://127.0.0.1:8002/_test/estado/normal",[],HTTPClient.METHOD_POST)
	var r=await http.request_completed
	http.queue_free()
	if r[1]!=200:quit(1);return
	Engine.time_scale=8
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url="http://127.0.0.1:8002"
	g.ruta_guardado="user://test_presentacion_visual.json"
	g.Guardado.new(g.ruta_guardado).descartar()
	root.add_child(g)
	current_scene=g
	DisplayServer.window_set_title("Quiz Adventure · Presentación integrada (prueba)")
	for i in (10 if modo=="pista" else 20):
		if not await esperar(func():return g.cronometro_activo):return
		var n=g.respondidas_totales
		g._on_respuesta_pressed(0)
		if not await esperar(func():return g.respondidas_totales==n+1 and (g.cronometro_activo or g._checkpoint_activo or g.partida_terminada)):return
		if g._checkpoint_activo:
			if modo=="pista" and i==9:break
			g.continuar_checkpoint.pressed.emit()
	Engine.time_scale=1
	if modo=="pista":
		if not await esperar(func():return g._tutor_disponible):return
		g.vista_tienda.tarjetas.tutor.boton.pressed.emit()
		if not await esperar(func():return g._compra_pendiente.is_empty() and g.tienda.inventario.tutor.disponibles==1):return
		g.continuar_checkpoint.pressed.emit()
		if not await esperar(func():return g.cronometro_activo):return
		g._usar_comodin("tutor")
		if not await esperar(func():return not is_instance_valid(g._http_tutor)):return
		await process_frame
		print("TUTOR_GEOMETRIA ",g.tutor_panel.abierto()," ",g.tutor_panel.fondo.size," ",g.tutor_panel._lienzo.size," ",g.tutor_panel._lienzo.scale," ",g.tutor_panel._lienzo.position)
	else:
		if "--mantener-victoria" in OS.get_cmdline_user_args():
			await create_timer(0.55).timeout
			for hijo in g.get_children():
				if hijo.get_script()==load("res://scripts/hud/victoria.gd") and hijo._tween:
					print("VICTORIA_GEOMETRIA ",hijo._raiz.size," ",hijo._lienzo.scale," ",hijo._lienzo.modulate)
					hijo._tween.kill()
		print("RESULTADOS_GEOMETRIA ",g.pantalla_fin.visible," ",g.vista_resultados.visible," ",g.vista_resultados.size," ",g.vista_resultados._lienzo.scale)
	print("PRESENTACION_REAL_LISTA ",modo)
