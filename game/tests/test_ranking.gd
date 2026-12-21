extends SceneTree

const Acceso = preload("res://scripts/acceso.gd")
var pruebas := 0
var fallos := 0

func _init() -> void:
	_probar.call_deferred()

func revisar(ok: bool, caso: String) -> void:
	pruebas += 1
	if not ok:
		fallos += 1
		printerr(caso)

func _probar() -> void:
	Acceso.origen = "http://127.0.0.1:" + OS.get_cmdline_user_args()[0]
	Acceso.token = OS.get_environment("QA_RANKING_TOKEN")
	var vista := preload("res://scripts/ranking.gd").new()
	root.add_child(vista)
	await vista.cargado
	await process_frame
	await process_frame
	revisar(vista.scroll.get_v_scroll_bar().visible, "Desplazamiento para 20 filas")
	revisar(vista.filas.size.x <= vista.scroll.size.x, "Ancho de las filas")
	revisar(vista.posicion.get_theme_font("font") == vista.actualizar.get_theme_font("font"), "Fuente compartida")
	revisar(vista.filas.get_child_count() == 20, "Primera página")
	revisar(vista.posicion.text.contains("21"), "Posición fuera de página")
	revisar(vista.anterior.disabled and not vista.siguiente.disabled, "Controles")
	if vista.filas.get_child_count() == 20:
		for i in 3:
			revisar(vista.filas.get_child(i).get_child(0).text == ["1","1","3"][i], "Empate")
	vista.siguiente.pressed.emit()
	await vista.cargado
	revisar(vista.pagina == 2 and vista.siguiente.disabled, "Última página")
	revisar(vista.filas.get_child_count() == 1, "Una fila")
	if vista.filas.get_child_count() == 1:
		revisar(vista.filas.get_child(0).get_child(1).text == "Tú · Jugador 20", "Fila propia")
		revisar(vista.filas.get_child(0).get_child(2).text == "0", "Sin partidas")
	vista.anterior.pressed.emit()
	await vista.cargado
	revisar(vista.pagina == 1, "Retroceso")
	vista.mostrar(200, {"items": [], "pagina": 1, "tamano": 20, "total": 0})
	revisar(vista.estado.text.contains("Todavía"), "Vacío")
	vista.mostrar(500, null)
	revisar(vista.estado.text.contains("Actualizar"), "Fallo HTTP")
	vista.mostrar(200, vista.decodificar("{"))
	revisar(vista.estado.text.contains("Actualizar"), "JSON inválido")
	Acceso.token = "vencido"
	await vista.cargar(1)
	revisar(vista.estado.text.contains("Sesión vencida"), "401")
	print("RANKING_COMPROBACIONES=%d FALLOS=%d" % [pruebas, fallos])
	quit(1 if fallos else 0)
