extends SceneTree
## Estados visuales sobre los botones reales, sin HTTP ni guardado de usuario.
var total:=0
var errores:=0

func _initialize() -> void:
	call_deferred("probar")

func revisar(nombre: String, valor: bool) -> void:
	total+=1
	if not valor:
		errores+=1
		push_error(nombre)

func probar() -> void:
	var g: Control=load("res://scenes/combate.tscn").instantiate()
	g.set_script(load("res://tests/combate_probe.gd"))
	root.add_child(g)
	g.set_process(false)
	await process_frame
	var boton: Button=g.botones[0]
	var marco: Control=boton.get_node("MarcoDecorativo")
	for b in g.botones:
		b.get_node("MarcoDecorativo").set_process(false)
	var rect:=boton.get_rect()
	var pivote:=boton.pivot_offset
	var texto:=boton.text
	var base: Color=marco._fondo_comun()
	boton.grab_focus()
	marco._process(0.09)
	revisar("La iluminacion entra gradualmente",marco._hover>0.0 and marco._hover<1.0)
	marco._process(0.20)
	revisar("La iluminacion llega al objetivo",is_equal_approx(marco._hover,1.0))
	boton.release_focus()
	marco._process(0.10)
	revisar("La iluminacion sale gradualmente",marco._hover>0.0 and marco._hover<1.0)
	marco._process(0.30)
	revisar("Salir deja el fondo en reposo",is_zero_approx(marco._hover))
	boton.grab_focus()
	marco._process(0.20)
	boton.disabled=true
	marco._process(0.30)
	revisar("Un boton deshabilitado no conserva hover",is_zero_approx(marco._hover))
	marco.establecer_resultado(g.COLOR_CORRECTA)
	marco._process(0.20)
	revisar("Acierto hace rebotar el boton completo sin fractura",marco._resultado==1 and is_zero_approx(marco._fractura) and boton.scale.x>1.0 and boton.scale.y>1.0)
	revisar("Acierto conserva el color base",marco._fondo_comun()==base)
	marco._process(0.50)
	revisar("El rebote termina en su escala y pivote originales",boton.scale==Vector2.ONE and boton.pivot_offset==pivote and not marco._rebote_activo)
	marco.establecer_resultado(g.COLOR_CORRECTA)
	marco._process(0.20)
	marco.establecer_resultado(g.COLOR_INCORRECTA)
	marco._process(0.12)
	revisar("La fractura se abre gradualmente sin heredar el rebote",marco._fractura>0 and marco._fractura<1 and boton.scale==Vector2.ONE and boton.pivot_offset==pivote)
	marco._process(0.20)
	revisar("El fallo abre la fractura completa",marco._resultado==-1 and is_equal_approx(marco._fractura,1))
	revisar("Fallo conserva el color base",marco._fondo_comun()==base)
	marco._preparar_grieta(1.0)
	var forma:=PackedVector2Array([Vector2.ZERO,Vector2(marco.size.x,0),marco.size,Vector2(0,marco.size.y)])
	revisar("El marco conserva dos fragmentos validos",not Geometry2D.intersect_polygons(forma,marco._mitad_izquierda).is_empty() and not Geometry2D.intersect_polygons(forma,marco._mitad_derecha).is_empty())
	await process_frame
	revisar("Las animaciones no mueven el area de respuesta",boton.get_rect()==rect)
	revisar("El texto de la opcion permanece legible y sin cambios",boton.text==texto)
	g._restaurar_botones()
	revisar("Nueva pregunta limpia todas las animaciones",g.botones.all(func(b):var m=b.get_node("MarcoDecorativo");return m._resultado==0 and is_zero_approx(m._fractura) and b.scale==Vector2.ONE))
	revisar("Los adornos no interceptan clics",marco.mouse_filter==Control.MOUSE_FILTER_IGNORE)
	# La presentación usa la escena real y protege el turno durante ambos fades.
	g.reglas=load("res://scripts/reglas.gd").new()
	g.add_child(g.reglas)
	g.unidades_vida=9
	g.indicador_corazones.configurar(3,9)
	g.indicador_progreso.configurar(g.reglas.ORDEN_DIFICULTADES,5)
	g.enunciado_label.text="Pregunta anterior"
	g.pregunta_actual_id=1
	g.cronometro_activo=true
	g.tiempo_restante=90
	var siguiente: Dictionary={"id":2,"enunciado":"Nueva pregunta","respuestas":{"a":"A","b":"B","c":"C","d":"D"}}
	g._mostrar_pregunta_animada(siguiente)
	g._on_respuesta_pressed(0)
	revisar("Salida bloquea clics y pausa el reloj",g._transicion_pregunta and g.peticion_en_curso and not g.cronometro_activo and g.indice_elegido_actual==-1)
	revisar("El enunciado anterior se conserva durante la salida",g.enunciado_label.text=="Pregunta anterior")
	# Avanzar el tween explícitamente evita que el primer frame de arranque
	# consuma todo el intervalo antes de inicializar la animación.
	g._tween_pregunta.pause()
	g._tween_pregunta.custom_step(0.10)
	revisar("La salida es gradual",g.enunciado_marco.modulate.a>0 and g.enunciado_marco.modulate.a<1)
	g._tween_pregunta.custom_step(0.18)
	revisar("El contenido cambia antes de habilitar respuestas",g.pregunta_actual_id==2 and g.botones.all(func(b):return b.disabled) and not g.cronometro_activo)
	revisar("Las opciones entran escalonadas",g.botones[0].modulate.a>g.botones[3].modulate.a and g.botones[0].modulate.a<1)
	revisar("No se pueden usar comodines durante la entrada",not g._puede_usar_comodin())
	g._tween_pregunta.play()
	await g._tween_pregunta.finished
	revisar("El turno empieza con toda la pregunta visible",not g._transicion_pregunta and not g.peticion_en_curso and g.cronometro_activo and g.botones.all(func(b):return not b.disabled and is_equal_approx(b.modulate.a,1.0)))
	revisar("La animacion no descuenta tiempo de respuesta",is_equal_approx(g.tiempo_restante,g.reglas.LIMITE_TIEMPO))
	siguiente.id=3
	g._mostrar_pregunta_animada(siguiente,75.0,[],["cambio"])
	await create_timer(0.06).timeout
	siguiente=siguiente.duplicate(true)
	siguiente.id=4
	g._mostrar_pregunta_animada(siguiente,75.0,[],["cambio"])
	await g._tween_pregunta.finished
	revisar("Una presentacion nueva cancela la anterior",g.pregunta_actual_id==4 and not g._transicion_pregunta)
	revisar("Cambiar pregunta conserva el tiempo y el uso",is_equal_approx(g.tiempo_restante,75.0) and g._comodines_turno==["cambio"])
	g.pregunta_actual_id=-1
	g.enunciado_marco.modulate.a=0.0
	g.respuestas_grid.modulate.a=0.0
	siguiente.id=5
	g._mostrar_pregunta_animada(siguiente)
	g._tween_pregunta.pause()
	g._tween_pregunta.custom_step(0.01)
	revisar("Primera pregunta entra directamente sin una salida previa",g.pregunta_actual_id==5 and g.enunciado_marco.modulate.a>0.0 and g._transicion_pregunta and not g.cronometro_activo)
	g._tween_pregunta.play()
	await g._tween_pregunta.finished
	print("RESPUESTAS_ANIMADAS_COMPROBACIONES=%d FALLOS=%d"%[total,errores])
	quit(0 if errores==0 else 1)
