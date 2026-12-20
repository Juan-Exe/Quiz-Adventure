extends "res://tests/test_acceso.gd"

func ver_perfil():
	var menu = current_scene
	await esperar(menu.acceso)
	menu.acceso.get_node("Perfil").pressed.emit()
	var perfil = menu.get_node("Perfil")
	while perfil.cargando:
		await process_frame
	return perfil

func volver(perfil):
	perfil.cerrar.emit()
	await process_frame
	await esperar(current_scene.acceso)

func modo(url: String, estado: String) -> void:
	var http := HTTPRequest.new()
	root.add_child(http)
	http.request(url + "/_test/estado/" + estado, [], HTTPClient.METHOD_POST)
	await http.request_completed
	http.queue_free()

func probar() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 21 or not args[0].is_valid_int():
		quit(2)
		return
	preload("res://scripts/sesion_local.gd").ruta = "user://prueba_sesion_" + args[0] + ".dat"
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	menu.base_url = "http://127.0.0.1:" + args[0]
	menu.ruta_guardado = "user://prueba_hu02_" + args[0] + ".json"
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var a = menu.acceso
	a.get_node("Crear").pressed.emit()
	a.get_node("Nombre").text = "Ada"
	a.get_node("Correo").text = "ada@example.org"
	a.get_node("Clave").text = "prueba-local"
	a._enviar()
	await esperar(a)
	a.get_node("Clave").text = "prueba-local"
	a._enviar()
	await esperar(a)
	var perfil = await ver_perfil()
	comprobar(perfil.puntos.text == "0" and perfil.historial.is_empty(), "Perfil vacío")
	await volver(perfil)
	await menu._on_jugar_pressed()
	await process_frame
	var g = current_scene
	g.http_request.cancel_request()
	g.peticion_en_curso = false
	for i in 10:
		g._pregunta_snapshot = {"version":args[i+1]}
		g.dificultad_actual = "facil" if i < 5 else "intermedio"
		g.indice_elegido_actual = 0 if i < 5 else 1
		g.tiempo_restante = 75.0
		if i < 5:
			g._registrar_acierto()
		else:
			g._registrar_fallo()
		if i == 4:
			g.economia.acreditar("bono_bloque:facil", 5, "bloque_sin_fallos")
			var compra = g.tienda.preparar_compra("mitad", 1, g.economia, g.unidades_vida)
			g.economia.restaurar(compra.economia)
			comprobar(g.saldo_compra == 21 and g.puntaje == 25, "La compra afecta solo monedas")
			g.tienda.restaurar(compra.inventario)
			g._bloques_completados.append("facil")
			var sesion_original = g._sesion
			comprobar(await g._guardar_en_cuenta(g._datos_checkpoint()), "Guardar checkpoint")
			g._sesion = ""
			comprobar(g._recuperar_checkpoint() and g._sesion == sesion_original, "Recuperar identidad de partida")
			comprobar(g._recuperar_checkpoint() and g.puntaje == 25 and g.saldo_compra == 21, "Recuperar sin duplicar")
			g.aciertos_en_bloque = 0
	await modo(g.base_url, "offline")
	g._game_over()
	var aviso = g.vista_resultados.get_node("EstadoPerfil")
	var limite := Time.get_ticks_msec() + 10000
	while aviso.text.begins_with("Guardando") and Time.get_ticks_msec() < limite:
		await process_frame
	comprobar(aviso.text.contains("pendiente"), aviso.text)
	await modo(g.base_url, "normal")
	var cola = preload("res://scripts/resultados_perfil.gd")
	var archivo = cola.carpeta() + g._sesion + ".json"
	comprobar(FileAccess.file_exists(archivo), "Cola local sin conexión")
	var error = await cola.sincronizar(g)
	comprobar(error.is_empty() and not FileAccess.file_exists(archivo), "Confirmar reintento")
	comprobar(g.saldo_compra == 11 and g.puntaje == 15, "Saldo separado")
	var resultados = preload("res://scripts/resultados_perfil.gd")
	await resultados.registrar(g)
	await g._reiniciar_partida()
	await process_frame
	comprobar(current_scene.puntaje == 0, "Nueva partida sin puntaje")
	current_scene._volver_al_menu()
	await process_frame
	perfil = await ver_perfil()
	comprobar(perfil.historial.size() == 1 and perfil.puntos.text == "15", "Ni reenvío ni partida abierta suman")
	comprobar(perfil.filas[0][2].text == "Derrota" and perfil.filas[0][4].text.contains("Media"), "Detalle")
	await volver(perfil)
	a = current_scene.acceso
	a._abrir()
	await esperar(a)
	comprobar(not a.get_node("Perfil").visible, "Invitado sin perfil")
	a._abrir()
	a.get_node("Correo").text = "ada@example.org"
	a.get_node("Clave").text = "prueba-local"
	a._enviar()
	await esperar(a)
	perfil = await ver_perfil()
	comprobar(perfil.puntos.text == "15" and perfil.historial.size() == 1, "Persistencia tras reingreso")
	await volver(perfil)
	await current_scene._on_jugar_pressed()
	await process_frame
	g = current_scene
	g.http_request.cancel_request()
	g.peticion_en_curso = false
	# Simular un historial antiguo que solo conserva los turnos 2 y 5.
	for i in 5:
		g.indice_elegido_actual = 0
		g.tiempo_restante = 75.0
		g._pregunta_snapshot = {"version":args[i+1]} if i in [1,4] else {}
		g._registrar_acierto()
	var serializado = resultados.preparar(g)
	comprobar(serializado.total_turnos == 5 and serializado.turnos.size() == 2, "No crear turnos faltantes")
	g.vista_resultados = Control.new()
	g.add_child(g.vista_resultados)
	await resultados.registrar(g)
	g._volver_al_menu()
	await process_frame
	perfil = await ver_perfil()
	perfil.abrir_desempeno()
	while perfil.desempeno.cargando:
		await process_frame
	var vista = perfil.desempeno
	comprobar(vista.estado.text.contains("Historial parcial"), "Aviso de historial parcial")
	comprobar(vista.filas[0][1].text.contains("Turno 2") and vista.filas[1][1].text.contains("Turno 5") and not vista.filas[2][0].visible, "No aparecen respuestas inexistentes")
	comprobar(perfil.puntos.text == "15" and perfil.historial.size() == 1, "El historial parcial no suma")
	current_scene.acceso.Local.borrar()
	current_scene.queue_free()
	await process_frame
	print("PERFIL=%d FALLOS=%d" % [total, fallos])
	quit(1 if fallos else 0)
