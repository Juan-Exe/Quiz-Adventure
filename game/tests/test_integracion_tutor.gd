extends "res://tests/test_integracion_comodines.gd"

func resolver(indice: int=0) -> void:
	var n: int=g.respondidas_totales
	g._on_respuesta_pressed(indice)
	await esperar(func():return g.respondidas_totales==n+1 and (lista() or g._checkpoint_activo or g.partida_terminada),"resolver turno tutor")

func continuar() -> void:
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"continuar para tutor")

func abrir_pista() -> void:
	g.barra_comodines.cantidades.tutor.pieza.pressed.emit()
	await esperar(func():return not is_instance_valid(g._http_tutor),"respuesta de pista")

func cerrar() -> void:
	g.tutor_panel.boton_cerrar.pressed.emit()

func probar() -> void:
	var estado:=await peticion("/_test/estado")
	if estado.get("aislado")!=true:
		quit(1)
		return
	await modo("normal")
	await nuevo()
	await esperar(lista,"inicio tutor")
	for i in 5:
		await resolver()
	revisar("Pista bloqueada antes de terminar Media",g.vista_tienda.tarjetas.tutor.boton.disabled and g.vista_tienda.tarjetas.tutor.boton.text=="Tras Media")
	await continuar()
	for i in 5:
		await resolver()
	await esperar(func():return g._tutor_disponible,"estado de tutor")
	revisar("Checkpoint guarda diez preguntas con sus versiones",g._historial.size()==10 and g._historial[0].pregunta.version.length()==32 and g.Guardado.new(g.ruta_guardado).cargar().historial.size()==10)
	await modo("tutor_no_config")
	g._cargar_estado_tutor()
	await esperar(func():return not g._estado_tutor_en_curso,"tutor no configurado")
	revisar("Tienda no cobra por servicio no disponible",g.vista_tienda.tarjetas.tutor.boton.disabled and g.vista_tienda.tarjetas.tutor.boton.text=="No disponible" and g.saldo_compra==60)
	await modo("normal")
	g._cargar_estado_tutor()
	await esperar(func():return g._tutor_disponible,"tutor disponible")
	await comprar("tutor")
	revisar("Compra de pista usa diez monedas una sola vez",g.saldo_compra==50 and g.puntaje==60 and g.tienda.inventario.tutor.disponibles==1)
	await nuevo(true)
	await esperar(func():return g._checkpoint_activo and g._tutor_disponible,"recuperar pista e historial")
	revisar("Recuperacion conserva historial y compra",g._historial.size()==10 and g.tienda.inventario.tutor.disponibles==1 and g.saldo_compra==50)
	await continuar()
	for fallo in ["tutor_offline","tutor_json"]:
		await modo(fallo)
		var tiempo: float=g.tiempo_restante
		await abrir_pista()
		revisar("Fallo de tutor no consume: "+fallo,g.tutor_panel.abierto() and not g.cronometro_activo and g.tienda.inventario.tutor.disponibles==1 and g.saldo_compra==50 and g.tiempo_restante==tiempo and g.tutor_panel.boton_reintentar.visible)
		cerrar()
	await modo("normal")
	await abrir_pista()
	revisar("Pista valida se identifica como simulacion de pruebas",g._pista_tutor_texto.length()>20 and g.tutor_panel.estado.text.contains("simulada") and g.tienda.inventario.tutor.usados==1)
	revisar("Activar pista no vuelve a cobrar ni resolver",g.saldo_compra==50 and g.puntaje==60 and g.respondidas_totales==10 and not g.cronometro_activo)
	var tiempo: float=g.tiempo_restante
	await create_timer(20).timeout
	g._on_respuesta_pressed(0)
	g._on_tiempo_agotado()
	revisar("Leer pista mantiene reloj y pregunta pausados",g.tiempo_restante==tiempo and g.respondidas_totales==10 and g.unidades_vida==9)
	cerrar()
	revisar("Cerrar pista reanuda el mismo tiempo",g.cronometro_activo and g.tiempo_restante==tiempo)
	await abrir_pista()
	revisar("Releer no genera una segunda consulta ni consume otra unidad",not is_instance_valid(g._http_tutor) and g.tienda.inventario.tutor.usados==1 and g.saldo_compra==50)
	cerrar()
	await resolver()
	revisar("Registro incluye la pista en el turno real",g._historial.size()==11 and "tutor" in g._historial[10].comodines and g._pista_tutor_texto.is_empty())
	for i in 9:
		await resolver()
		if g._checkpoint_activo:
			await continuar()
	revisar("Victoria conserva recorrido completo sin errores inventados",g.partida_terminada and g._historial.size()==20 and g.fallos_totales==0)
	var saldo: int=g.saldo_compra
	g.get_node("PantallaFin/Tutor").pressed.emit()
	await esperar(func():return not is_instance_valid(g._http_tutor),"resumen de victoria")
	revisar("Resumen cubre del primer al ultimo turno",g.tutor_panel.contenido.text.contains("Pregunta 1 · Acierto") and g.tutor_panel.contenido.text.contains("Pregunta 20 · Acierto"))
	revisar("Resumen final es gratuito e independiente de inventario",g.saldo_compra==saldo and g.tienda.inventario.tutor.usados==1)
	cerrar()
	await modo("tutor_offline")
	g.get_node("PantallaFin/Tutor").pressed.emit()
	await esperar(func():return not is_instance_valid(g._http_tutor),"resumen no disponible")
	revisar("Fallo de resumen conserva resultado factual y reintento",g.tutor_panel.contenido.text.contains("Aciertos: 20") and g.tutor_panel.boton_reintentar.visible and g.saldo_compra==saldo)
	await modo("normal")
	g.tutor_panel.boton_reintentar.pressed.emit()
	await esperar(func():return not is_instance_valid(g._http_tutor),"reintentar resumen")
	revisar("Reintento recupera la devolucion de la misma sesion",g.tutor_panel.contenido.text.contains("Pregunta 20 · Acierto") and g.saldo_compra==saldo)
	cerrar()
	# Derrota temprana controlada, sin checkpoint ni compra de pista.
	await nuevo()
	await esperar(lista,"derrota temprana")
	g.unidades_vida=1
	await resolver(1)
	g.get_node("PantallaFin/Tutor").pressed.emit()
	await esperar(func():return not is_instance_valid(g._http_tutor),"devolucion tras derrota")
	revisar("Tutor final disponible sin comprar ni alcanzar checkpoint",g.partida_terminada and g._historial.size()==1 and g.tienda.inventario.tutor.comprados==0 and g.tutor_panel.contenido.text.contains("Respuesta incorrecta"))
	cerrar()
	await nuevo()
	await esperar(lista,"timeout temprano")
	g.unidades_vida=1
	g.tiempo_restante=0.01
	await esperar(func():return g.partida_terminada,"derrota por tiempo")
	g.get_node("PantallaFin/Tutor").pressed.emit()
	await esperar(func():return not is_instance_valid(g._http_tutor),"resumen de timeout")
	revisar("Tutor distingue tiempo agotado de opcion incorrecta",g._historial[0].motivo=="tiempo" and g._historial[0].seleccion=="" and g.tutor_panel.contenido.text.contains("Tiempo agotado"))
	g.queue_free()
	await process_frame
	print("INTEGRACION_TUTOR_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
