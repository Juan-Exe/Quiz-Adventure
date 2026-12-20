extends SceneTree
## Sin fixture obligatorio: verifica escenas y dobles pulsaciones durante carga.
var total := 0
var errores := 0

func _initialize() -> void:
	call_deferred("probar")

func revisar(nombre: String, condicion: bool) -> void:
	total += 1
	if not condicion:
		errores += 1
		push_error(nombre)

func cantidad(escena: String) -> int:
	return root.get_children().filter(func(n):return n.scene_file_path == escena and not n.is_queued_for_deletion()).size()

func probar() -> void:
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	menu.ruta_guardado = "user://test_checkpoint_navegacion.json"
	menu.base_url = "http://127.0.0.1:8002"
	menu.Guardado.new(menu.ruta_guardado).descartar()
	root.add_child(menu)
	current_scene = menu
	revisar("Sin sesión se ocultan Jugar y Continuar", not menu.caja.get_node("BotonJugar").visible and not menu.caja.get_node("BotonContinuar").visible)
	await menu._on_jugar_pressed()
	menu._nueva_partida()
	await menu._continuar()
	menu._abrir_combate(false)
	await process_frame
	revisar("Sin sesión no se abre combate", current_scene == menu and cantidad("res://scenes/combate.tscn") == 0)
	menu.queue_free()
	await process_frame
	var g = load("res://scenes/combate.tscn").instantiate()
	g.ruta_guardado = "user://test_checkpoint_navegacion.json"
	g.base_url = "http://127.0.0.1:8002"
	root.add_child(g)
	current_scene = g
	g.partida_terminada = true
	g._reiniciar_partida()
	g._reiniciar_partida()
	await process_frame
	revisar("Sin sesión reiniciar vuelve al menú", cantidad("res://scenes/main_menu.tscn") == 1 and cantidad("res://scenes/combate.tscn") == 0)
	current_scene.queue_free()
	await process_frame
	print("NAVEGACION_COMPROBACIONES=%d FALLOS=%d" % [total, errores])
	quit(0 if errores == 0 else 1)
