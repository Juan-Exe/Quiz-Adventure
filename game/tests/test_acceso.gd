extends SceneTree
## Solo se ejecuta con el servidor aislado de tests/probar_acceso_godot.py.
var fallos := 0
var total := 0

func _initialize() -> void:
	probar.call_deferred()

func comprobar(ok: bool, caso: String) -> void:
	total += 1
	if not ok:
		fallos += 1
		push_error(caso)

func esperar(a: Control) -> void:
	while a.pendiente != "":
		await process_frame

func probar() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].is_valid_int():
		quit(2)
		return
	preload("res://scripts/sesion_local.gd").ruta = "user://prueba_sesion_" + args[0] + ".dat"
	var menu = load("res://scenes/main_menu.tscn").instantiate()
	menu.base_url = "http://127.0.0.1:" + args[0]
	menu.ruta_guardado = "user://test_hu01.json"
	root.add_child(menu)
	current_scene = menu
	await process_frame
	var a = menu.acceso
	a.get_node("Crear").pressed.emit()
	a.get_node("Enviar").pressed.emit()
	comprobar(a.get_node("Mensaje").text.contains("Completa"), "Datos incompletos")
	a.get_node("Nombre").text = "Estudiante"
	a.get_node("Correo").text = "test@example.org"
	a.get_node("Clave").text = "test-local-123"
	a.get_node("Enviar").pressed.emit()
	await esperar(a)
	comprobar(not a.registro and a.get_node("Clave").text == "", "Registro")
	a.get_node("Alternar").pressed.emit()
	a.get_node("Clave").text = "test-local-123"
	a.get_node("Enviar").pressed.emit()
	await esperar(a)
	comprobar(a.get_node("Mensaje").text.contains("ya está registrado"), "Duplicado visible")
	a.get_node("Volver").pressed.emit()
	a.get_node("Abrir").pressed.emit()
	a.get_node("Correo").text = "test@example.org"
	a.get_node("Clave").text = "error-123"
	a.get_node("Enviar").pressed.emit()
	await esperar(a)
	comprobar(a.token == "" and a.get_node("Mensaje").text.contains("incorrectos"), "Credenciales inválidas")
	a.get_node("Clave").text = "test-local-123"
	a.get_node("Enviar").pressed.emit()
	await esperar(a)
	comprobar(a.token != "" and a.get_node("Cuenta").text == "Hola, Estudiante", "Inicio")
	comprobar(menu.ruta_guardado != "user://test_hu01.json", "Separación del invitado")
	menu._on_jugar_pressed()
	menu._on_jugar_pressed()
	await esperar(a)
	await process_frame
	comprobar(current_scene.scene_file_path == "res://scenes/combate.tscn", "Juego")
	current_scene._volver_al_menu()
	await process_frame
	a = current_scene.acceso
	await esperar(a)
	comprobar(not a.token.is_empty() and a.get_node("Cuenta").visible, "Sesión al regresar")
	a.get_node("Abrir").pressed.emit()
	await esperar(a)
	comprobar(a.token == "" and a.estudiante.is_empty(), "Cierre")
	comprobar(current_scene.ruta_guardado == "user://test_hu01.json", "Regreso al invitado")
	await current_scene._on_jugar_pressed()
	comprobar(current_scene.acceso.token.is_empty() and not current_scene.caja.get_node("BotonJugar").visible, "Cierre bloquea jugar")
	a._abrir()
	a.get_node("Correo").text = "test@example.org"
	a.get_node("Clave").text = "test-local-123"
	a._enviar()
	await esperar(a)
	comprobar(not a.token.is_empty() and FileAccess.file_exists(a.Local.ruta), "Acceso persistente")
	a.url = "http://127.0.0.1:1"
	a._abrir()
	await esperar(a)
	comprobar(a.token.is_empty() and not FileAccess.file_exists(a.Local.ruta), "Cierre local sin servidor")
	current_scene.queue_free()
	await process_frame
	print("ACCESO=%d FALLOS=%d" % [total, fallos])
	quit(1 if fallos else 0)
