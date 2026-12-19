extends SceneTree
const API := "http://127.0.0.1:8003"
const RUTA := "user://test_comodines_http.json"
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

func esperar(condicion: Callable, nombre: String) -> void:
	var hasta := Time.get_ticks_msec()+13000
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
		push_error("Iniciar fixture aislado en puerto 8003")
		quit(1)
		return {}
	return JSON.parse_string(resultado[3].get_string_from_utf8())

func modo(valor: String) -> void:
	await peticion("/_test/estado/"+valor,HTTPClient.METHOD_POST)

func lista() -> bool:
	return g.cronometro_activo and not g.peticion_en_curso and not is_instance_valid(g._peticion_mitad) and not g.recuperacion.visible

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

func responder(indice: int=0) -> void:
	var n: int=g.respondidas_totales
	g._on_respuesta_pressed(indice)
	await esperar(func():return g.respondidas_totales==n+1 and (lista() or g._checkpoint_activo),"respuesta real")

func comprar(id: String) -> void:
	var hasta:=Time.get_ticks_msec()+650
	while Time.get_ticks_msec()<hasta:
		await process_frame
	g.vista_tienda.tarjetas[id].boton.pressed.emit()

func probar() -> void:
	var estado:=await peticion("/_test/estado")
	if estado.get("aislado")!=true:
		quit(1)
		return
	await modo("normal")
	await nuevo()
	await esperar(lista,"primera pregunta")
	for i in 5:
		await responder()
	await comprar("mitad")
	await comprar("mitad")
	await comprar("congelar")
	revisar("Compras reales preparan ambos comodines",g.tienda.inventario.mitad.disponibles==2 and g.tienda.inventario.congelar.disponibles==1 and g.saldo_compra==12)
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"primera Media")
	var antes:=await peticion("/_test/estado")
	var id: int=g.pregunta_actual_id
	var tiempo: float=g.tiempo_restante
	g.barra_comodines.cantidades.mitad.pieza.pressed.emit()
	g._on_respuesta_pressed(0)
	g._usar_comodin("congelar")
	revisar("Esperando 50/50 se bloquean respuestas y otro comodin",is_instance_valid(g._peticion_mitad) and not g.cronometro_activo and g.tienda.inventario.congelar.disponibles==1 and g.respondidas_totales==5)
	await esperar(func():return g._mitad_aplicada,"50/50 real")
	revisar("Servidor elimina dos opciones y conserva la correcta",g._opciones_eliminadas.size()==2 and not 0 in g._opciones_eliminadas and g.botones.filter(func(b):return not b.disabled).size()==2)
	revisar("50/50 aplica un solo uso y no cobra otra vez",g.tienda.inventario.mitad.disponibles==1 and g.tienda.inventario.mitad.usados==1 and g.saldo_compra==12 and g.puntaje==25)
	revisar("Espera de apoyo no descuenta tiempo de pregunta",absf(g.tiempo_restante-tiempo)<0.6 and g.pregunta_actual_id==id)
	var despues:=await peticion("/_test/estado")
	revisar("50/50 no envia un intento de respuesta falso",despues.intentos==antes.intentos and g.respondidas_totales==5)
	g._on_respuesta_pressed(g._opciones_eliminadas[0])
	revisar("Opcion eliminada no responde",not g.peticion_en_curso and g.respondidas_totales==5)
	g.barra_comodines.cantidades.congelar.pieza.pressed.emit()
	tiempo=g.tiempo_restante
	revisar("Congelacion real inicia 30 segundos sin alterar reloj",g._congelacion_restante==30 and g.tienda.inventario.congelar.usados==1 and g.estado_comodin.text.contains("30 s"))
	await create_timer(10).timeout
	var congelado: float=g._congelacion_restante
	g._usar_comodin("congelar")
	revisar("Reloj no avanza durante congelacion real",g.tiempo_restante==tiempo and congelado<21 and congelado>18)
	revisar("Doble pulsacion no renueva duracion",g._congelacion_restante==congelado and g.tienda.inventario.congelar.usados==1)
	await esperar(func():return g._congelacion_restante<=0,"fin real de congelacion")
	revisar("Reloj retoma el mismo valor al descongelar",g.tiempo_restante<=tiempo and g.tiempo_restante>tiempo-1)
	await create_timer(2).timeout
	revisar("Cronometro sigue descontando despues",g.tiempo_restante<tiempo-1.5 and g.estado_comodin.text.is_empty())
	g._usar_comodin("mitad")
	revisar("Una pregunta no admite otro 50/50",g.tienda.inventario.mitad.disponibles==1 and not is_instance_valid(g._peticion_mitad))
	await responder()
	revisar("Pregunta nueva restaura cuatro opciones sin efectos",g.botones.all(func(b):return not b.disabled and b.modulate==Color.WHITE) and not g._mitad_aplicada and g._congelacion_restante==0 and g.tiempo_restante>145)
	for fallo in ["offline","json_invalido","sin_respuesta"]:
		await modo(fallo)
		id=g.pregunta_actual_id
		tiempo=g.tiempo_restante
		g._usar_comodin("mitad")
		var resultados: Array[int]=[]
		g._peticion_mitad.request_completed.connect(func(resultado,_codigo,_cabeceras,_cuerpo):resultados.append(resultado),CONNECT_ONE_SHOT)
		await esperar(func():return not is_instance_valid(g._peticion_mitad),"fallo 50/50 "+fallo)
		revisar("Fallo conserva unidad y pregunta: "+fallo,g.tienda.inventario.mitad.disponibles==1 and g.pregunta_actual_id==id and lista() and not g._mitad_aplicada and g.respondidas_totales==6 and absf(g.tiempo_restante-tiempo)<0.6)
		if fallo=="sin_respuesta":
			revisar("Timeout real de ayuda queda acotado",resultados==[HTTPRequest.RESULT_TIMEOUT])
		await modo("normal")
	g._usar_comodin("mitad")
	await esperar(func():return g._mitad_aplicada,"reintento valido")
	revisar("Reintento consume solo la segunda unidad",g.tienda.inventario.mitad.disponibles==0 and g.tienda.inventario.mitad.usados==2)
	for i in 4:
		await responder()
	revisar("Checkpoint guarda inventario con usos descontados",g._checkpoint_activo and g._guardado_listo and g.Guardado.new(RUTA).cargar().inventario.mitad.usados==2)
	await nuevo(true)
	await esperar(func():return g._checkpoint_activo,"recuperar usos")
	revisar("Recuperar checkpoint no repone comodines usados",g.tienda.inventario.mitad.disponibles==0 and g.tienda.inventario.mitad.usados==2 and g.tienda.inventario.congelar.usados==1)
	revisar("Limites de compra siguen agotados tras usar y recuperar",g.vista_tienda.tarjetas.mitad.boton.text=="Agotado" and g.vista_tienda.tarjetas.congelar.boton.text=="Agotado")
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"Dificil sin efectos heredados")
	revisar("Nuevo bloque no hereda congelacion ni opciones eliminadas",g.dificultad_actual=="dificil" and g._congelacion_restante==0 and g._opciones_eliminadas.is_empty() and g.tiempo_restante>145)
	await nuevo()
	await esperar(lista,"partida para respuesta congelada")
	for i in 5:
		await responder()
	await comprar("mitad")
	await comprar("congelar")
	g.continuar_checkpoint.pressed.emit()
	await esperar(lista,"Media para respuesta congelada")
	g._usar_comodin("congelar")
	g._usar_comodin("mitad")
	await esperar(func():return g._mitad_aplicada,"combinacion de efectos reales")
	var incorrecta: int=1
	while incorrecta in g._opciones_eliminadas:
		incorrecta+=1
	revisar("50/50 se aplica con congelacion activa",g._congelacion_restante>0 and g._mitad_aplicada)
	g._on_respuesta_pressed(incorrecta)
	revisar("Seleccion durante congelacion cierra el efecto",g._congelacion_restante==0 and not g.cronometro_activo)
	await esperar(func():return g.respondidas_totales==6 and lista(),"fallo durante congelacion")
	revisar("Fallo permitido avanza y siguiente turno empieza limpio",g.unidades_vida==7 and g.indicador_progreso._resultados.get(5)==false and g.tiempo_restante>145 and g._opciones_eliminadas.is_empty() and g._congelacion_restante==0)
	g.queue_free()
	await process_frame
	print("INTEGRACION_COMODINES_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
