extends "res://tests/test_combate.gd"
## 75 s exactos cuentan como rápidos. Se usan límites de +/- 1 milisegundo.

func partida_en_limite(una_tardia: bool) -> Variant:
	var g: Variant=await nuevo()
	for dificultad in g.reglas.ORDEN_DIFICULTADES:
		g.dificultad_actual=dificultad
		for i in 5:
			g.tiempo_restante=74.999 if una_tardia and dificultad=="facil" and i==0 else 75.0
			g._registrar_acierto()
		await g._completar_bloque()
		if g._checkpoint_activo:
			g._continuar_checkpoint()
	return g

func probar() -> void:
	var casos: Array=[
		["facil",[4.0,4.0,1.5],[7.0,7.0,4.5]],
		["intermedio",[6.0,6.0,3.5],[11.0,11.0,8.5]],
		["dificil",[9.0,9.0,6.5],[17.0,17.0,14.5]],
		["master",[17.0,17.0,14.5],[33.0,33.0,30.5]],
	]
	for caso in casos:
		for doble in [false,true]:
			for indice in 3:
				var g: Variant=await nuevo()
				g.dificultad_actual=caso[0]
				g.tiempo_restante=[75.001,75.0,74.999][indice]
				if doble:
					g.tienda.inventario.doble={"comprados":1,"disponibles":1,"usados":0}
					g.cronometro_activo=true
					g._usar_comodin("doble")
				g._registrar_acierto()
				var esperado: float=caso[2 if doble else 1][indice]
				var nombre: String="%s doble=%s restante=%s" % [caso[0],doble,g.tiempo_restante]
				comprobar("Puntos en frontera: "+nombre,g.puntaje,esperado)
				comprobar("Monedas enteras en frontera: "+nombre,g.saldo_compra,roundi(esperado))
				comprobar("Lentitud solo despues de 75 s: "+nombre,g.lentas_totales,1 if indice==2 else 0)
				comprobar("Acierto avanza sin dano: "+nombre,[g.respondidas_totales,g.unidades_vida,g.indicador_progreso._resultados.get(0)],[1,9,true])
				if doble:
					comprobar("Doble se consume una sola vez: "+nombre,[g._doble_activo,g.tienda.inventario.doble.usados,g.tienda.inventario.doble.disponibles],[false,1,0])
	var g: Variant=await nuevo()
	g.cronometro_activo=true
	g.tiempo_restante=75.0
	g._congelacion_restante=30.0
	g._avanzar_reloj(30.0)
	g._registrar_acierto()
	comprobar("Congelar conserva el acierto rapido a los 75 exactos",[g.tiempo_restante,g.puntaje,g.saldo_compra,g.lentas_totales],[75.0,4.0,4,0])
	g=await partida_en_limite(false)
	comprobar("Veinte aciertos a los 75 exactos permiten partida perfecta",[g.partida_terminada,g.respondidas_totales,g.lentas_totales,g.puntaje,g.saldo_compra],[true,20,0,220.0,220])
	comprobar("Partida perfecta incluye su bono una sola vez",g.economia._eventos.has("bono_partida_perfecta"),true)
	g=await partida_en_limite(true)
	comprobar("Un milisegundo tarde impide el bono perfecto",[g.partida_terminada,g.lentas_totales,g.puntaje,g.saldo_compra],[true,1,197.5,198])
	comprobar("Un acierto tardio no registra bono perfecto",g.economia._eventos.has("bono_partida_perfecta"),false)
	actual.queue_free()
	await process_frame
	print("UMBRAL_TIEMPO_COMPROBACIONES=%d FALLOS=%d" % [comprobaciones,fallos.size()])
	quit(0 if fallos.is_empty() else 1)
