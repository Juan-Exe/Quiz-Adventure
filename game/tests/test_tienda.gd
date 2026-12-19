extends SceneTree
const Tienda := preload("res://scripts/tienda_partida.gd")
const Guardado := preload("res://scripts/guardado_checkpoint.gd")
const RUTA := "user://test_tienda_aislada.json"
var g: Variant
var total := 0
var errores := 0

func _initialize() -> void:
	Engine.time_scale = 20
	call_deferred("probar")

func revisar(nombre: String, condicion: bool) -> void:
	total += 1
	if not condicion:
		errores += 1
		push_error(nombre)

func crear() -> void:
	if is_instance_valid(g):
		g.queue_free()
		await process_frame
	g = load("res://scenes/combate.tscn").instantiate()
	g.set_script(load("res://tests/combate_probe.gd"))
	g.ruta_guardado = RUTA
	root.add_child(g)
	g.set_process(false)
	g.reglas = g.Reglas.new()
	g.add_child(g.reglas)
	g.unidades_vida = 9
	g.indicador_corazones.configurar(3,9)
	g.indicador_progreso.configurar(g.reglas.ORDEN_DIFICULTADES,5)
	g.temas_por_dificultad = {"facil":["prueba"],"intermedio":["prueba"],"dificil":["prueba"],"master":["prueba"]}
	g.economia.cambiada.connect(g._refrescar_puntos)
	g.economia.movimiento_aplicado.connect(g._mostrar_variacion_monedas)
	g.vista_tienda.compra_solicitada.connect(g._comprar_comodin)
	g.get_node("Checkpoint/Ventana/Contenido/ReintentarGuardado").pressed.connect(g._guardar_checkpoint)

func nuevo(checkpoint: int = 1) -> void:
	await crear()
	Guardado.new(RUTA).descartar()
	for bloque in checkpoint:
		g.tiempo_restante = 100
		for i in 5:
			g._registrar_acierto()
		await g._completar_bloque()
		if bloque + 1 < checkpoint:
			g._continuar_checkpoint()
	await process_frame

func comprar(id: String) -> void:
	# Espera real, como entre dos acciones deliberadas, aun con el motor acelerado.
	var hasta := Time.get_ticks_msec() + 650
	while Time.get_ticks_msec() < hasta:
		await process_frame
	g._comprar_comodin(id)

