extends SceneTree
## Vista nativa del combate sobre el fixture SQLite de 8003, con guardado propio.
var g: Control

func _initialize() -> void:
	call_deferred("preparar")

func preparar() -> void:
	DisplayServer.window_set_title("Quiz Adventure · Rediseño nativo")
	var argumentos:=OS.get_cmdline_user_args()
	var http:=HTTPRequest.new()
	root.add_child(http)
	http.timeout=5
	var modo: String="largo" if "larga" in argumentos else "normal"
	http.request("http://127.0.0.1:8003/_test/estado/"+modo,[],HTTPClient.METHOD_POST)
	var respuesta: Array=await http.request_completed
	http.queue_free()
	var datos: Variant=JSON.parse_string(respuesta[3].get_string_from_utf8())
	if respuesta[0]!=HTTPRequest.RESULT_SUCCESS or respuesta[1]!=200 or not datos is Dictionary or datos.get("aislado")!=true:
		push_error("La vista necesita el fixture aislado en 8003")
		quit(1)
		return
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url="http://127.0.0.1:8003"
	g.ruta_guardado="user://test_redisenio_visual.json"
	g.Guardado.new(g.ruta_guardado).descartar()
	root.add_child(g)
	current_scene=g
	var limite:=Time.get_ticks_msec()+12000
	while not g.cronometro_activo and Time.get_ticks_msec()<limite:
		await process_frame
	if not g.cronometro_activo:
		quit(1)
		return
	for argumento in argumentos:
		if argumento.begins_with("vida="):
			g.unidades_vida=clampi(argumento.trim_prefix("vida=").to_int(),1,9)
			g.indicador_corazones.configurar(3,g.unidades_vida)
	if "estados" in argumentos:
		g.cronometro_activo=false
		g.peticion_en_curso=true
		g.enunciado_label.text="Estados del botón: normal, hover, acierto y fallo"
		g.enunciado_label.ajustar_texto()
		if not "larga" in argumentos:
			g.respuestas_grid.offset_top=-326.0
			g.respuestas_grid.offset_bottom=-126.0
		for i in g.botones.size():
			g.botones[i].disabled=i>=2
			if not "larga" in argumentos:
				g.botones[i].text=["Normal","Hover / foco","Acierto","Fallo"][i]
			g.botones[i].ajustar_texto.call_deferred()
		g.botones[1].grab_focus()
		g._pintar_boton(2,g.COLOR_CORRECTA)
		g._pintar_boton(3,g.COLOR_INCORRECTA)
	print("VISTA_REDISENIO_NATIVO_LISTA")
