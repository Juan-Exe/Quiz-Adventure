extends "res://tests/test_comodines.gd"

func preparar() -> void:
	await nuevo()
	for id in ["escudo","doble","cambiar"]:
		g.tienda.inventario[id]={"comprados":1,"disponibles":1,"usados":0}
	g._refrescar_hud()

func candidata() -> Dictionary:
	return {"id":124,"tema":"prueba","dificultad":"facil","enunciado":"Pregunta distinta","respuestas":{"a":"A","b":"B","c":"C","d":"D"}}

func preparar_cambio() -> HTTPRequest:
	var http:=HTTPRequest.new()
	g.add_child(http)
	g._peticion_cambio=http
	g.cronometro_activo=false
	for b in g.botones:
		b.disabled=true
	return http

func recibir_cambio(datos: Variant, codigo: int=200, resultado: int=HTTPRequest.RESULT_SUCCESS) -> void:
	var http:=preparar_cambio()
	g._on_cambio_recibido(resultado,codigo,PackedStringArray(),JSON.stringify(datos).to_utf8_buffer(),http,g._generacion_turno,g.pregunta_actual_id)

func efectos_previos() -> void:
	g._usar_comodin("escudo")
	g._usar_comodin("doble")
	g._usar_comodin("congelar")
	g._avanzar_reloj(23)
	g._mitad_aplicada=true
	g._opciones_eliminadas.assign([1,2])
	for i in [1,2]:
		g.botones[i].modulate=Color(0.65,0.73,0.73,0.28)

