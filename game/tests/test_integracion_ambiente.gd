extends "res://tests/test_integracion.gd"
## Recorre los tres checkpoints; permite cerrar y recuperar en otro proceso.
const RUTA := "user://test_auditoria_ambiente.json"
const META := "user://test_auditoria_ambiente_meta.json"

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

func perfil(etiqueta: String, dificultad: String, inmediato: bool=false) -> void:
	var esperado: Dictionary=g.ambiente.PERFILES[dificultad]
	revisar(etiqueta+": dificultad, hojas y viento correctos",g.ambiente._perfil==dificultad and g.ambiente._hojas.size()==esperado.hojas and is_equal_approx(g.ambiente.viento,esperado.viento))
	if inmediato:
		revisar(etiqueta+": recuperacion aplica la intensidad inmediatamente",is_equal_approx(g.ambiente._viento_actual,esperado.viento))

func recuperar(meta: Dictionary, etiqueta: String) -> void:
	await nuevo(true)
	await esperar(func():return g._checkpoint_activo and g._guardado_listo,"checkpoint restaurado")
	perfil(etiqueta,meta.dificultad,true)
	revisar(etiqueta+": conserva preguntas, vida, puntos y saldo",g.respondidas_totales==meta.respondidas and g.unidades_vida==meta.vida and g.puntaje==meta.puntaje and g.saldo_compra==meta.saldo)
	revisar(etiqueta+": checkpoint mantiene el reloj pausado",not g.cronometro_activo)

func probar() -> void:
	var estado:=await peticion("/_test/estado")
	if estado.get("aislado")!=true:
		quit(1)
		return
	await modo("normal")
	var argumentos:=OS.get_cmdline_user_args()
	if "recuperar" in argumentos:
		var meta: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(META))
		await recuperar(meta,"Otro proceso")
		await avanzar_checkpoint()
		perfil("Continuar en Master","master")
		for i in 5:
			await responder(0,false)
		revisar("Ambiente no altera la victoria ni los 220 puntos",g.partida_terminada and g.puntaje==220 and g.saldo_compra==220 and g.unidades_vida==9 and g.respondidas_totales==20)
	else:
		await nuevo()
		await esperar(lista,"inicio de auditoria")
		perfil("Inicio","facil")
		for dificultad in ["facil","intermedio","dificil"]:
			for i in 5:
				await responder(0,false)
			await esperar(func():return g._checkpoint_activo and g._guardado_listo,"guardado confirmado")
			perfil("Al guardar",dificultad)
			var meta: Dictionary={"dificultad":dificultad,"respondidas":g.respondidas_totales,"vida":g.unidades_vida,"puntaje":g.puntaje,"saldo":g.saldo_compra}
			await recuperar(meta,"Reabrir "+dificultad)
			if dificultad!="dificil":
				await avanzar_checkpoint()
				perfil("Continuar",g.dificultad_actual)
			else:
				var archivo:=FileAccess.open(META,FileAccess.WRITE)
				archivo.store_string(JSON.stringify(meta))
				archivo.close()
	if is_instance_valid(g):
		g.queue_free()
		await process_frame
	print("INTEGRACION_AMBIENTE_COMPROBACIONES=%d FALLOS=%d"%[total,errores])
	quit(0 if errores==0 else 1)
