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
	menu._on_jugar_pressed()
	menu._on_jugar_pressed()
	await process_frame
	var g: Control = current_scene
	revisar("Doble Jugar abre un solo combate",cantidad("res://scenes/combate.tscn") == 1)
	g.partida_terminada = true
	g._reiniciar_partida()
	g._reiniciar_partida()
	await process_frame
	g = current_scene
	revisar("Doble Reiniciar abre un solo combate",cantidad("res://scenes/combate.tscn") == 1)
	revisar("Reinicio conserva configuracion aislada",g.base_url == "http://127.0.0.1:8002" and g.ruta_guardado == "user://test_checkpoint_navegacion.json")
	revisar("Reinicio tiene estado limpio",g.puntaje == 0 and g.saldo_compra == 0 and g.unidades_vida == 9 and g.respondidas_totales == 0 and not g.recuperar_checkpoint)
	g._volver_al_menu()
	g._volver_al_menu()
	await process_frame
	revisar("Doble Menu abre un solo menu",cantidad("res://scenes/main_menu.tscn") == 1)
	current_scene.queue_free()
	await process_frame
	print("NAVEGACION_COMPROBACIONES=%d FALLOS=%d" % [total, errores])
	quit(0 if errores == 0 else 1)
