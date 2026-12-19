extends SceneTree
var g: Variant
var total := 0
var errores := 0

func _initialize() -> void:
	Engine.time_scale=20
	call_deferred("probar")

func revisar(nombre: String, condicion: bool) -> void:
	total+=1
	if not condicion:
		errores+=1
		push_error(nombre)

func nuevo() -> void:
	if is_instance_valid(g):
		g.queue_free()
		await process_frame
	g=load("res://scenes/combate.tscn").instantiate()
	g.set_script(load("res://tests/combate_probe.gd"))
	g.ruta_guardado="user://test_comodines_logica.json"
	g.base_url="http://127.0.0.1:1"
	root.add_child(g)
	g.set_process(false)
	g.reglas=g.Reglas.new()
	g.add_child(g.reglas)
	g.unidades_vida=9
	g.indicador_corazones.configurar(3,9)
	g.indicador_progreso.configurar(g.reglas.ORDEN_DIFICULTADES,5)
	g.temas_por_dificultad={"facil":["prueba"],"intermedio":["prueba"],"dificil":["prueba"],"master":["prueba"]}
	g.tema_actual="prueba"
	g.pregunta_actual_id=123
	g.tiempo_restante=100
	g.cronometro_activo=true
	g.tienda.inventario.mitad={"comprados":2,"disponibles":2,"usados":0}
	g.tienda.inventario.congelar={"comprados":1,"disponibles":1,"usados":0}
	g.barra_comodines.uso_solicitado.connect(g._usar_comodin)
	for b in g.botones:
		b.disabled=false
	g._refrescar_hud()

func preparar_peticion() -> HTTPRequest:
	var http:=HTTPRequest.new()
	g.add_child(http)
	g._peticion_mitad=http
	g.cronometro_activo=false
	for b in g.botones:
		b.disabled=true
	return http

func recibir(datos: Variant, codigo: int=200) -> void:
	var http:=preparar_peticion()
	g._on_mitad_recibida(HTTPRequest.RESULT_SUCCESS,codigo,PackedStringArray(),JSON.stringify(datos).to_utf8_buffer(),http,g._generacion_turno,g.pregunta_actual_id)

