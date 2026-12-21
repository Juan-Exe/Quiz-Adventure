extends "res://tests/test_integracion.gd"
## Dos procesos reales, la misma base SQLite temporal y un tutor simulado.
const Progreso := preload("res://scripts/checkpoint_cuenta.gd")

func entrar(nombre: String, crear: bool) -> void:
	var a = current_scene.acceso
	if crear:
		a._crear()
		a.get_node("Nombre").text = nombre
		a.get_node("Correo").text = nombre + "@example.org"
		a.get_node("Clave").text = "prueba-aislada"
		a._enviar()
		await esperar(func(): return a.pendiente == "", "registro")
	else:
		a._abrir()
	a.get_node("Correo").text = nombre + "@example.org"
	a.get_node("Clave").text = "prueba-aislada"
	a._enviar()
	await esperar(func(): return a.pendiente == "" and Progreso.disponible, "acceso y progreso")

func salir() -> void:
	var a = current_scene.acceso
	a._abrir()
	await esperar(func(): return a.pendiente == "" and a.token == "", "cierre de sesión")
	revisar("Cierre limpia el checkpoint en memoria", Progreso.datos.is_empty())

func confirmado() -> bool:
	return g._checkpoint_activo and not g._guardando_cuenta and g._guardado_listo

func recuperar() -> void:
	current_scene._continuar()
	await esperar(func():return current_scene.scene_file_path.ends_with("combate.tscn"), "continuar")
	g = current_scene
	await esperar(confirmado, "recuperación confirmada")

func preparar() -> void:
	await entrar("ana", true)
	await current_scene._on_jugar_pressed()
	await process_frame
	g = current_scene
	await esperar(lista, "primera pregunta")
	for i in 5:
		await responder(0, false)
	await esperar(confirmado, "checkpoint fácil")
	revisar("Fácil confirmado", Progreso.revision == 1 and g.puntaje == 25)
	var partida := str(g._sesion)
	g.menu_checkpoint.pressed.emit()
	await esperar(func():return current_scene.scene_file_path.ends_with("main_menu.tscn") and current_scene.acceso.pendiente == "", "salida voluntaria")
	revisar("Menú conserva la sesión y ofrece continuar", not current_scene.acceso.token.is_empty() and current_scene.caja.get_node("BotonContinuar").visible)
	await current_scene._on_jugar_pressed()
	revisar("Nueva partida pide confirmar descarte", current_scene.get_node("ConfirmarNueva").visible)
	current_scene.get_node("ConfirmarNueva").hide()
	await recuperar()
	revisar("Mismo checkpoint sin duplicar puntos", g._sesion == partida and g.puntaje == 25 and g.respondidas_totales == 5)
	await avanzar_checkpoint()
	for i in 5:
		await responder(1 if i == 2 else 0, false)
	await esperar(confirmado, "checkpoint media")
	await esperar(func():return g._tutor_disponible, "tutor simulado")
	revisar("Fallo en Media sin bono", g.puntaje == 47 and g.saldo_compra == 47 and g.unidades_vida == 7)
	await modo("checkpoint_interrumpido")
	g._comprar_comodin("tutor")
	await esperar(func(): return not g._guardando_cuenta, "interrupción antes del commit")
	revisar("La interrupción no cobra", g.saldo_compra == 47 and not g._guardado_listo and g.tienda.inventario.tutor.comprados == 0)
	revisar("Se conserva la última versión", Progreso.revision == 2 and Progreso.datos.inventario.tutor.comprados == 0)
	g.menu_checkpoint.pressed.emit()
	revisar("Sin confirmación no se abandona la compra", g.menu_checkpoint.disabled and current_scene == g)
	await modo("checkpoint_sin_acuse")
	g._guardar_checkpoint()
	await esperar(func():return not g._guardando_cuenta, "confirmación perdida")
	revisar("La compra sigue pendiente", not g._guardado_listo and g.saldo_compra == 47)
	await modo("normal")
	g._guardar_checkpoint()
	await esperar(confirmado, "reintento idempotente")
	revisar("Una sola compra", g.saldo_compra == 37 and g.tienda.inventario.tutor.disponibles == 1 and Progreso.revision == 3)
	revisar("Cuenta sin copia local", not FileAccess.file_exists(g.ruta_guardado))