func probar() -> void:
	await nuevo()
	revisar("Siete articulos con precios enteros",Tienda.CATALOGO.size()==7 and Tienda.CATALOGO.all(func(a):return a.precio is int and a.precio>0))
	revisar("Catalogo y siete iconos presentes",g.vista_tienda.tarjetas.size()==7 and g.barra_comodines.cantidades.size()==7)
	revisar("Compra solo dentro de checkpoint guardado",g._checkpoint_activo and g._guardado_listo)
	revisar("Primer checkpoint desbloquea 50/50 y congelar",not g.vista_tienda.tarjetas.mitad.boton.disabled and not g.vista_tienda.tarjetas.congelar.boton.disabled)
	revisar("Bloqueados indican cuando se desbloquean",g.vista_tienda.tarjetas.escudo.boton.text=="Tras Media" and g.vista_tienda.tarjetas.cambiar.boton.text=="Tras Difícil")
	g._comprar_comodin("escudo")
	revisar("No compra articulo bloqueado",g.saldo_compra==25 and g.tienda.inventario.escudo.comprados==0)
	g.vista_tienda.tarjetas.mitad.boton.pressed.emit()
	g._comprar_comodin("mitad")
	revisar("Compra descuenta solo monedas",g.saldo_compra==21 and g.puntaje==25 and g.saldo_label.text=="21")
	revisar("Doble clic no compra segunda unidad",g.tienda.inventario.mitad.comprados==1 and g.tienda.inventario.mitad.disponibles==1)
	revisar("Compra confirmada queda en archivo",Guardado.new(RUTA).cargar().inventario.mitad.disponibles==1)
	revisar("Inventario superior muestra cantidad",g.barra_comodines.cantidades.mitad.cantidad.text=="1")
	revisar("Comprar mantiene tiempo vida y preguntas",not g.cronometro_activo and g.unidades_vida==9 and g.respondidas_totales==5 and g._checkpoint_activo)
	await comprar("mitad")
	revisar("Segunda compra deliberada suma unidad",g.saldo_compra==17 and g.tienda.inventario.mitad.disponibles==2)
	await comprar("mitad")
	revisar("Maximo por partida no se excede",g.saldo_compra==17 and g.tienda.inventario.mitad.comprados==2 and g.vista_tienda.tarjetas.mitad.boton.text=="Agotado")
	await comprar("congelar")
	revisar("Otra compra usa su propio precio",g.saldo_compra==12 and g.puntaje==25 and g.tienda.inventario.congelar.disponibles==1)
	var esperado: Dictionary = JSON.parse_string(JSON.stringify(g._datos_checkpoint()))
	await crear()
	revisar("Recuperacion con inventario valido",g._recuperar_checkpoint())
	await g._completar_bloque()
	revisar("Recupera compras puntos monedas y vida sin acumular",JSON.parse_string(JSON.stringify(g._datos_checkpoint()))==esperado)
	revisar("Recuperar no repone limite de compra",g.vista_tienda.tarjetas.mitad.boton.disabled and g.vista_tienda.tarjetas.mitad.boton.text=="Agotado")
	g._continuar_checkpoint()
	var monedas: int = g.saldo_compra
	await comprar("mitad")
	revisar("Combate no permite comprar fuera de tienda",g.saldo_compra==monedas)
	await nuevo()
	g.economia.gastar("prueba_saldo",23,"preparacion")
	g._guardar_checkpoint()
	await comprar("mitad")
	revisar("Saldo insuficiente no cambia inventario ni puntos",g.saldo_compra==2 and g.puntaje==25 and g.tienda.inventario.mitad.comprados==0)
	revisar("UI informa saldo insuficiente",g.vista_tienda.tarjetas.mitad.boton.text=="Sin monedas" and g.vista_tienda.tarjetas.mitad.boton.disabled)
	await nuevo()
	g.ruta_guardado="user://tienda_sin_carpeta_"+str(Time.get_ticks_usec())+"/checkpoint.json"
	g._comprar_comodin("mitad")
	revisar("Escritura fallida no cobra ni entrega",g.saldo_compra==25 and g.puntaje==25 and g.tienda.inventario.mitad.comprados==0)
	revisar("Fallo conserva compra pendiente y pausa",not g._guardado_listo and not g._compra_pendiente.is_empty() and g.continuar_checkpoint.disabled and not g.cronometro_activo)
	revisar("Archivo anterior conserva estado coherente",Guardado.new(RUTA).cargar().inventario.mitad.comprados==0)
	g.ruta_guardado=RUTA
	g.get_node("Checkpoint/Ventana/Contenido/ReintentarGuardado").pressed.emit()
	g.get_node("Checkpoint/Ventana/Contenido/ReintentarGuardado").pressed.emit()
	revisar("Reintentar confirma una sola compra",g.saldo_compra==21 and g.tienda.inventario.mitad.comprados==1 and g._compra_pendiente.is_empty() and g._guardado_listo)
	var d: Dictionary = g._datos_checkpoint()
	var corrupto := d.duplicate(true)
	corrupto.inventario.mitad.comprados=2
	corrupto.inventario.mitad.disponibles=2
	revisar("Inventario sin cobro correspondiente se rechaza",not Guardado.validar(corrupto))
	corrupto=d.duplicate(true)
	corrupto.inventario.mitad.disponibles=0.5
	revisar("Cantidad fraccionaria se rechaza",not Guardado.validar(corrupto))
	corrupto=d.duplicate(true)
	corrupto.erase("inventario")
	revisar("Cobro sin producto se rechaza",not Guardado.validar(corrupto))
	await nuevo(2)
	revisar("Corazon no se compra con vida completa",g.vista_tienda.tarjetas.corazon.boton.disabled and g.vista_tienda.tarjetas.corazon.boton.text=="Vida completa")
	g.unidades_vida=8
	g._guardar_checkpoint()
	await comprar("corazon")
	revisar("Curacion inmediata no supera nueve cuadrados",g.unidades_vida==9 and g.indicador_corazones.cuadros==9 and g.saldo_compra==52 and g.puntaje==60)
	revisar("Corazon se compra y se usa una sola vez",g.tienda.inventario.corazon.comprados==1 and g.tienda.inventario.corazon.usados==1 and g.tienda.inventario.corazon.disponibles==0)
	await comprar("escudo")
	await comprar("doble")
	revisar("Escudo y doble se guardan en inventario",g.tienda.inventario.escudo.disponibles==1 and g.tienda.inventario.doble.disponibles==1 and g.saldo_compra==41)
	revisar("Inventario con curacion y compras es valido",Guardado.validar(g._datos_checkpoint()))
	await nuevo(2)
	g.unidades_vida=4
	g._guardar_checkpoint()
	g.ruta_guardado="user://curacion_sin_carpeta_"+str(Time.get_ticks_usec())+"/checkpoint.json"
	g._comprar_comodin("corazon")
	revisar("Curacion fallida no altera vida ni monedas",g.unidades_vida==4 and g.saldo_compra==60 and g.tienda.inventario.corazon.usados==0)
	g.ruta_guardado=RUTA
	g._guardar_checkpoint()
	revisar("Reintento cura exactamente un corazon",g.unidades_vida==7 and g.saldo_compra==52 and g.tienda.inventario.corazon.usados==1)
	await nuevo(3)
	await comprar("cambiar")
	revisar("Checkpoint tres permite cambiar pregunta",g.tienda.inventario.cambiar.disponibles==1 and g.saldo_compra==100 and g.puntaje==110)
	await process_frame
	await process_frame
	var ventana: Rect2=g.get_node("Checkpoint/Ventana").get_global_rect()
	revisar("Tienda cabe dentro del viewport",ventana.position.x>=0 and ventana.position.y>=0 and ventana.end.x<=g.size.x and ventana.end.y<=g.size.y)
	revisar("Catalogo se desplaza dentro de ventana",g.vista_tienda.size.y>=220 and g.vista_tienda.get_global_rect().end.y<=ventana.end.y)
	var barra: Rect2=g.barra_comodines.get_global_rect()
	revisar("Inventario en esquina superior derecha",barra.end.x<=g.size.x and barra.position.y<100 and barra.position.x>g.size.x/2)
	g._continuar_checkpoint()
	revisar("Master conserva compras confirmadas",g.dificultad_actual=="master" and g.tienda.inventario.cambiar.disponibles==1)
	g.unidades_vida=0
	g._game_over()
	revisar("Derrota descarta tambien inventario guardado",g.partida_terminada and Guardado.new(RUTA).cargar().is_empty())
	await nuevo()
	revisar("Nueva partida no hereda compras",g.tienda.inventario==Tienda.vacio())
	var antiguo: Dictionary=g._datos_checkpoint()
	antiguo.erase("inventario")
	revisar("Checkpoint previo a tienda sigue siendo valido",Guardado.validar(antiguo))
	g.queue_free()
	await process_frame
	print("TIENDA_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
