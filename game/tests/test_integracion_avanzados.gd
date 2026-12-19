extends SceneTree
const API := "http://127.0.0.1:8003"
const RUTA := "user://test_avanzados_http.json"
var g: Variant
var total:=0
var errores:=0

func _initialize() -> void:
	Engine.time_scale=20
	call_deferred("probar")

func revisar(nombre: String, condicion: bool) -> void:
	total+=1
	if not condicion:
		errores+=1
		push_error(nombre)

func esperar(condicion: Callable, nombre: String) -> void:
	var hasta:=Time.get_ticks_msec()+13000
	while not condicion.call():
		if Time.get_ticks_msec()>hasta:
			push_error("Tiempo excedido: "+nombre)
			quit(1)
			return
		await process_frame

func peticion(ruta: String, metodo: HTTPClient.Method=HTTPClient.METHOD_GET) -> Dictionary:
	var http:=HTTPRequest.new()
	root.add_child(http)
	http.timeout=3
	if http.request(API+ruta,[],metodo)!=OK:
		quit(1)
		return {}
	var resultado: Array=await http.request_completed
	http.queue_free()
	if resultado[0]!=HTTPRequest.RESULT_SUCCESS or resultado[1]!=200:
		push_error("Usar fixture aislado actualizado en 8003")
		quit(1)
		return {}
	return JSON.parse_string(resultado[3].get_string_from_utf8())

func modo(valor: String) -> void:
	await peticion("/_test/estado/"+valor,HTTPClient.METHOD_POST)

func lista() -> bool:
	return g.cronometro_activo and not g.peticion_en_curso and not is_instance_valid(g._peticion_mitad) and not is_instance_valid(g._peticion_cambio) and not g.recuperacion.visible

func nuevo(recuperar: bool=false) -> void:
	if is_instance_valid(g):
		g.queue_free()
		await process_frame
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url=API
	g.ruta_guardado=RUTA
	g.recuperar_checkpoint=recuperar
	if not recuperar:
		g.Guardado.new(RUTA).descartar()
	root.add_child(g)
	current_scene=g

func responder(indice: int=0, continuar: bool=true) -> void:
	var n: int=g.respondidas_totales
	g._on_respuesta_pressed(indice)
	g._on_respuesta_pressed(indice)
	await esperar(func():return g.respondidas_totales==n+1 and (lista() or g._checkpoint_activo or g.partida_terminada),"respuesta real")
	if continuar and g._checkpoint_activo:
		g.continuar_checkpoint.pressed.emit()
		await esperar(lista,"siguiente bloque")

func comprar(id: String) -> void:
	var hasta:=Time.get_ticks_msec()+650
	while Time.get_ticks_msec()<hasta:
		await process_frame
	g.vista_tienda.tarjetas[id].boton.pressed.emit()

func preparar_cp2() -> void:
	await nuevo()
	await esperar(lista,"inicio")
	for i in 10:
		await responder(0,i<9)

