extends "res://tests/ver_redisenio.gd"
## Vista de ambiente sobre el fixture aislado: la pregunta queda pausada.

func preparar() -> void:
	await super.preparar()
	if not is_instance_valid(g):
		return
	g.cronometro_activo=false
	g.peticion_en_curso=true
	DisplayServer.window_set_title("Quiz Adventure · Vista de ambiente")
	print("VISTA_AMBIENTE_LISTA · pregunta pausada, ambiente en movimiento")
	if "comparar" in OS.get_cmdline_user_args():
		_comparar_ambientes()

func _comparar_ambientes() -> void:
	while is_instance_valid(g):
		for perfil in [["facil","Fácil"],["intermedio","Media"],["dificil","Difícil"]]:
			g.ambiente.establecer_dificultad(perfil[0])
			DisplayServer.window_set_title("Quiz Adventure · Ambiente "+perfil[1])
			print("AMBIENTE_DEMO="+perfil[0])
			await create_timer(12.0).timeout