func reabrir() -> void:
	await esperar(func():return current_scene.acceso.pendiente == "", "restaurar cuenta")
	revisar("Recuerda a Ana tras cerrar Godot", current_scene.acceso.estudiante.get("nombre") == "ana" and Progreso.revision == 3)
	await salir()
	revisar("Cerrar elimina la sesión local", not FileAccess.file_exists(current_scene.acceso.Local.ruta))
	await entrar("bea", true)
	revisar("Otra cuenta sin Continuar", Progreso.datos.is_empty() and not current_scene.caja.get_node("BotonContinuar").visible)
	await salir()
	await entrar("ana", false)
	revisar("La propietaria recupera Continuar", current_scene.caja.get_node("BotonContinuar").visible)
	var sesion = Progreso.datos.sesion
	await recuperar()
	revisar("Identidad tras reinicio", g._sesion == sesion and Progreso.revision == 3)
	revisar("Vida, historial y dificultad", g.unidades_vida == 7 and g._historial.size() == 10 and g.dificultad_actual == "intermedio")
	revisar("Pista comprada", g.tienda.inventario.tutor.disponibles == 1 and g.saldo_compra == 37)
	g._volver_al_menu()
	await process_frame
	await esperar(func():return current_scene.acceso.pendiente == "", "regreso")
	await recuperar()
	revisar("Sin duplicar bonos ni compras", g.puntaje == 47 and g.saldo_compra == 37 and g.economia.movimientos.size() == 12)
	await avanzar_checkpoint()
	await esperar(func():return g._tutor_disponible, "tutor recuperado")
	g._usar_comodin("tutor")
	await esperar(func():return g.tienda.inventario.tutor.usados == 1, "pista")
	g.tutor_panel.boton_cerrar.pressed.emit()
	for i in 5:
		await responder(0, false)
	await esperar(confirmado, "guardar la pista utilizada")
	revisar("Pista registrada", "tutor" in g._historial[10].comodines)
	g._volver_al_menu()
	await process_frame
	await esperar(func():return current_scene.acceso.pendiente == "", "volver a consultar")
	await recuperar()
	revisar("No se repone la pista", g.tienda.inventario.tutor.usados == 1 and g.tienda.inventario.tutor.disponibles == 0)
	revisar("Historial del tutor restaurado", g._historial.size() == 15 and "tutor" in g._historial[10].comodines)
	g._comprar_comodin("cambiar")
	await esperar(confirmado, "compra de cambiar")
	await avanzar_checkpoint()
	var descarte = g._pregunta_snapshot.version
	g._usar_comodin("cambiar")
	await esperar(func():return lista() and g._pregunta_snapshot.version != descarte, "cambio en Master")
	var reemplazo = g._pregunta_snapshot.version
	g._avanzar_reloj(151.0)
	await esperar(func():return lista() and g.respondidas_totales == 16, "tiempo agotado")
	await responder(1, false)
	revisar("Derrota", g.partida_terminada and g.unidades_vida == 0)
	await esperar(func():return g.vista_resultados.get_node("EstadoPerfil").text.begins_with("Resultado guardado"), "cierre persistente")
	g._volver_al_menu()
	await process_frame
	await esperar(func():return current_scene.acceso.pendiente == "", "comprobar cierre")
	revisar("Derrota sin recuperación", Progreso.datos.is_empty() and not current_scene.caja.get_node("BotonContinuar").visible)
	await salir()
	await entrar("ana", false)
	revisar("No revive al iniciar sesión", Progreso.datos.is_empty())
	var perfil = await ver_desempeno()
	var vista = perfil.desempeno
	revisar("Una sola partida y un solo crédito", perfil.puntos.text == "85" and perfil.historial.size() == 1 and vista.partidas.size() == 1)
	var registro = vista.partidas[0]
	var turnos = registro.turnos
	revisar("17 respuestas, sin fallo por descarte", turnos.size() == 17 and not registro.parcial and turnos.all(func(t):return t.version != descarte))
	revisar("Versión reemplazada", turnos[15].descartada == descarte and turnos[15].version == reemplazo and "cambiar" in turnos[15].comodines)
	revisar("Acierto e incorrecta", turnos[0].resultado == "acierto" and turnos[7].resultado == "error")
	revisar("Tiempo agotado", turnos[15].resultado == "tiempo" and turnos[15].tiempo == 150 and turnos[15].seleccion == "")
	revisar("Tutor y clasificación de las versiones", "tutor" in turnos[10].comodines and turnos.all(func(t):return not t.pendiente and t.competencia_id == 2 and t.competencia_nombre == "Razonamiento Cuantitativo"))
	vista._pagina(3)
	revisar("Detalle paginado", vista.filas[3][2].text == "Tiempo agotado" and vista.filas[3][4].text.contains("Descarte"))
	await cerrar_perfil(perfil)
	await salir()
	await entrar("bea", false)
	perfil = await ver_desempeno()
	revisar("Segunda cuenta sin historial ni puntos ajenos", perfil.desempeno.partidas.is_empty() and perfil.puntos.text == "0")
	await cerrar_perfil(perfil)
	await salir()
	await entrar("bea", false)
	current_scene.acceso.token = "sesion-invalida"
	await current_scene._on_jugar_pressed()
	revisar("Sesión inválida bloquea partida", current_scene.scene_file_path.ends_with("main_menu.tscn") and current_scene.acceso.token.is_empty())

func ver_desempeno():
	current_scene.acceso.get_node("Perfil").pressed.emit()
	var perfil = current_scene.get_node("Perfil")
	await esperar(func():return not perfil.cargando, "perfil")
	perfil.ver.pressed.emit()
	await esperar(func():return not perfil.desempeno.cargando, "desempeño")
	return perfil

func cerrar_perfil(perfil) -> void:
	perfil.desempeno.cerrar.emit()
	perfil.cerrar.emit()
	await process_frame
	await esperar(func():return current_scene.acceso.pendiente == "", "volver del perfil")

func probar() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0].is_valid_int():
		quit(2)
		return
	API = "http://127.0.0.1:" + args[0]
	var estado := await peticion("/_test/estado")
	if not estado.get("aislado", false):
		quit(2)
		return
	preload("res://scripts/sesion_local.gd").ruta = "user://prueba_sesion_" + args[0] + ".dat"
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	menu.base_url = API
	menu.ruta_guardado = "user://hu03_" + args[0] + ".json"
	root.add_child(menu)
	current_scene = menu
	await process_frame
	if args[1] == "preparar":
		await preparar()
	else:
		await reabrir()
	current_scene.queue_free()
	await process_frame
	print("FASE1_%s=%d FALLOS=%d" % [args[1],total,errores])
	quit(1 if errores else 0)
