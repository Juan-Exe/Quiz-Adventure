extends "res://tests/test_comodines.gd"

func preparar() -> void:
	await nuevo()
	g.tienda.inventario.tutor={"comprados":1,"disponibles":1,"usados":0}
	g._tutor_disponible=true
	g._pregunta_snapshot={"id":123,"version":"b".repeat(32),"tema":"prueba","dificultad":"facil","enunciado":"Pregunta original","respuestas":{"a":"A","b":"B","c":"C","d":"D"}}
	g.tutor_panel.cerrado.connect(g._cerrar_tutor)
	g.tutor_panel.reintentar.connect(g._reintentar_tutor)
	g._refrescar_hud()

func pedir() -> HTTPRequest:
	g._tutor_modo="pista"
	g.cronometro_activo=false
	g.tutor_panel.mostrar("Pista","Preparando…","",false,true)
	var http:=HTTPRequest.new()
	g.add_child(http)
	g._http_tutor=http
	return http

func respuesta() -> Dictionary:
	return {"sesion":g._sesion,"turno":1,"version":"b".repeat(32),"texto":"Relaciona los datos antes de escoger una opción.","origen":"simulado"}

func recibir(datos: Variant, codigo: int=200) -> void:
	var http:=pedir()
	g._on_tutor_recibido(HTTPRequest.RESULT_SUCCESS,codigo,PackedStringArray(),JSON.stringify(datos).to_utf8_buffer(),http,"pista",g._generacion_turno,123)

func probar() -> void:
	await preparar()
	revisar("Icono del tutor comprado esta disponible",not g.barra_comodines.cantidades.tutor.pieza.disabled)
	recibir(respuesta())
	revisar("Pista valida consume una unidad sin cobrar",g.tienda.inventario.tutor.disponibles==0 and g.tienda.inventario.tutor.usados==1 and g.puntaje==0 and g.saldo_compra==0)
	revisar("Consulta y lectura mantienen reloj pausado",g.tutor_panel.abierto() and not g.cronometro_activo and g._pista_tutor_texto.contains("Relaciona"))
	revisar("Texto simulado queda identificado",g.tutor_panel.estado.text.contains("simulada"))
	g._avanzar_reloj(151)
	g._on_respuesta_pressed(0)
	g._on_tiempo_agotado()
	revisar("Lectura no consume tiempo ni resuelve pregunta",g.tiempo_restante==100 and g.respondidas_totales==0 and not g.peticion_en_curso)
	g.tutor_panel.boton_cerrar.pressed.emit()
	revisar("Cerrar pista reanuda mismo reloj",g.cronometro_activo and g.tiempo_restante==100 and not g.tutor_panel.abierto())
	g._usar_comodin("tutor")
	revisar("Releer pista no vuelve a consumir ni consultar",g.tutor_panel.abierto() and not is_instance_valid(g._http_tutor) and g.tienda.inventario.tutor.usados==1)
	g.tutor_panel.boton_cerrar.pressed.emit()
	g._limpiar_comodines_turno()
	revisar("Pregunta nueva no hereda pista",g._pista_tutor_texto.is_empty())
	for cambio in [{"version":"c".repeat(32)},{"turno":2},{"sesion":"0".repeat(32)},{"texto":""},{"origen":"desconocido"}]:
		await preparar()
		var datos:=respuesta()
		datos.merge(cambio,true)
		recibir(datos)
		revisar("Respuesta incoherente conserva unidad: "+str(cambio.keys()),g.tienda.inventario.tutor.disponibles==1 and g.tutor_panel.boton_reintentar.visible and not g.cronometro_activo)
	await preparar()
	recibir({"detail":"Tutor no disponible"},503)
	revisar("Fallo conserva pista y permite reintentar",g.tienda.inventario.tutor.disponibles==1 and g._pista_tutor_texto.is_empty() and g.tutor_panel.boton_reintentar.visible)
	await preparar()
	var viejo:=pedir()
	var generacion: int=g._generacion_turno
	g.tutor_panel.boton_cerrar.pressed.emit()
	g._limpiar_comodines_turno()
	g.pregunta_actual_id=124
	var actual:=pedir()
	g._on_tutor_recibido(HTTPRequest.RESULT_SUCCESS,200,PackedStringArray(),JSON.stringify(respuesta()).to_utf8_buffer(),viejo,"pista",generacion,123)
	revisar("Respuesta antigua no consume ni reemplaza consulta nueva",g._http_tutor==actual and g.tienda.inventario.tutor.disponibles==1 and g._pista_tutor_texto.is_empty())
	g._cancelar_peticion_tutor()
	g.tutor_panel.ocultar()
	g._tutor_modo=""
	g.indice_elegido_actual=0
	g._registrar_uso("mitad")
	g._registrar_uso("mitad")
	g._registrar_acierto()
	g._pregunta_snapshot.enunciado="Texto editado después"
	revisar("Historial conserva copia del contenido jugado",g._historial.size()==1 and g._historial[0].pregunta.enunciado=="Pregunta original" and g._historial[0].seleccion=="a" and g._historial[0].motivo=="acierto")
	revisar("Historial registra tiempo y usos sin duplicarlos",g._historial[0].tiempo==50 and g._historial[0].comodines==["mitad"])
	g.indice_elegido_actual=1
	g._registrar_fallo()
	g.indice_elegido_actual=-1
	g.tiempo_restante=0
	g._registrar_fallo()
	revisar("Historial distingue error seleccionado y tiempo agotado",g._historial[1].motivo=="error" and g._historial[1].seleccion=="b" and g._historial[2].motivo=="tiempo" and g._historial[2].seleccion=="" and g._historial[2].tiempo==150)
	var antiguo: Dictionary=g.Tienda.vacio()
	antiguo.erase("tutor")
	revisar("Inventario antiguo migra sin regalar pistas",g.tienda.restaurar(antiguo) and g.tienda.inventario.tutor.disponibles==0)
	g.queue_free()
	await process_frame
	print("TUTOR_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
