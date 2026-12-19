extends "res://tests/ver_redisenio.gd"
## Vista interactiva aislada de hover, confirmación y fractura.
var _animando := false
var _pregunta_demo := 1

func preparar() -> void:
	await super.preparar()
	if not is_instance_valid(g):
		return
	g.cronometro_activo=false
	g.peticion_en_curso=true
	g.enunciado_label.text="Pasa el cursor por una respuesta y pulsa para probar su animación"
	g.enunciado_label.ajustar_texto()
	g.respuestas_grid.offset_top=-326.0
	g.respuestas_grid.offset_bottom=-126.0
	for i in g.botones.size():
		g.botones[i].text="Probar acierto" if i%2==0 else "Probar fallo"
		g.botones[i].disabled=false
		g.botones[i].ajustar_texto.call_deferred()
		g.botones[i].pressed.connect(_mostrar.bind(i))
	DisplayServer.window_set_title("Quiz Adventure · Respuestas animadas")
	print("VISTA_RESPUESTAS_ANIMADAS_LISTA")

func _mostrar(indice: int) -> void:
	if _animando:
		return
	_animando=true
	for boton in g.botones:
		boton.disabled=true
	g._restaurar_botones()
	g._pintar_boton(indice,g.COLOR_CORRECTA if indice%2==0 else g.COLOR_INCORRECTA)
	await create_timer(1.4).timeout
	if not is_instance_valid(g):
		return
	_pregunta_demo+=1
	var siguiente: Dictionary=g._pregunta_snapshot.duplicate(true)
	siguiente.enunciado="Pregunta %d · Pasa el cursor y prueba el acierto o la fractura" % _pregunta_demo
	siguiente.respuestas={"a":"Probar acierto","b":"Probar fallo","c":"Probar acierto","d":"Probar fallo"}
	g._mostrar_pregunta_animada(siguiente)
	await g._tween_pregunta.finished
	if not is_instance_valid(g):
		return
	g.cronometro_activo=false
	g.peticion_en_curso=true
	_animando=false
