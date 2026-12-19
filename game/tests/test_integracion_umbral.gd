extends "res://tests/test_integracion.gd"
## Recorrido real por HTTP: selección exacta, reintento y checkpoint recuperado.

func probar() -> void:
	var estado:=await peticion("/_test/estado")
	if estado.get("aislado")!=true:
		quit(1)
		return
	await modo("normal")
	await nuevo()
	await esperar(lista,"inicio de frontera temporal")
	for bloque in 4:
		for i in 5:
			var puntos_antes: float=g.puntaje
			var saldo_antes: int=g.saldo_compra
			if bloque==0 and i==0:
				await modo("sin_respuesta")
				g.tiempo_restante=75.0
				g._on_respuesta_pressed(0)
				await esperar(func():return g.recuperacion.visible,"timeout de calificacion")
				revisar("Demora de la API no convierte los 75 exactos en lentitud",g.tiempo_restante==75.0 and not g.cronometro_activo and g.respondidas_totales==0 and g.unidades_vida==9)
				await modo("normal")
				g._reintentar()
				await esperar(func():return g.respondidas_totales==1 and lista(),"calificar la seleccion conservada")
			else:
				g.tiempo_restante=75.0
				await responder(0,false)
			var esperado: int=[4,6,9,17][bloque]
			if i==4:
				esperado+=5
				if bloque==3:
					esperado+=20
			revisar("Acierto exacto entrega recompensa una sola vez: %d" % g.respondidas_totales,g.puntaje==puntos_antes+esperado and g.saldo_compra==saldo_antes+esperado)
			revisar("Historial conserva 75 s sin contar lentitud: %d" % g.respondidas_totales,g._historial.back().tiempo==75.0 and g.lentas_totales==0)
		if g._checkpoint_activo:
			revisar("Checkpoint pausa la partida en la frontera",not g.cronometro_activo and g._guardado_listo)
			if bloque==1:
				await nuevo(true)
				await esperar(func():return g._checkpoint_activo,"checkpoint 2 recuperado")
				revisar("Recuperar conserva bonos y clasificacion rapida",g.puntaje==60 and g.saldo_compra==60 and g.lentas_totales==0 and g._historial.size()==10)
			await avanzar_checkpoint()
	revisar("Veinte aciertos exactos terminan como partida perfecta",g.partida_terminada and g.detalle_fin.text=="Partida perfecta" and g.puntaje==220 and g.saldo_compra==220)
	revisar("Sin fallos ni lentitud y con veinte turnos registrados",g.fallos_totales==0 and g.lentas_totales==0 and g._historial.size()==20)
	g.queue_free()
	await process_frame
	print("INTEGRACION_UMBRAL_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