func probar() -> void:
	await preparar()
	revisar("Nuevos iconos comprados habilitados",not g.barra_comodines.cantidades.escudo.pieza.disabled and not g.barra_comodines.cantidades.doble.pieza.disabled and not g.barra_comodines.cantidades.cambiar.pieza.disabled)
	g.barra_comodines.cantidades.escudo.pieza.pressed.emit()
	revisar("Escudo se activa una sola vez sin cobrar",g._escudo_activo and g.tienda.inventario.escudo.disponibles==0 and g.tienda.inventario.escudo.usados==1 and g.saldo_compra==0)
	g._usar_comodin("escudo")
	g._registrar_acierto()
	g._limpiar_comodines_turno()
	revisar("Acierto y cambio de turno conservan escudo",g._escudo_activo and g.puntaje==4 and g.estado_comodin.text.contains("Escudo activo"))
	g._on_tiempo_agotado()
	g._on_tiempo_agotado()
	await process_frame
	revisar("Timeout protegido registra fallo sin dano ni duplicacion",g.unidades_vida==9 and g.fallos_totales==1 and g.respondidas_totales==2 and g.puntaje==3 and not g._escudo_activo and g._escudo_absorbio_turno)
	revisar("Fallo protegido conserva su punto rojo",g.indicador_progreso._resultados.get(1)==false)
	g._registrar_fallo()
	revisar("Siguiente fallo vuelve a causar dano",g.unidades_vida==8 and g.puntaje==2 and g.fallos_totales==2)
	for caso in [["facil",7.0,4.5,4.0],["intermedio",11.0,8.5,6.0],["dificil",17.0,14.5,9.0],["master",33.0,30.5,17.0]]:
		await preparar()
		g.dificultad_actual=caso[0]
		g._usar_comodin("doble")
		g._usar_comodin("doble")
		g._registrar_fallo()
		revisar("Fallo conserva doble: "+caso[0],g._doble_activo and g.tienda.inventario.doble.usados==1)
		g._limpiar_comodines_turno()
		g._registrar_acierto()
		revisar("Doble rapido solo multiplica base: "+caso[0],g.puntaje==caso[1] and g.saldo_compra==roundi(caso[1]) and not g._doble_activo)
		g._registrar_acierto()
		revisar("Siguiente acierto no repite doble: "+caso[0],g.puntaje==caso[1]+caso[3])
		await preparar()
		g.dificultad_actual=caso[0]
		g.tiempo_restante=70
		g._usar_comodin("doble")
		g._registrar_acierto()
		revisar("Doble tardio conserva ajuste de tiempo: "+caso[0],g.puntaje==caso[2] and g.saldo_compra==roundi(caso[2]))
	for bloqueo in ["checkpoint","resuelta","peticion","terminada","tiempo","agotado"]:
		await preparar()
		match bloqueo:
			"checkpoint":g._checkpoint_activo=true
			"resuelta":g._resolucion_iniciada=true
			"peticion":g.peticion_en_curso=true
			"terminada":g.partida_terminada=true
			"tiempo":g.cronometro_activo=false
			"agotado":g.tiempo_restante=0
		for id in ["escudo","doble","cambiar"]:
			g._usar_comodin(id)
		revisar("Nuevos comodines bloqueados fuera de turno: "+bloqueo,not g._escudo_activo and not g._doble_activo and not is_instance_valid(g._peticion_cambio) and g.tienda.inventario.cambiar.disponibles==1)
	for cambio in [{"id":123},{"tema":"otro"},{"dificultad":"dificil"},{"respuestas":{}},{"id":125}]:
		await preparar()
		efectos_previos()
		g.ya_usadas_por_combo={"facil|prueba":[125]}
		var datos:=candidata()
		datos.merge(cambio,true)
		recibir_cambio(datos)
		revisar("Cambio invalido preserva pregunta efectos e inventario: "+str(cambio.keys()),g.pregunta_actual_id==123 and g.cronometro_activo and g.tiempo_restante==100 and g.tienda.inventario.cambiar.disponibles==1 and g._escudo_activo and g._doble_activo and g._congelacion_restante==7 and g._mitad_aplicada and g.botones[1].disabled and not g.botones[0].disabled)
	for fallo in [[404,HTTPRequest.RESULT_SUCCESS],[503,HTTPRequest.RESULT_SUCCESS],[0,HTTPRequest.RESULT_TIMEOUT]]:
		await preparar()
		efectos_previos()
		recibir_cambio({},fallo[0],fallo[1])
		revisar("Fallo de cambio no consume ni resetea efectos: "+str(fallo),g.cronometro_activo and g.pregunta_actual_id==123 and g.tienda.inventario.cambiar.disponibles==1 and g._congelacion_restante==7 and g._escudo_activo and g._doble_activo)
	await preparar()
	g.tiempo_restante=75.25
	efectos_previos()
	var http:=preparar_cambio()
	g._on_respuesta_pressed(0)
	g._on_tiempo_agotado()
	g._avanzar_reloj(10)
	revisar("Solicitud de cambio bloquea respuesta timeout y reloj",g.respondidas_totales==0 and g.unidades_vida==9 and g.tiempo_restante==75.25 and g._congelacion_restante==7)
	g._on_cambio_recibido(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify(candidata()).to_utf8_buffer(),http,g._generacion_turno,123)
	var hasta:=Time.get_ticks_msec()+2000
	while g.pregunta_actual_id!=124 and Time.get_ticks_msec()<hasta:
		await process_frame
	revisar("Cambio exitoso mantiene tiempo y no resuelve pregunta",g.pregunta_actual_id==124 and g.tiempo_restante==75.25 and g.respondidas_totales==0 and g.puntaje==0 and g.saldo_compra==0 and g.unidades_vida==9)
	revisar("Cambio exitoso consume una unidad y excluye anterior",g.tienda.inventario.cambiar.disponibles==0 and g.tienda.inventario.cambiar.usados==1 and 123 in g.ya_usadas_por_combo["facil|prueba"])
	revisar("Cambio limpia mitad y congelacion",not g._mitad_aplicada and g._opciones_eliminadas.is_empty() and g._congelacion_restante==0 and g.botones.all(func(b):return not b.disabled and b.modulate==Color.WHITE))
	revisar("Cambio conserva escudo y doble pendientes",g._escudo_activo and g._doble_activo and g.estado_comodin.text.contains("Escudo activo") and g.estado_comodin.text.contains("Doble puntos activo"))
	await preparar()
	var vieja:=preparar_cambio()
	var generacion: int=g._generacion_turno
	g._limpiar_comodines_turno()
	g.pregunta_actual_id=126
	var nueva:=preparar_cambio()
	g._on_cambio_recibido(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify(candidata()).to_utf8_buffer(),vieja,generacion,123)
	revisar("Respuesta antigua no reemplaza turno posterior",g._peticion_cambio==nueva and g.pregunta_actual_id==126 and g.tienda.inventario.cambiar.disponibles==1 and not g.cronometro_activo)
	g._escudo_activo=true
	g._doble_activo=true
	g._cerrar_partida("derrota")
	revisar("Cierre limpia tambien efectos persistentes",not g._escudo_activo and not g._doble_activo and not is_instance_valid(g._peticion_cambio))
	g.queue_free()
	await process_frame
	print("COMODINES_AVANZADOS_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
