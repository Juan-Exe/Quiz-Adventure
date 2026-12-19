extends SceneTree
## Ejecutar: godot --headless --path game --script res://tests/test_combate.gd

var actual: Node
var comprobaciones := 0
var fallos: Array[String] = []

func _initialize() -> void:
	Engine.time_scale = 20.0
	call_deferred("probar")

func comprobar(nombre: String, observado: Variant, esperado: Variant) -> void:
	comprobaciones += 1
	if observado != esperado:
		fallos.append(nombre)
		push_error("%s: observado=%s esperado=%s" % [nombre, observado, esperado])

func nuevo() -> Variant:
	if is_instance_valid(actual):
		actual.queue_free()
		await process_frame
	var g: Variant = load("res://scenes/combate.tscn").instantiate()
	g.set_script(load("res://tests/combate_probe.gd"))
	g.ruta_guardado = "user://test_checkpoint_logica.json"
	g.Guardado.new(g.ruta_guardado).descartar()
	root.add_child(g)
	g.set_process(false)
	g.reglas = load("res://scripts/reglas.gd").new()
	g.add_child(g.reglas)
	g.unidades_vida = g.reglas.unidades_iniciales()
	g.indicador_corazones.configurar(3, g.unidades_vida)
	g.indicador_progreso.configurar(g.reglas.ORDEN_DIFICULTADES, 5)
	g.temas_por_dificultad = {"facil":["prueba"], "intermedio":["prueba"], "dificil":["prueba"], "master":["prueba"]}
	g.tema_actual = "prueba"
	g.pregunta_actual_id = 1
	g.http_request.timeout = g.ESPERA_HTTP
	actual = g
	return g