func probar() -> void:
	await nuevo()
	revisar("Iconos comprados son botones utilizables",not g.barra_comodines.cantidades.mitad.pieza.disabled and not g.barra_comodines.cantidades.congelar.pieza.disabled)
	g.barra_comodines.cantidades.congelar.pieza.pressed.emit()
	revisar("Congelar consume una unidad",g.tienda.inventario.congelar.disponibles==0 and g.tienda.inventario.congelar.usados==1 and g._congelacion_restante==30)
	revisar("Congelar no altera puntos vida progreso ni tiempo",g.tiempo_restante==100 and g.puntaje==0 and g.saldo_compra==0 and g.unidades_vida==9 and g.respondidas_totales==0)
	revisar("Indicador informa congelacion",g.estado_comodin.text.contains("30 s"))
	g._avanzar_reloj(7)
	g._usar_comodin("congelar")
	revisar("Pulsacion repetida no extiende congelacion",g._congelacion_restante==23 and g.tiempo_restante==100)
	g._on_tiempo_agotado()
	revisar("No expira durante congelacion",g.respondidas_totales==0 and g.unidades_vida==9)
	g._avanzar_reloj(22.5)
	revisar("Pregunta conserva tiempo durante los 30 segundos",g._congelacion_restante==0.5 and g.tiempo_restante==100)
	g._avanzar_reloj(0.75)
	revisar("Fin de congelacion descuenta solo sobrante del frame",g._congelacion_restante==0 and g.tiempo_restante==99.75)
	revisar("Al terminar desaparece el aviso",g.estado_comodin.text.is_empty())
	await nuevo()
	g.tiempo_restante=70
	g._usar_comodin("congelar")
	g._avanzar_reloj(30)
	g._registrar_acierto()
	revisar("Congelar no cambia el ajuste de puntos por respuesta lenta",g.tiempo_restante==70 and g.puntaje==1.5)
	await nuevo()
	g._usar_comodin("congelar")
	g.indice_elegido_actual=0
	g._enviar_respuesta()
	g.http_request.cancel_request()
	revisar("Responder termina congelacion inmediatamente",g._congelacion_restante==0 and not g.cronometro_activo)
	g.peticion_en_curso=false
	g._tipo_peticion=""
	g._mostrar_pregunta_animada({"id":124,"enunciado":"Otra pregunta","respuestas":{"a":"A","b":"B","c":"C","d":"D"}})
	var limite := Time.get_ticks_msec()+2000
	while g.pregunta_actual_id!=124 and Time.get_ticks_msec()<limite:
		await process_frame
	revisar("Pregunta siguiente arranca con 150 y sin congelacion",g.pregunta_actual_id==124 and g.tiempo_restante==150 and g._congelacion_restante==0)
	for bloqueo in ["checkpoint","resuelta","peticion","terminada","tiempo","agotado"]:
		await nuevo()
		match bloqueo:
			"checkpoint":g._checkpoint_activo=true
			"resuelta":g._resolucion_iniciada=true
			"peticion":g.peticion_en_curso=true
			"terminada":g.partida_terminada=true
			"tiempo":g.cronometro_activo=false
			"agotado":g.tiempo_restante=0
		g._usar_comodin("congelar")
		g._usar_comodin("mitad")
		revisar("Sin uso fuera de turno valido: "+bloqueo,g.tienda.inventario.congelar.disponibles==1 and g.tienda.inventario.mitad.disponibles==2 and not is_instance_valid(g._peticion_mitad))
	await nuevo()
	recibir({"id":123,"opciones_eliminadas":["b","d"]})
	revisar("50/50 deja dos opciones disponibles",g.botones.filter(func(b):return not b.disabled).size()==2 and not g.botones[0].disabled and not g.botones[2].disabled)
	revisar("50/50 consume una unidad al aplicar",g.tienda.inventario.mitad.disponibles==1 and g.tienda.inventario.mitad.usados==1)
	revisar("50/50 no cambia tiempo puntos vida ni progreso",g.tiempo_restante==100 and g.puntaje==0 and g.saldo_compra==0 and g.unidades_vida==9 and g.respondidas_totales==0 and g.cronometro_activo)
	g._on_respuesta_pressed(1)
	revisar("Opcion eliminada no admite seleccion programatica",g.indice_elegido_actual==-1 and not g.peticion_en_curso)
	g._usar_comodin("mitad")
	revisar("No se repite 50/50 sobre la misma pregunta",g.tienda.inventario.mitad.disponibles==1 and not is_instance_valid(g._peticion_mitad))
	g._limpiar_comodines_turno()
	revisar("Cambio de turno limpia opciones y estado local",not g._mitad_aplicada and g._opciones_eliminadas.is_empty() and g.botones.all(func(b):return b.modulate==Color.WHITE))
	for datos in [{}, {"id":124,"opciones_eliminadas":["a","b"]}, {"id":true,"opciones_eliminadas":["a","b"]}, {"id":123,"opciones_eliminadas":["b","b"]}, {"id":123,"opciones_eliminadas":["b","z"]}, {"id":123,"opciones_eliminadas":["b"]}, {"id":123,"opciones_eliminadas":"bd"}]:
		await nuevo()
		recibir(datos)
		revisar("Respuesta invalida no consume y reanuda turno "+str(datos),g.tienda.inventario.mitad.disponibles==2 and g.cronometro_activo and g.botones.all(func(b):return not b.disabled))
	await nuevo()
	recibir({},503)
	revisar("Fallo de servidor no consume 50/50",g.tienda.inventario.mitad.disponibles==2 and g.cronometro_activo and not is_instance_valid(g._peticion_mitad))
	await nuevo()
	var http:=preparar_peticion()
	g._on_mitad_recibida(HTTPRequest.RESULT_TIMEOUT,0,PackedStringArray(),PackedByteArray(),http,g._generacion_turno,123)
	revisar("Timeout de 50/50 conserva pregunta e inventario",g.pregunta_actual_id==123 and g.tienda.inventario.mitad.disponibles==2 and g.cronometro_activo)
	await nuevo()
	var viejo:=preparar_peticion()
	var generacion: int=g._generacion_turno
	g._limpiar_comodines_turno()
	g.pregunta_actual_id=124
	var nueva:=preparar_peticion()
	g._on_mitad_recibida(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),'{"id":123,"opciones_eliminadas":["b","d"]}'.to_utf8_buffer(),viejo,generacion,123)
	revisar("Respuesta antigua no consume ni cambia peticion nueva",g._peticion_mitad==nueva and g.tienda.inventario.mitad.disponibles==2 and not g.cronometro_activo and g._opciones_eliminadas.is_empty())
	await nuevo()
	g._usar_comodin("congelar")
	g._avanzar_reloj(7)
	preparar_peticion()
	g._avanzar_reloj(10)
	revisar("Espera de API pausa tambien el efecto de congelacion",g._congelacion_restante==23 and g.tiempo_restante==100)
	# Se usa la peticion ya pendiente, como lo hace el callback real.
	var pendiente: HTTPRequest=g._peticion_mitad
	g._on_mitad_recibida(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),'{"id":123,"opciones_eliminadas":["b","c"]}'.to_utf8_buffer(),pendiente,g._generacion_turno,123)
	revisar("Ambos comodines se combinan sin alterar duracion",g._congelacion_restante==23 and g._mitad_aplicada and g.tienda.inventario.congelar.usados==1 and g.tienda.inventario.mitad.usados==1)
	g._cerrar_partida("derrota")
	revisar("Cerrar termina todos los efectos y bloquea iconos",g._congelacion_restante==0 and not g._mitad_aplicada and g.barra_comodines.cantidades.congelar.pieza.disabled)
	g.queue_free()
	await process_frame
	print("COMODINES_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
