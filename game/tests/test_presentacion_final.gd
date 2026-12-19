extends "res://tests/test_comodines.gd"
const RESULTADOS=preload("res://scripts/hud/resultados.gd")

func probar() -> void:
	await nuevo()
	g.indice_elegido_actual=0
	g.dificultad_actual="facil"
	g.tiempo_restante=100
	g._registrar_acierto()
	g._doble_activo=true
	g._registrar_acierto()
	g.dificultad_actual="intermedio"
	g.tiempo_restante=10
	g._registrar_acierto()
	g.dificultad_actual="dificil"
	g.indice_elegido_actual=1
	g._registrar_fallo()
	g.economia.acreditar("bono_prueba",5,"bloque_sin_fallos")
	g.economia.gastar("compra_prueba",2,"compra_mitad")
	var datos=RESULTADOS.resumir(g)
	revisar("Puntaje y saldo se leen por separado sin cambiar premios",datos.puntaje=="16,5" and datos.saldo==15 and g.puntaje==16.5)
	revisar("Rapidez distingue el doble de puntos de la lentitud",datos.rapidas==2 and datos.filas.facil.rapidas==2 and datos.filas.intermedio.rapidas==0)
	revisar("El balance final coincide con los eventos de la partida",datos.desglose.contains("Base 14") and datos.desglose.contains("Lentitud −1,5") and datos.desglose.contains("Bonos +5") and datos.desglose.contains("Fallos −3"))
	g.dificultad_actual="master"
	g.tiempo_restante=75
	g.indice_elegido_actual=0
	g._registrar_acierto()
	g._historial.clear()
	datos=RESULTADOS.resumir(g)
	revisar("Checkpoint parcial mantiene estadisticas de Master y umbral exacto",datos.filas.master.aciertos==1 and datos.rapidas==3 and datos.puntaje=="33,5")
	var antes=g.economia.exportar()
	g._mostrar_pantalla_fin("VICTORIA","Partida perfecta",Color.WHITE)
	for hijo in g.get_children():
		if hijo.get_script()==load("res://scripts/hud/victoria.gd"):hijo._terminar()
	await process_frame
	await process_frame
	var cajas=true
	for etiqueta in g.vista_resultados.find_children("*","Label",true,false):
		if etiqueta.text=="Resultados":cajas=cajas and etiqueta.size.y<=76.1
		if etiqueta.text=="PUNTAJE FINAL":cajas=cajas and etiqueta.size.y<=38.1
	revisar("Los textos conservan sus cajas al mostrar resultados preparados ocultos",g.vista_resultados.visible and cajas)
	var ambiente=g.get_node("FondoCombate/Ambiente")
	var modo=ambiente.process_mode
	var texto="Relaciona cada dato con el enunciado antes de escoger una respuesta. ".repeat(45).strip_edges()
	g.tutor_panel.mostrar("Pista",texto,"Gemini · Orientación generada con IA",false,true)
	var paginas=g.tutor_panel._paginas
	var junto=" ".join(paginas)
	var espacios=RegEx.new()
	espacios.compile("\\s+")
	revisar("Las pistas largas se paginan sin perder contenido",paginas.size()>2 and espacios.sub(junto," ",true)==espacios.sub(texto," ",true))
	revisar("La consulta congela el ambiente y no vuelve a colocar un reloj",ambiente.process_mode==Node.PROCESS_MODE_DISABLED and not g.tutor_panel.estado.text.contains("pausa"))
	g.tutor_panel.ocultar()
	revisar("Cerrar restaura el proceso anterior del ambiente",ambiente.process_mode==modo)
	g.tutor_panel.mostrar("Devolucion",texto+"\n\nPregunta 20 · Acierto\nUn detalle concreto.","Gemini · Historial parcial",false,false)
	revisar("La devolucion larga conserva todo el texto y senala parcialidad",g.tutor_panel.contenido.text.contains("Pregunta 20") and g.tutor_panel.estado.text.contains("parcial") and g.tutor_panel._lectura.scroll_active)
	revisar("Leer resultados y tutor no cambia economia",g.economia.exportar()==antes)
	g.queue_free()
	await process_frame
	print("PRESENTACION_COMPROBACIONES=%d FALLOS=%d" % [total,errores])
	quit(0 if errores==0 else 1)