func probar() -> void:
	var estado:=await peticion("/_test/estado")
	if estado.get("aislado")!=true:
		quit(1)
		return
	await modo("normal")
	await preparar_cp2()
	await comprar("escudo")
	await comprar("doble")
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"Dificil")
	g.barra_comodines.cantidades.escudo.pieza.pressed.emit()
	await responder()
	revisar("Escudo persiste tras acierto y nueva pregunta",g._escudo_activo and g.unidades_vida==9 and g.puntaje==69)
	g.barra_comodines.cantidades.doble.pieza.pressed.emit()
	await responder(1)
	revisar("Fallo protegido resta puntos registra rojo y consume escudo",g.unidades_vida==9 and g.puntaje==66 and g.fallos_totales==1 and not g._escudo_activo and g.indicador_progreso._resultados.get(11)==false)
	revisar("Fallo conserva doble pendiente",g._doble_activo and g.tienda.inventario.doble.usados==1)
	g.tiempo_restante=70
	await responder()
	revisar("Doble tardio real suma 14.5 puntos y 15 monedas",g.puntaje==80.5 and g.saldo_compra==70 and not g._doble_activo)
	await responder(1)
	revisar("Fallo posterior vuelve a descontar vida",g.unidades_vida==6 and g.puntaje==77.5 and g.fallos_totales==2)
	await responder(0,false)
	revisar("Fallos protegidos impiden bono limpio",g._checkpoint_activo and g.puntaje==86.5 and g.saldo_compra==76 and not g.economia._eventos.has("bono_bloque:dificil"))
	# Doble permanece pendiente a traves de checkpoint y reapertura.
	await preparar_cp2()
	await comprar("doble")
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"Dificil para doble persistente")
	for i in 4:
		await responder()
	g._usar_comodin("doble")
	await responder(1,false)
	revisar("Checkpoint guarda doble pendiente tras fallo",g._checkpoint_activo and g._doble_activo and g.Guardado.new(RUTA).cargar().efectos_pendientes.doble)
	await nuevo(true)
	await esperar(func():return g._checkpoint_activo,"restaurar doble pendiente")
	revisar("Reapertura no pierde ni repone doble activado",g._doble_activo and g.tienda.inventario.doble.disponibles==0 and g.tienda.inventario.doble.usados==1)
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"Master con doble pendiente")
	var puntos: float=g.puntaje
	await responder()
	revisar("Master aplica 32 base y un solo bono rapido",g.puntaje==puntos+33 and not g._doble_activo)
	# Combinacion completa: escudo guardado, doble, mitad, congelar y cambiar.
	await preparar_cp2()
	for id in ["escudo","doble","mitad","congelar"]:
		await comprar(id)
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"Dificil para escudo persistente")
	for i in 4:
		await responder()
	g._usar_comodin("escudo")
	await responder(0,false)
	revisar("Checkpoint guarda escudo no consumido",g._escudo_activo and g._guardado_listo and g.Guardado.new(RUTA).cargar().efectos_pendientes.escudo)
	await comprar("cambiar")
	await nuevo(true)
	await esperar(func():return g._checkpoint_activo,"restaurar escudo y compras")
	revisar("Reapertura conserva proteccion y compra de cambio",g._escudo_activo and g.tienda.inventario.escudo.usados==1 and g.tienda.inventario.cambiar.disponibles==1)
	var corrupto: Dictionary=g._datos_checkpoint()
	corrupto.inventario.escudo.usados=0
	corrupto.inventario.escudo.disponibles=1
	revisar("Guardado rechaza efecto sin activacion correspondiente",not g.Guardado.validar(corrupto))
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"Master para cambio")
	g._usar_comodin("doble")
	g._usar_comodin("mitad")
	await esperar(func():return g._mitad_aplicada,"mitad previa")
	g._usar_comodin("congelar")
	g.tiempo_restante=70.25
	var id_original: int=g.pregunta_actual_id
	var estado_previo:=await peticion("/_test/estado")
	for fallo in ["offline","json_invalido","sin_respuesta","sin_alternativa"]:
		await modo(fallo)
		var congelacion: float=g._congelacion_restante
		g._usar_comodin("cambiar")
		g._usar_comodin("cambiar")
		g._on_respuesta_pressed(0)
		var resultados: Array[int]=[]
		g._peticion_cambio.request_completed.connect(func(resultado,_codigo,_cabeceras,_cuerpo):resultados.append(resultado),CONNECT_ONE_SHOT)
		await esperar(func():return lista(),"fallo de cambio "+fallo)
		revisar("Cambio fallido conserva pregunta tiempo y unidad: "+fallo,g.pregunta_actual_id==id_original and absf(g.tiempo_restante-70.25)<0.6 and g.tienda.inventario.cambiar.disponibles==1 and g._mitad_aplicada and g._escudo_activo and g._doble_activo and absf(g._congelacion_restante-congelacion)<0.6)
		if fallo=="sin_respuesta":
			revisar("Timeout de cambio es real y acotado",resultados==[HTTPRequest.RESULT_TIMEOUT])
		await modo("normal")
	var intentos: int=g.respondidas_totales
	var saldo: int=g.saldo_compra
	puntos=g.puntaje
	g.barra_comodines.cantidades.cambiar.pieza.pressed.emit()
	await esperar(func():return lista() and g.pregunta_actual_id!=id_original,"cambio exitoso real")
	revisar("Cambio conserva tema dificultad tiempo puntos y progreso",g.dificultad_actual=="master" and g.tema_actual=="prueba" and absf(g.tiempo_restante-70.25)<0.6 and g.puntaje==puntos and g.saldo_compra==saldo and g.respondidas_totales==intentos)
	revisar("Cambio descuenta una unidad y excluye pregunta anterior",g.tienda.inventario.cambiar.disponibles==0 and g.tienda.inventario.cambiar.usados==1 and id_original in g.ya_usadas_por_combo[g._clave_combo()])
	revisar("Cambio limpia efectos locales y conserva protecciones pendientes",g._congelacion_restante==0 and not g._mitad_aplicada and g._opciones_eliminadas.is_empty() and g._escudo_activo and g._doble_activo and g.botones.all(func(b):return not b.disabled))
	var estado_posterior:=await peticion("/_test/estado")
	revisar("Cambiar no envia respuestas falsas",estado_posterior.intentos==estado_previo.intentos)
	await responder(1)
	revisar("Fallo tras cambiar aplica escudo y conserva doble",g.unidades_vida==9 and not g._escudo_activo and g._doble_activo and g.fallos_totales==1)
	await responder()
	revisar("Acierto tras cambiar aplica doble una sola vez",not g._doble_activo and g.puntaje==137)
	for i in 3:
		await responder()
	revisar("Cierre de Master sin bonos limpios por fallo protegido",g.partida_terminada and g.puntaje==188 and not g.economia._eventos.has("bono_bloque:master") and not g.economia._eventos.has("bono_partida_perfecta") and g.Guardado.new(RUTA).cargar().is_empty())
	g.queue_free()
	await process_frame
	print("INTEGRACION_AVANZADOS_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
