extends SceneTree
## Requiere el servidor aislado: backend/venv/Scripts/python -m tests.fixture_server
## Usa el combate real, HTTP, HUD y animaciones. Nunca apunta a PostgreSQL.

var API := "http://127.0.0.1:8001"
var g: Node
var total := 0
var errores := 0

func _initialize() -> void:
	if "--fixture-8002" in OS.get_cmdline_user_args():
		API = "http://127.0.0.1:8002"
	if "--fixture-8003" in OS.get_cmdline_user_args():
		API = "http://127.0.0.1:8003"
	Engine.time_scale = 20.0
	call_deferred("probar")

func revisar(nombre: String, valor: bool) -> void:
	total += 1
	if not valor:
		errores += 1
		push_error(nombre)

func esperar(condicion: Callable, nombre: String) -> void:
	var limite := Time.get_ticks_msec()+12000
	while not condicion.call():
		if Time.get_ticks_msec()>limite:
			push_error("Tiempo excedido: " + nombre)
			quit(1)
			return
		await process_frame

func peticion(ruta: String, metodo: HTTPClient.Method = HTTPClient.METHOD_GET) -> Dictionary:
	var http := HTTPRequest.new()
	root.add_child(http)
	http.timeout=3.0
	if http.request(API+ruta,[],metodo)!=OK:
		quit(1)
		return {}
	var respuesta: Array=await http.request_completed
	http.queue_free()
	if respuesta[0]!=HTTPRequest.RESULT_SUCCESS or respuesta[1]!=200:
		push_error("El servidor de pruebas no responde: " + ruta)
		quit(1)
		return {}
	return JSON.parse_string(respuesta[3].get_string_from_utf8())

func modo(valor: String) -> void:
	await peticion("/_test/estado/"+valor,HTTPClient.METHOD_POST)

func nuevo(recuperar: bool = false) -> void:
	if is_instance_valid(g):
		g.queue_free()
		await process_frame
	g=load("res://scenes/combate.tscn").instantiate()
	g.base_url=API
	g.ruta_guardado="user://test_checkpoint_integracion.json"
	g.recuperar_checkpoint=recuperar
	if not recuperar:
		g.Guardado.new(g.ruta_guardado).descartar()
	root.add_child(g)
	current_scene=g

func lista() -> bool:
	return g.cronometro_activo and not g.peticion_en_curso and not g.recuperacion.visible

func responder(indice: int, continuar: bool = true) -> void:
	var anteriores: int=g.respondidas_totales
	g._on_respuesta_pressed(indice)
	# El segundo clic durante la solicitud no debe enviar otra respuesta.
	g._on_respuesta_pressed((indice+1)%4)
	await esperar(func(): return g.respondidas_totales==anteriores+1 and (lista() or g.partida_terminada or g._checkpoint_activo),"respuesta y siguiente pregunta o checkpoint")
	if continuar:
		await avanzar_checkpoint()

func avanzar_checkpoint() -> void:
	if g._checkpoint_activo:
		g.continuar_checkpoint.pressed.emit()
		await esperar(func():return lista() or g.partida_terminada,"continuar desde checkpoint")