func probar() -> void:
	for caso in [["facil",4.0,1.5,1,1],["intermedio",6.0,3.5,2,2],["dificil",9.0,6.5,3,3],["master",17.0,14.5,6,6]]:
		var g: Variant = await nuevo()
		g.dificultad_actual = caso[0]
		g.tiempo_restante = 100.0
		g._registrar_acierto()
		comprobar("Acierto rapido " + caso[0], g.puntaje, caso[1])
		comprobar("Saldo por acierto rapido " + caso[0], g.saldo_compra, caso[1])
		g.economia = g.Puntuacion.new()
		g.tiempo_restante = 50.0
		g._registrar_acierto()
		comprobar("Acierto lento " + caso[0], g.puntaje, caso[2])
		comprobar("Saldo por acierto lento " + caso[0], g.saldo_compra, roundi(caso[2]))
		g.economia = g.Puntuacion.new()
		g.economia.acreditar("preparacion",20.5,"preparacion")
		g._registrar_fallo()
		comprobar("Descuento decimal " + caso[0], g.puntaje, 20.5-caso[3])
		comprobar("Descuento decimal del saldo " + caso[0], g.saldo_compra, 21-caso[3])
		comprobar("Dano " + caso[0], g.unidades_vida, 9-caso[4])
		comprobar("HUD de vida " + caso[0], g.indicador_corazones.cuadros, g.unidades_vida)
	var g: Variant = await nuevo()
	g.economia.acreditar("preparacion",0.5,"preparacion")
	g._registrar_fallo()
	comprobar("Suelo de puntuacion",g.puntaje,0.0)
	comprobar("Suelo de saldo",g.saldo_compra,0.0)
	g = await nuevo()
	g.unidades_vida = 1
	g._registrar_fallo()
	await g._avanzar_tras_respuesta()
	comprobar("Perder el ultimo cuadrado agota la vida",g.unidades_vida,0)
	comprobar("Derrota",g.partida_terminada,true)
	comprobar("Titulo derrota",g.titulo_fin.text,"GAME OVER")
	comprobar("Reiniciar disponible",g.pantalla_fin.has_node("Reiniciar"),true)
	comprobar("Menu disponible",g.pantalla_fin.has_node("Menu"),true)
	g = await nuevo()
	var ruta_valida: String = g.ruta_guardado
	g.ruta_guardado="user://sin_carpeta_"+str(Time.get_ticks_usec())+"/checkpoint.json"
	g.unidades_vida=0
	g._game_over()
	comprobar("Fallo de cierre no deja derrota con guardado recuperable",not g.partida_terminada and g.recuperacion.visible and g._accion_reintento=="cierre_derrota",true)
	g.ruta_guardado=ruta_valida
	g._reintentar()
	comprobar("Reintento de cierre confirma derrota sin checkpoint",g.partida_terminada and g.Guardado.new(ruta_valida).cargar().is_empty(),true)
	g = await nuevo()
	g._on_tiempo_agotado()
	g._on_tiempo_agotado()
	await create_timer(0.9).timeout
	comprobar("Tiempo agotado una sola vez",g.fallos_totales,1)
	comprobar("Pregunta vencida excluida",g.ya_usadas_por_combo.get("facil|prueba",[]),[1])
	g = await nuevo()
	g.tiempo_restante = 100.0
	g._registrar_fallo()
	comprobar("Fallo avanza a la siguiente pregunta",g.indicador_progreso.actual,1)
	comprobar("Fallo marca el paso rojo",g.indicador_progreso._resultados.get(0),false)
	g._registrar_fallo()
	comprobar("Segundo fallo avanza otro punto",g.indicador_progreso.actual,2)
	for i in 2:
		g._registrar_acierto()
	await g._completar_bloque()
	comprobar("Cuatro respuestas no completan el bloque",g.dificultad_actual,"facil")
	g._registrar_acierto()
	await g._avanzar_tras_respuesta()
	comprobar("Cinco respuestas abren checkpoint",g._checkpoint_activo and g.checkpoint.visible,true)
	comprobar("Checkpoint no cambia dificultad antes de continuar",g.dificultad_actual,"facil")
	comprobar("Checkpoint bloquea las cuatro respuestas",g.botones.all(func(b):return b.disabled),true)
	comprobar("Checkpoint pausa el reloj",g.cronometro_activo,false)
	var antes: Array=[g.puntaje,g.unidades_vida,g.respondidas_totales,g.solicitudes]
	g._on_tiempo_agotado()
	g._on_respuesta_pressed(0)
	g._procesar_resultado({"correcta":false,"opcion_correcta":"a"})
	await g._avanzar_tras_respuesta()
	comprobar("Checkpoint ignora timeout entradas y transiciones repetidas",[g.puntaje,g.unidades_vida,g.respondidas_totales,g.solicitudes],antes)
	g._continuar_checkpoint()
	g._continuar_checkpoint()
	comprobar("Continuar solo pide una pregunta",g.solicitudes,1)
	comprobar("Avanza a Media",g.dificultad_actual,"intermedio")
	comprobar("Cinco preguntas resueltas completan el bloque",g.respondidas_totales,5)
	comprobar("Cinco posiciones completadas",g.indicador_progreso._resultados.size(),5)
	comprobar("Media empieza en su posicion",g.indicador_progreso.actual,5)
	comprobar("Se conserva el primer fallo",g.indicador_progreso._resultados.get(0),false)
	comprobar("Se conserva el segundo fallo",g.indicador_progreso._resultados.get(1),false)
	comprobar("Un acierto posterior ocupa otro punto",g.indicador_progreso._resultados.get(2),true)
	comprobar("Bloque con fallos no recibe bono limpio",g.puntaje,12.0)
	g._registrar_fallo()
	comprobar("Fallo en Media avanza",g.indicador_progreso.actual,6)
	g._registrar_acierto()
	comprobar("Acierto en Media avanza otro punto",g.indicador_progreso.actual,7)
	g = await nuevo()
	g.temas_por_dificultad = {"facil":["prueba"]}
	g.tiempo_restante = 100.0
	for i in 5:
		g._registrar_acierto()
	await g._completar_bloque()
	g._continuar_checkpoint()
	comprobar("Ruta incompleta sin victoria",g.partida_terminada,false)
	comprobar("Ruta incompleta sin bono final",g.puntaje,25.0)
	comprobar("Falta contenido recuperable",g.recuperacion.visible,true)
	await g._completar_bloque()
	comprobar("Bono de bloque no se duplica",g.puntaje,25.0)
	g.temas_por_dificultad["intermedio"]=["prueba"]
	g.recuperacion.hide()
	await g._completar_bloque()
	g._continuar_checkpoint()
	comprobar("Reanuda bloque pendiente",g.dificultad_actual,"intermedio")
	comprobar("Conserva el puntaje al reanudar",g.puntaje,25.0)
	g = await nuevo()
	for dificultad in g.reglas.ORDEN_DIFICULTADES:
		g.dificultad_actual=dificultad
		g.tiempo_restante=100.0
		for i in 5:
			g._registrar_acierto()
		await g._completar_bloque()
		if g._checkpoint_activo:
			g._continuar_checkpoint()
	comprobar("Victoria completa",g.partida_terminada,true)
	comprobar("Veinte aciertos",g.respondidas_totales,20)
	comprobar("Perfecta 220 puntos",g.puntaje,220.0)
	comprobar("Perfecta 220 de saldo",g.saldo_compra,220.0)
	comprobar("Saldo numerico al terminar",g.saldo_label.text,"220")
	await process_frame
	await process_frame
	var rect_saldo: Rect2=g.indicador_saldo.get_global_rect()
	comprobar("Saldo dentro de la escena",rect_saldo.position.x>=0 and rect_saldo.end.x<=g.size.x and rect_saldo.end.y<=g.size.y,true)
	comprobar("Saldo debajo de las respuestas",rect_saldo.position.y>=g.botones[3].get_global_rect().end.y,true)
	var etiquetas: Array=g.find_children("*","Label",true,false)
	comprobar("Puntos internos sin etiquetas visibles",etiquetas.all(func(l):return not l.text.contains("Puntos de partida") and not l.text.contains("Saldo de compra")),true)
	comprobar("Moneda nativa del HUD inicializada",g.get_node("CapaVida/SaldoCompra/Moneda").get_script()==load("res://scripts/hud/moneda.gd") and g.get_node("CapaVida/SaldoCompra/Moneda").size.x>0,true)
	g._victoria()
	comprobar("Bono final no se duplica",g.puntaje,220.0)
	g = await nuevo()
	g._tipo_peticion="respuesta"
	g.peticion_en_curso=true
	g.cronometro_activo=false
	g.indice_elegido_actual=2
	g.tiempo_restante=100.0
	g._on_request_completed(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray())
	comprobar("Desconexion recuperable",g.recuperacion.visible,true)
	comprobar("Reintenta la misma respuesta",g._accion_reintento,"respuesta")
	comprobar("Conserva seleccion",g.indice_elegido_actual,2)
	comprobar("Sin penalizacion tecnica",[g.puntaje,g.fallos_totales,g.unidades_vida],[0.0,0,9])
	comprobar("Solicitud liberada",g.peticion_en_curso,false)
	comprobar("Espera HTTP limitada",g.http_request.timeout>0,true)
	var pregunta_valida := {"id":1,"tema":"prueba","dificultad":"facil","enunciado":"¿Cuánto es 1 + 1?","respuestas":{"a":"2","b":"3","c":"4","d":"5"}}
	comprobar("Acepta pregunta completa",g._pregunta_valida(pregunta_valida),true)
	for campo in ["id","tema","dificultad","enunciado","respuestas"]:
		var incompleta := pregunta_valida.duplicate(true)
		incompleta.erase(campo)
		comprobar("Rechaza pregunta sin "+campo,g._pregunta_valida(incompleta),false)
	for id_invalido in [-1,0,1.5,"1",true]:
		var invalida := pregunta_valida.duplicate(true)
		invalida["id"]=id_invalido
		comprobar("Rechaza ID invalido "+str(id_invalido),g._pregunta_valida(invalida),false)
	for opcion in ["a","b","c","d"]:
		var incompleta := pregunta_valida.duplicate(true)
		incompleta["respuestas"].erase(opcion)
		comprobar("Rechaza opcion ausente "+opcion,g._pregunta_valida(incompleta),false)
	for cuerpo in ["{}","[]","null","no es json",'{"correcta":"si","opcion_correcta":"a"}', '{"correcta":true,"opcion_correcta":"e"}']:
		g = await nuevo()
		g._tipo_peticion="respuesta"
		g.peticion_en_curso=true
		g._on_request_completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),cuerpo.to_utf8_buffer())
		comprobar("JSON invalido libera " + cuerpo,g.peticion_en_curso,false)
		comprobar("JSON invalido recuperable " + cuerpo,g.recuperacion.visible,true)
		comprobar("JSON invalido sin dano " + cuerpo,g.unidades_vida,9)
	g = await nuevo()
	g.tiempo_restante=100.0
	g.indice_elegido_actual=0
	g._tipo_peticion="respuesta"
	g.peticion_en_curso=true
	var resultado := '{"correcta":true,"opcion_correcta":"a"}'.to_utf8_buffer()
	g._on_request_completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),resultado)
	g._on_request_completed(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),resultado)
	await create_timer(1.5).timeout
	comprobar("Respuesta duplicada puntua una vez",g.puntaje,4.0)
	comprobar("Respuesta duplicada cuenta una vez",g.respondidas_totales,1)
	g = await nuevo()
	for i in 2:
		g._tipo_peticion="pregunta"
		g.peticion_en_curso=true
		g._on_request_completed(HTTPRequest.RESULT_SUCCESS,404,PackedStringArray(),PackedByteArray())
	comprobar("Banco vaciado no genera bucle",g.recuperacion.visible,true)
	g = await nuevo()
	g.temas_por_dificultad.clear()
	for dificultad in g.reglas.ORDEN_DIFICULTADES:
		var http := HTTPRequest.new()
		g.add_child(http)
		g._on_temas_recibidos(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray(),dificultad,http,0)
	comprobar("Fallo inicial no se confunde con banco vacio",g.mensaje_recuperacion.text.contains("conexión"),true)
	comprobar("No inicia una ruta sin conexion",g.solicitudes,0)
	g = await nuevo()
	g.temas_por_dificultad.clear()
	for dificultad in g.reglas.ORDEN_DIFICULTADES:
		var http := HTTPRequest.new()
		g.add_child(http)
		g._on_temas_recibidos(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),"[]".to_utf8_buffer(),dificultad,http,0)
	comprobar("Banco vacio identificado",g.mensaje_recuperacion.text.contains("Faltan preguntas"),true)
	comprobar("Banco vacio sin victoria",g.partida_terminada,false)
	g = await nuevo()
	g.temas_por_dificultad.clear()
	for dificultad in g.reglas.ORDEN_DIFICULTADES:
		var http := HTTPRequest.new()
		g.add_child(http)
		var cuerpo := "[]" if dificultad == "master" else '["prueba"]'
		g._on_temas_recibidos(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),cuerpo.to_utf8_buffer(),dificultad,http,0)
	comprobar("Sin Master se puede iniciar la ruta normal",not g.recuperacion.visible and g.solicitudes==1,true)
	g = await nuevo()
	g.tiempo_restante=100.0
	for i in 5:
		g._registrar_acierto()
	g._completar_bloque()
	g._completar_bloque()
	var limite_aviso:=Time.get_ticks_msec()+5000
	while not g._checkpoint_activo and Time.get_ticks_msec()<limite_aviso:
		await process_frame
	comprobar("Transiciones simultaneas no duplican checkpoint ni bono",g._checkpoint_activo and g._bloques_completados.size()==1 and g.puntaje==25,true)
	# La geometria y las metricas de fuente se comprueban con el nodo real.
	g = await nuevo()
	for texto in ["Respuesta de prueba para Saber Pro. ".repeat(9).left(255),"W".repeat(255)]:
		g._mostrar_pregunta_animada({"id":1,"tema":"prueba","dificultad":"facil","enunciado":"Pregunta de prueba para comprobar la lectura completa.","respuestas":{"a":texto,"b":texto,"c":texto,"d":texto}})
		await process_frame
		await process_frame
		await process_frame
		await process_frame
		for boton in g.botones:
			boton.ajustar_texto()
			var rect: Rect2=boton.get_global_rect()
			comprobar("Opcion larga dentro del ancho",rect.position.x>=0 and rect.end.x<=g.size.x,true)
			comprobar("Opcion larga dentro del alto",rect.position.y>=0 and rect.end.y<=g.size.y,true)
			var fuente: Font=boton.get_theme_font("font")
			var estilo: StyleBox=boton.get_theme_stylebox("normal")
			var medida: Vector2=fuente.get_multiline_string_size(texto,HORIZONTAL_ALIGNMENT_CENTER,boton.size.x-estilo.get_minimum_size().x-24.0,boton.get_theme_font_size("font_size"),-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
			comprobar("Opcion larga se lee completa",medida.y<=boton.size.y-estilo.get_minimum_size().y-12.0,true)
			if medida.y>boton.size.y-estilo.get_minimum_size().y-12.0:
				print({"texto":texto.left(12),"boton":boton.size,"fuente":boton.get_theme_font_size("font_size"),"medida":medida,"estilo":estilo.get_minimum_size()})
	# Verifica el ciclo visible completo de los avisos, sin acelerar los fades.
	g = await nuevo()
	Engine.time_scale=1.0
	await process_frame
	await process_frame
	g.economia.cambiada.connect(g._refrescar_puntos)
	g.economia.movimiento_aplicado.connect(g._mostrar_variacion_monedas)
	g.tiempo_restante=100.0
	g._registrar_acierto()
	comprobar("Acierto muestra mas monedas",g.variacion_saldo.text,"+4")
	var origen_aviso: Vector2=g.variacion_saldo.position
	await create_timer(0.23).timeout
	comprobar("Aviso aparece con fade in",g.variacion_saldo.modulate.a>0.9,true)
	comprobar("Aviso asciende suavemente",g.variacion_saldo.position.y<origen_aviso.y,true)
	await create_timer(1.0).timeout
	comprobar("Aviso termina con fade out",g.variacion_saldo.modulate.a,0.0)
	g._registrar_fallo()
	comprobar("Fallo muestra menos monedas",g.variacion_saldo.text,"−1")
	g.economia.acreditar("bono_prueba",5,"bono")
	comprobar("Bonos en cola sin pisar el fallo",g.variacion_saldo.text,"−1")
	await create_timer(1.1).timeout
	comprobar("Bono aparece despues del aviso anterior",g.variacion_saldo.text,"+5")
	await create_timer(1.1).timeout
	comprobar("Cola termina oculta",g.variacion_saldo.modulate.a,0.0)
	g.economia.penalizar("vaciar",100,"fallo_facil")
	await create_timer(1.1).timeout
	g._registrar_fallo()
	comprobar("Fallo sin saldo sigue mostrando penalizacion",g.variacion_saldo.text,"−1")
	comprobar("Monedas sin deuda ni fracciones",g.saldo_compra,0)
	g.heroe_posicion_original=g.heroe.position
	g.enemigo_posicion_original=g.enemigo.position
	var posicion_saldo: Vector2=g.indicador_saldo.global_position
	g._entrar_en_plano(true)
	await create_timer(0.24).timeout
	comprobar("Moneda no se desplaza con el zoom",g.indicador_saldo.global_position,posicion_saldo)
	comprobar("Moneda sigue visible durante el ataque",g.indicador_saldo.modulate.a,1.0)
	Engine.time_scale=20.0
	print("COMPROBACIONES=%d FALLOS=%d" % [comprobaciones,fallos.size()])
	if not fallos.is_empty():
		print(fallos)
	if is_instance_valid(actual):
		actual.queue_free()
	await process_frame
	quit(0 if fallos.is_empty() else 1)
