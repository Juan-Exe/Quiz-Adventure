extends "res://tests/test_integracion_tutor.gd"
## Fixture SQLite en 8003. Admite preparar/recuperar en procesos separados.
const RUTA_RECUPERACION := "user://test_recuperacion_tutor.json"
const RUTA_META := "user://test_recuperacion_tutor_meta.json"

func nuevo(recuperar: bool=false) -> void:
	if is_instance_valid(g):
		g.queue_free()
		await process_frame
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url=API
	g.ruta_guardado=RUTA_RECUPERACION
	g.recuperar_checkpoint=recuperar
	if not recuperar:
		g.Guardado.new(RUTA_RECUPERACION).descartar()
	root.add_child(g)
	current_scene=g

func datos_http(ruta: String, metodo: HTTPClient.Method, datos: Dictionary={}, token: String="") -> Dictionary:
	var http:=HTTPRequest.new()
	root.add_child(http)
	http.timeout=3
	var cuerpo: String="" if metodo==HTTPClient.METHOD_GET else JSON.stringify(datos)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not token.is_empty():
		headers.append("Authorization: Bearer " + token)
	if http.request(API+ruta,headers,metodo,cuerpo)!=OK:
		quit(1)
		return {}
	var respuesta: Array=await http.request_completed
	http.queue_free()
	if respuesta[0]!=HTTPRequest.RESULT_SUCCESS or respuesta[1]!=200:
		push_error("No se pudo preparar la pregunta de regresion en el fixture")
		quit(1)
		return {}
	return JSON.parse_string(respuesta[3].get_string_from_utf8())

func preparar_recuperacion() -> Dictionary:
	await nuevo()
	await esperar(lista,"inicio de regresion")
	for i in 10:
		await resolver()
		if g._checkpoint_activo and i<9:
			await continuar()
	await esperar(func():return g._tutor_disponible,"tutor en checkpoint 2")
	await comprar("tutor")
	var meta: Dictionary={"sesion":g._sesion,"saldo":g.saldo_compra,"puntaje":g.puntaje,"vida":g.unidades_vida}
	var guardado: Dictionary=g.Guardado.new(RUTA_RECUPERACION).cargar()
	revisar("CP2 confirma compra e historial antes de usar la pista",guardado.historial.size()==10 and guardado.inventario.tutor.disponibles==1 and meta.saldo==50)
	await continuar()
	meta.version_previa=g._pregunta_snapshot.version
	var tiempo: float=g.tiempo_restante
	await abrir_pista()
	revisar("Primera pista responde y consume exactamente un uso",not g._pista_tutor_texto.is_empty() and g.tienda.inventario.tutor.usados==1 and g.tienda.inventario.tutor.disponibles==0)
	revisar("Primera pista pausa lectura sin cobrar otra vez",not g.cronometro_activo and g.tiempo_restante==tiempo and g.saldo_compra==meta.saldo)
	# Editar solo la pregunta jugada hace determinista el cambio de version:
	# si vuelve a salir el mismo id, su version sera nueva; cualquier otro id ya es distinto.
	# Se modifica exclusivamente el fixture, nunca el banco habitual.
	var ruta: String="/preguntas/%d" % g.pregunta_actual_id
	var autor := await datos_http("/acceso/inicio", HTTPClient.METHOD_POST,
		{"correo":"fixture@example.org", "clave":"solo-fixture-aislado"})
	var pregunta:=await datos_http(ruta,HTTPClient.METHOD_GET,{},autor.token)
	var cambios: Dictionary={}
	for campo in ["competencia","tema_id","capacidad","explicacion","dificultad","enunciado","respuesta_a","respuesta_b","respuesta_c","respuesta_d","correcta"]:
		cambios[campo]=pregunta[campo]
	cambios.tema_id = int(cambios.tema_id)
	cambios.enunciado+=" Versión actualizada para la prueba de recuperación."
	await datos_http(ruta,HTTPClient.METHOD_PUT,cambios,autor.token)
	var archivo:=FileAccess.open(RUTA_META,FileAccess.WRITE)
	if archivo==null:
		push_error("No se pudo guardar el contexto exclusivo de la prueba")
		quit(1)
		return {}
	archivo.store_string(JSON.stringify(meta))
	archivo.close()
	# Se cierra con la pista abierta: su consumo no pertenece al checkpoint anterior.
	return meta

func verificar_recuperacion(meta: Dictionary) -> void:
	await nuevo(true)
	await esperar(func():return g._checkpoint_activo and g._tutor_disponible,"recuperacion de checkpoint 2")
	revisar("Recuperar mantiene sesion y los diez turnos confirmados",g._sesion==meta.sesion and g.respondidas_totales==10 and g._historial.size()==10)
	revisar("Recuperar conserva economia vida y la compra confirmada",g.saldo_compra==meta.saldo and g.puntaje==meta.puntaje and g.unidades_vida==meta.vida and g.tienda.inventario.tutor.disponibles==1 and g.tienda.inventario.tutor.usados==0)
	await continuar()
	revisar("Mismo turno once recibe una version diferente de pregunta",g.respondidas_totales==10 and g._pregunta_snapshot.version!=meta.version_previa)
	var tiempo: float=g.tiempo_restante
	await abrir_pista()
	revisar("La pista de la pregunta recuperada ya no produce conflicto",not g._pista_tutor_texto.is_empty() and not g.tutor_panel.boton_reintentar.visible)
	revisar("Pista recuperada consume una unidad y no vuelve a cobrar",g.tienda.inventario.tutor.usados==1 and g.tienda.inventario.tutor.disponibles==0 and g.saldo_compra==meta.saldo and g.puntaje==meta.puntaje)
	await create_timer(20).timeout
	revisar("Lectura recuperada conserva pregunta y tiempo pausados",not g.cronometro_activo and g.tiempo_restante==tiempo and g.respondidas_totales==10)
	cerrar()
	revisar("Cerrar reanuda el mismo tiempo",g.cronometro_activo and g.tiempo_restante==tiempo)
	await abrir_pista()
	revisar("Releer no consulta ni consume de nuevo",not is_instance_valid(g._http_tutor) and g.tienda.inventario.tutor.usados==1 and g.saldo_compra==meta.saldo)
	cerrar()
	await resolver()
	revisar("Responder avanza y registra la pista del turno recuperado",g.respondidas_totales==11 and g._historial.size()==11 and "tutor" in g._historial.back().comodines and g._pista_tutor_texto.is_empty())

func probar() -> void:
	var estado:=await peticion("/_test/estado")
	if estado.get("aislado")!=true:
		quit(1)
		return
	await modo("normal")
	var argumentos:=OS.get_cmdline_user_args()
	var meta: Dictionary
	if "recuperar" in argumentos:
		meta=JSON.parse_string(FileAccess.get_file_as_string(RUTA_META))
	else:
		meta=await preparar_recuperacion()
	if not "preparar" in argumentos:
		await verificar_recuperacion(meta)
	if is_instance_valid(g):
		g.queue_free()
		await process_frame
	print("RECUPERACION_TUTOR_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