func probar() -> void:
	var estado := await peticion("/_test/estado")
	if estado.get("aislado")!=true:
		push_error("Solo se permite ejecutar esta prueba contra el fixture aislado")
		quit(1)
		return
	await modo("normal")
	await nuevo()
	revisar("Inicio no muestra preguntas de ejemplo antes de recibir el contenido",is_zero_approx(g.enunciado_marco.modulate.a) and is_zero_approx(g.respuestas_grid.modulate.a) and g.enunciado_label.text.is_empty() and g.botones.all(func(b):return b.text.is_empty() and b.disabled))
	await esperar(lista,"partida para monedas enteras")
	g.tiempo_restante=70.0
	g._on_respuesta_pressed(0)
	await esperar(func():return g.respondidas_totales==1,"acierto lento con monedas enteras")
	revisar("Puntos internos decimales y dos monedas enteras",g.puntaje==1.5 and g.saldo_compra==2 and g.saldo_label.text=="2")
	revisar("Aviso positivo entero",g.variacion_saldo.text=="+2")
	await esperar(lista,"pregunta despues del acierto lento")
	g._on_respuesta_pressed(1)
	await esperar(func():return g.respondidas_totales==2,"fallo con aviso de monedas")
	revisar("Aviso negativo entero",g.saldo_compra==1 and g.saldo_label.text=="1" and g.variacion_saldo.text=="−1")
	await esperar(lista,"pregunta despues del aviso negativo")
	await nuevo()
	await esperar(lista,"primera pregunta")
	revisar("Se carga la pregunta sin mostrar comodines sin comprar",g.pregunta_actual_id>0 and g.botones.all(func(b):return not b.text.is_empty() and not b.disabled) and not g.barra_comodines.visible and g.barra_comodines.cantidades.values().all(func(item):return not item.pieza.visible))
	await responder(0)
	revisar("Acierto real suma 4 puntos",g.puntaje==4.0)
	revisar("Acierto real suma 4 de saldo",g.saldo_compra==4.0 and g.saldo_label.text=="4")
	revisar("La animacion vuelve a reposo",g.heroe.texture==g.HEROE_IDLE and g.enemigo.texture==g.ENEMIGO_IDLE)
	var pregunta_fallada: int=g.pregunta_actual_id
	await responder(1)
	revisar("Error real descuenta un cuadrado",g.unidades_vida==8 and g.indicador_corazones.cuadros==8)
	revisar("Error real descuenta un punto",g.puntaje==3.0)
	revisar("Error real descuenta saldo",g.saldo_compra==3.0)
	revisar("Una incorrecta avanza al tercer punto",g.indicador_progreso.actual==2)
	revisar("La incorrecta queda roja",g.indicador_progreso._resultados.get(1)==false)
	revisar("Se carga otra pregunta al fallar",g.pregunta_actual_id!=pregunta_fallada)
	var id: int=g.pregunta_actual_id
	var previos: int=g.respondidas_totales
	await modo("offline")
	g._on_respuesta_pressed(0)
	await esperar(func():return g.recuperacion.visible,"error HTTP 503")
	revisar("Fallo tecnico no penaliza",g.unidades_vida==8 and g.puntaje==3.0 and g.respondidas_totales==previos)
	revisar("Un error HTTP no muestra acierto ni fractura",g.botones.all(func(b):return b.get_node("MarcoDecorativo")._resultado==0))
	revisar("Conserva pregunta y seleccion",g.pregunta_actual_id==id and g.indice_elegido_actual==0)
	var tiempo: float=g.tiempo_restante
	await create_timer(1.0).timeout
	revisar("Tiempo pausado en recuperacion",g.tiempo_restante==tiempo)
	await modo("normal")
	g.get_node("Recuperacion/Reintentar").pressed.emit()
	await esperar(func():return lista() and g.respondidas_totales==previos+1,"reintento real")
	revisar("Reintento suma exactamente una respuesta",g.puntaje==7.0 and g.respondidas_totales==previos+1)
	await modo("json_invalido")
	g._on_respuesta_pressed(0)
	await esperar(func():return g.recuperacion.visible,"JSON inesperado")
	revisar("JSON invalido no bloquea para siempre",not g.peticion_en_curso and g._accion_reintento=="respuesta")
	await modo("normal")
	g.get_node("Recuperacion/Reintentar").pressed.emit()
	await esperar(lista,"recuperacion de JSON inesperado")
	previos=g.respondidas_totales
	await modo("sin_respuesta")
	var resultado_timeout: Array[int]=[]
	g.http_request.request_completed.connect(func(resultado, _codigo, _cabeceras, _cuerpo): resultado_timeout.append(resultado),CONNECT_ONE_SHOT)
	g._on_respuesta_pressed(0)
	await esperar(func():return g.recuperacion.visible,"timeout de una solicitud sin respuesta")
	revisar("La espera termina por timeout HTTP",resultado_timeout==[HTTPRequest.RESULT_TIMEOUT])
	revisar("Timeout recuperable sin consumir intento",g._accion_reintento=="respuesta" and g.respondidas_totales==previos)
	await modo("normal")
	g.get_node("Recuperacion/Reintentar").pressed.emit()
	await esperar(func():return (lista() or g._checkpoint_activo) and g.respondidas_totales==previos+1,"reintento despues de timeout HTTP")
	await avanzar_checkpoint()
	revisar("Reintento tras timeout contado una vez",g.respondidas_totales==previos+1)
	id=g.pregunta_actual_id
	var clave_vencida: String=g._clave_combo()
	previos=g.fallos_totales
	g.tiempo_restante=0.02
	await esperar(func():return lista() and g.pregunta_actual_id!=id and g.fallos_totales==previos+1,"vencimiento del cronometro")
	revisar("El tiempo registra y excluye la pregunta",id in g.ya_usadas_por_combo[clave_vencida])
	await nuevo()
	await esperar(lista,"nueva partida")
	revisar("Nueva partida sin estado residual",g.puntaje==0 and g.saldo_compra==0 and g.unidades_vida==9 and g.respondidas_totales==0)
	for i in 20:
		await responder(0)
	revisar("Victoria tras veinte aciertos reales",g.partida_terminada and g.titulo_fin.text=="VICTORIA")
	revisar("Puntuacion completa real",g.puntaje==220.0 and g.respondidas_totales==20)
	revisar("Cuatro bloques recorridos",g._bloques_completados.size()==4)
	revisar("Puntaje final interno y saldo numerico",g.puntaje==220 and g.saldo_compra==220 and g.saldo_label.text=="220")
	await nuevo()
	await esperar(lista,"partida con una incorrecta")
	await responder(1)
	for i in 4:
		await responder(0)
	revisar("Cinco preguntas mixtas completan Facil",g.dificultad_actual=="intermedio" and g.respondidas_totales==5 and g.indicador_progreso.actual==5)
	revisar("El punto perdido no se sobrescribe",g.indicador_progreso._resultados.get(0)==false and g.indicador_progreso._resultados.get(1)==true)
	for i in 15:
		await responder(0)
	revisar("Victoria con aciertos y perdidas en veinte preguntas",g.partida_terminada and g.respondidas_totales==20 and g.fallos_totales==1)
	revisar("Partida con una perdida sin bono perfecto",g.puntaje==191.0 and g.detalle_fin.text=="Superaste la aventura")
	g.get_node("PantallaFin/Menu").pressed.emit()
	await esperar(func():return current_scene!=null and current_scene.scene_file_path=="res://scenes/main_menu.tscn","volver al menu")
	revisar("Menu final navegable",current_scene.scene_file_path=="res://scenes/main_menu.tscn")
	g=null
	await nuevo()
	await esperar(lista,"partida para comprobar los dos contadores")
	for i in 5:
		await responder(0,i<4)
	revisar("Facil perfecto concede 25 a ambos contadores",g.puntaje==25.0 and g.saldo_compra==25.0)
	var intentos: int=g.respondidas_totales
	var aciertos: int=g.aciertos_en_bloque
	var vida: int=g.unidades_vida
	g.vista_tienda.tarjetas.mitad.boton.pressed.emit()
	revisar("Compra queda preparada y el HUD de comodines sigue oculto en la tienda",g.tienda.inventario.mitad.disponibles==1 and g._guardado_listo and not g.barra_comodines.visible and g.barra_comodines.cantidades.keys().all(func(id_comodin):return g.barra_comodines.cantidades[id_comodin].pieza.visible==(id_comodin=="mitad")))
	revisar("Gastar conserva resultado y actualiza el HUD",g.puntaje==25 and g.saldo_compra==21 and g.saldo_label.text=="21")
	revisar("Gastar no cambia preguntas ni vida",g.respondidas_totales==intentos and g.aciertos_en_bloque==aciertos and g.unidades_vida==vida)
	g._comprar_comodin("mitad")
	revisar("El mismo gasto no se duplica",g.tienda.inventario.mitad.disponibles==1 and g.saldo_compra==21)
	g._volver_al_menu()
	await esperar(func():return current_scene.scene_file_path=="res://scenes/main_menu.tscn","menu con compra confirmada")
	var menu_compra: Control=current_scene
	menu_compra.get_node("CenterContainer/VBoxContainer/BotonContinuar").pressed.emit()
	g=current_scene
	await esperar(func():return g._checkpoint_activo,"recuperacion de compra desde menu")
	revisar("Compra recuperada conserva producto y cobro",g.saldo_compra==21 and g.puntaje==25 and g.tienda.inventario.mitad.disponibles==1)
	revisar("Recuperar conserva el icono comprado y mantiene limpio el HUD de la tienda",not g.barra_comodines.visible and g.barra_comodines.cantidades.mitad.cantidad.text=="1" and g.barra_comodines.cantidades.keys().all(func(id_comodin):return g.barra_comodines.cantidades[id_comodin].pieza.visible==(id_comodin=="mitad")))
	await avanzar_checkpoint()
	revisar("Pregunta real siguiente conserva inventario comprado",g.dificultad_actual=="intermedio" and g.tienda.inventario.mitad.disponibles==1 and g.cronometro_activo)
	revisar("Al volver al combate aparece solo el icono comprado",g.barra_comodines.visible and g.barra_comodines.cantidades.keys().all(func(id_comodin):return g.barra_comodines.cantidades[id_comodin].pieza.visible==(id_comodin=="mitad")))
	await nuevo()
	await esperar(lista,"reinicio despues de gastar")
	revisar("Otra partida reinicia puntos saldo y oculta las compras anteriores",g.puntaje==0 and g.saldo_compra==0 and g.economia.movimientos.is_empty() and not g.barra_comodines.visible and g.barra_comodines.cantidades.values().all(func(item):return not item.pieza.visible))
	# Checkpoint mixto: el quinto turno perdido también cierra el bloque.
	for i in 4:
		await responder(0)
	await responder(1,false)
	revisar("Checkpoint tras animacion del quinto turno",g._checkpoint_activo and g.dificultad_actual=="facil" and g.heroe.texture==g.HEROE_IDLE and g.enemigo.texture==g.ENEMIGO_IDLE)
	revisar("Checkpoint guarda errores vida y monedas",g._guardado_listo and g.puntaje==15 and g.saldo_compra==15 and g.unidades_vida==8 and g.indicador_progreso._resultados.get(4)==false)
	var estado_pausa: Array=[g.tiempo_restante,g.puntaje,g.saldo_compra,g.unidades_vida,g.respondidas_totales]
	g._on_respuesta_pressed(0)
	g._on_tiempo_agotado()
	await create_timer(151.0).timeout
	revisar("Checkpoint espera mas de 150 segundos sin cambios",estado_pausa==[g.tiempo_restante,g.puntaje,g.saldo_compra,g.unidades_vida,g.respondidas_totales] and not g.peticion_en_curso and not g.cronometro_activo)
	var ruta_original: String=g.ruta_guardado
	g.ruta_guardado="user://directorio_inexistente_"+str(Time.get_ticks_usec())+"/checkpoint.json"
	g._guardar_checkpoint()
	g._continuar_checkpoint()
	revisar("Error de guardado bloquea continuar y permite reintento",g._checkpoint_activo and not g._guardado_listo and g.continuar_checkpoint.disabled and g.get_node("Checkpoint/Ventana/Contenido/ReintentarGuardado").visible)
	g.ruta_guardado=ruta_original
	g.get_node("Checkpoint/Ventana/Contenido/ReintentarGuardado").pressed.emit()
	revisar("Reintento confirma guardado sin repetir recompensas",g._guardado_listo and not g.continuar_checkpoint.disabled and g.puntaje==15)
	g.temas_por_dificultad.erase("intermedio")
	g.continuar_checkpoint.pressed.emit()
	revisar("Siguiente bloque sin contenido permite recuperar",g.recuperacion.visible and not g.partida_terminada and g.respondidas_totales==5)
	g.get_node("Recuperacion/Reintentar").pressed.emit()
	await esperar(func():return g._checkpoint_activo and g.checkpoint.visible,"checkpoint despues de recuperar temas")
	revisar("Recuperar temas no arranca sin continuar",not g.cronometro_activo and g.puntaje==15 and g.respondidas_totales==5)
	await avanzar_checkpoint()
	revisar("Siguiente pregunta empieza con tiempo completo",g.dificultad_actual=="intermedio" and g.tiempo_restante>145)
	await responder(0)
	# Cerrar a mitad de bloque recupera únicamente el checkpoint anterior.
	g._volver_al_menu()
	await esperar(func():return current_scene.scene_file_path=="res://scenes/main_menu.tscn","menu con checkpoint")
	var menu: Control=current_scene
	g=null
	revisar("Menu ofrece continuar con checkpoint valido",menu.get_node("CenterContainer/VBoxContainer/BotonContinuar").visible)
	menu.get_node("CenterContainer/VBoxContainer/BotonJugar").pressed.emit()
	revisar("Nueva partida pide confirmar descarte",menu.get_node("ConfirmarNueva").visible)
	menu.get_node("ConfirmarNueva").hide()
	menu.get_node("CenterContainer/VBoxContainer/BotonContinuar").pressed.emit()
	g=current_scene
	await esperar(func():return g._checkpoint_activo,"recuperacion desde menu")
	revisar("Recuperar restaura el checkpoint sin sumar estado anterior",g.respondidas_totales==5 and g.puntaje==15 and g.saldo_compra==15 and g.unidades_vida==8 and g.dificultad_actual=="facil")
	revisar("Recuperar conserva puntos rojos y exclusiones",g.indicador_progreso._resultados.get(4)==false and g.ya_usadas_por_combo.size()>0)
	await avanzar_checkpoint()
	for i in 10:
		await responder(0,i<9)
	revisar("Checkpoint tres ofrece dos destinos",g._checkpoint_activo and g.dificultad_actual=="dificil" and g.get_node("Checkpoint/Ventana/Contenido/Finalizar").visible)
	revisar("Master explica vida y recompensa",g.get_node("Checkpoint/Ventana/Contenido/Riesgo").text.contains("8 de 9") and g.get_node("Checkpoint/Ventana/Contenido/Riesgo").text.contains("16 puntos"))
	g.temas_por_dificultad.erase("master")
	g.continuar_checkpoint.pressed.emit()
	revisar("Sin Master sigue disponible finalizar",g._checkpoint_activo and not g.partida_terminada and g.get_node("Checkpoint/Ventana/Contenido/Finalizar").visible)
	var acumulados: float=g.puntaje
	g.get_node("Checkpoint/Ventana/Contenido/Finalizar").pressed.emit()
	revisar("Finalizar tras Dificil conserva puntos sin bono de cuatro bloques",g.partida_terminada and g.puntaje==acumulados and g.respondidas_totales==15 and g._bloques_completados.size()==3)
	revisar("Cierre impide recuperar un checkpoint antiguo",g.Guardado.new(g.ruta_guardado).cargar().is_empty())
	await nuevo()
	await esperar(lista,"entrada opcional a Master")
	for i in 15:
		await responder(0,i<14)
	var vida_master: int=g.unidades_vida
	var puntos_master: float=g.puntaje
	await avanzar_checkpoint()
	revisar("Master mantiene vida y acumulado al entrar",g.dificultad_actual=="master" and g.unidades_vida==vida_master and g.puntaje==puntos_master)
	await responder(0)
	revisar("Master da doble de Dificil mas bono rapido",g.puntaje==puntos_master+17)
	await responder(1)
	revisar("Primer fallo Master consume seis cuadrados",g.unidades_vida==3 and not g.partida_terminada)
	await responder(1)
	revisar("Derrota Master exige nueva partida",g.partida_terminada and g.unidades_vida==0 and g.Guardado.new(g.ruta_guardado).cargar().is_empty())
	g.get_node("PantallaFin/Reiniciar").pressed.emit()
	g=current_scene
	await esperar(lista,"reiniciar con boton real")
	revisar("Volver a jugar reinicia estado y conserva servidor y ruta de guardado",g.base_url==API and g.ruta_guardado=="user://test_checkpoint_integracion.json" and g.respondidas_totales==0 and g.unidades_vida==9 and g.saldo_compra==0 and not g.recuperar_checkpoint)
	await modo("offline")
	await nuevo()
	await esperar(func():return g.recuperacion.visible,"carga inicial sin servidor")
	revisar("Carga fallida identificada como conexion",g.mensaje_recuperacion.text.contains("conexión"))
	await modo("normal")
	g.get_node("Recuperacion/Reintentar").pressed.emit()
	await esperar(lista,"reintento de la carga inicial")
	revisar("Carga inicial recuperada",g.pregunta_actual_id>0)
	for estado_banco in ["vacio","parcial"]:
		await modo(estado_banco)
		await nuevo()
		await esperar(func():return g.recuperacion.visible,"banco "+estado_banco)
		revisar("Banco "+estado_banco+" no inicia ruta incompleta",not g.partida_terminada and g.pregunta_actual_id==-1 and g.mensaje_recuperacion.text.contains("Faltan preguntas"))
	await modo("normal")
	await nuevo()
	await esperar(lista,"partida para derrota")
	for i in 5:
		await responder(1)
	revisar("Cinco incorrectas pasan de Facil a Media",g.dificultad_actual=="intermedio" and g.unidades_vida==4 and g.indicador_progreso.actual==5)
	for i in 2:
		await responder(1)
	revisar("Derrota al agotar la vida entre bloques",g.partida_terminada and g.unidades_vida==0 and g.respondidas_totales==7 and g.titulo_fin.text=="GAME OVER")
	await modo("largo")
	await nuevo()
	await esperar(lista,"respuestas largas")
	await process_frame
	revisar("Respuestas largas activan espacio adicional sin tapar el enunciado",g.respuestas_grid.size.y > 200.0 and g.respuestas_grid.get_global_rect().position.y > g.enunciado_marco.get_global_rect().end.y)
	for boton in g.botones:
		var rect: Rect2=boton.get_global_rect()
		revisar("Respuesta larga visible",rect.position.x>=0 and rect.end.x<=g.size.x and rect.end.y<=g.size.y)
	print("INTEGRACION_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	g.queue_free()
	await process_frame
	quit(0 if errores==0 else 1)
