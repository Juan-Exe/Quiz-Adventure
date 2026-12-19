extends Control
## Resultados sobre el libro de movimientos confirmado; nunca recalcula premios.
const UI=preload("res://scripts/hud/ui_aventura.gd")
const MONEDA=preload("res://scripts/hud/moneda.gd")
const PUNTOS=preload("res://scripts/puntuacion_partida.gd")
const REGLAS=preload("res://scripts/reglas.gd")
var boton_tutor: Button
var _lienzo: Control
var _ui: RefCounted
var datos: Dictionary

static func resumir(g: Node) -> Dictionary:
	var filas={}
	for id in REGLAS.ORDEN_DIFICULTADES:filas[id]={"aciertos":0,"turnos":0,"rapidas":0}
	var base_total=0.0
	var rapidez=0.0
	var lentitud=0.0
	var bonos=0.0
	var fallos=0.0
	for m in g.economia.movimientos:
		var delta=float(m.delta_puntos_medios)/2.0
		var motivo=String(m.motivo)
		if motivo.begins_with("acierto_"):
			var id=motivo.trim_prefix("acierto_")
			if not filas.has(id):continue
			var base=float(REGLAS.PUNTOS_ACIERTO.dificil*REGLAS.MULTIPLICADOR_MASTER if id=="master" else REGLAS.PUNTOS_ACIERTO[id])
			var rapida=is_equal_approx(delta,base+REGLAS.BONUS_RAPIDA) or is_equal_approx(delta,base*2+REGLAS.BONUS_RAPIDA)
			var modificador=float(REGLAS.BONUS_RAPIDA) if rapida else -REGLAS.PENALIZACION_LENTITUD
			base_total+=delta-modificador
			if rapida:rapidez+=1
			else:lentitud+=REGLAS.PENALIZACION_LENTITUD
			filas[id].aciertos+=1
			filas[id].turnos+=1
			if rapida:filas[id].rapidas+=1
		elif motivo.begins_with("fallo_"):
			var id=motivo.trim_prefix("fallo_")
			if filas.has(id):filas[id].turnos+=1
			fallos-=delta
		elif delta>0:bonos+=delta
	var resumen=["Base "+PUNTOS.texto(base_total)]
	for dato in [["Rapidez +",rapidez],["Lentitud −",lentitud],["Bonos +",bonos],["Fallos −",fallos]]:
		if dato[1]>0:resumen.append(dato[0]+PUNTOS.texto(dato[1]))
	return {"puntaje":PUNTOS.texto(g.puntaje),"saldo":g.saldo_compra,"aciertos":g.respondidas_totales-g.fallos_totales,"respondidas":g.respondidas_totales,"fallos":g.fallos_totales,"rapidas":int(rapidez),"filas":filas,"desglose":"   ·   ".join(resumen),"desenlace":g._desenlace}

func mostrar(g: Node,titulo: String,detalle: String) -> void:
	datos=resumir(g)
	theme=load("res://assets/fonts/theme_principal.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo=ColorRect.new()
	fondo.color=Color(0.09,0.17,0.19,0.70)
	fondo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lienzo=Control.new()
	_lienzo.size=Vector2(1920,1080)
	_lienzo.clip_contents=true
	add_child(_lienzo)
	_ui=UI.new(_lienzo)
	var hoja=Control.new()
	_ui.rect(hoja,Rect2(210,70.5,1500,919))
	_ui.texto("Resultados",Rect2(0,58,1500,76),62,UI.PAPEL,true,1,hoja)
	_ui.texto("VICTORIA" if titulo=="VICTORIA" else "FIN DE PARTIDA",Rect2(0,20,1500,32),23,Color("a8c0c5"),false,1,hoja)
	_ui.detalle(Rect2(440,144,620,10),"linea",Color("a8c0c5"),hoja)
	var izquierda=_ui.panel(Rect2(0,190,430,650),hoja)
	_ui.texto("PUNTAJE FINAL",Rect2(30,28,370,38),25,Color("a8c0c5"),true,1,izquierda)
	_ui.texto(datos.puntaje,Rect2(30,58,370,150),100 if datos.puntaje.length()>5 else 126,UI.PAPEL,true,1,izquierda)
	_ui.detalle(Rect2(75,213,280,10),"linea",UI.TINTA,izquierda)
	_ui.imagen(load("res://assets/sprites/heroe/heroe_idle.png" if titulo=="VICTORIA" else "res://assets/sprites/heroe/heroe_herido.png"),Rect2(80,228,270,300),izquierda)
	_ui.texto("Partida perfecta" if detalle=="Partida perfecta" else ("Aventura completada" if titulo=="VICTORIA" else "Fin de la aventura"),Rect2(25,531,380,60),31,UI.PAPEL,true,1,izquierda)
	_ui.texto(detalle,Rect2(25,591,380,42),23,Color("a8c0c5"),false,1,izquierda)
	var tabla=_ui.panel(Rect2(454,190,1046,650),hoja)
	for i in 3:
		_ui.texto(["%d / %d" % [datos.aciertos,datos.respondidas],str(datos.fallos),str(datos.rapidas)][i],Rect2(28+i*335,22,320,70),59,UI.PAPEL,true,1,tabla)
		_ui.texto(["Aciertos","Intentos perdidos","Respuestas rápidas"][i],Rect2(28+i*335,91,320,35),25,Color("a8c0c5"),false,1,tabla)
	_ui.detalle(Rect2(36,154,974,1),"separador",UI.TINTA,tabla)
	_ui.texto("EL RECORRIDO",Rect2(40,168,460,36),24,UI.TINTA,true,0,tabla)
	_ui.texto("ACIERTOS",Rect2(565,168,190,36),22,Color("a8c0c5"),true,2,tabla)
	_ui.texto("RÁPIDAS",Rect2(790,168,206,36),22,Color("a8c0c5"),true,2,tabla)
	var orden=REGLAS.ORDEN_DIFICULTADES.duplicate()
	if datos.filas.master.turnos==0:orden.erase("master")
	for i in orden.size():
		var id=orden[i]
		var fila=datos.filas[id]
		var y=202+i*(46 if orden.size()==4 else 56)
		_ui.texto({"facil":"Fácil","intermedio":"Media","dificil":"Difícil","master":"Master"}[id],Rect2(40,y,460,42),29,UI.PAPEL,true,0,tabla)
		_ui.texto("%d / %d" % [fila.aciertos,fila.turnos] if fila.turnos>0 else "—",Rect2(565,y,190,42),29,UI.PAPEL,false,2,tabla)
		_ui.texto(str(fila.rapidas) if fila.turnos>0 else "—",Rect2(790,y,206,42),29,UI.PAPEL,false,2,tabla)
		_ui.detalle(Rect2(40,y+43,956,1),"separador",Color(UI.TINTA,0.55),tabla)
	_ui.texto(datos.desglose,Rect2(40,391,956,55),23,Color("a8c0c5"),false,1,tabla)
	_ui.detalle(Rect2(40,450,956,1),"separador",UI.TINTA,tabla)
	var icono=_ui.imagen(load("res://assets/ui/comodines/tutor.svg"),Rect2(59,480,96,96),tabla)
	var tinta=ShaderMaterial.new()
	tinta.shader=load("res://assets/shaders/icono_tienda.gdshader")
	icono.material=tinta
	_ui.texto("Devolución del tutor",Rect2(195,474,785,44),32,UI.PAPEL,true,0,tabla)
	_ui.texto("Revisa las respuestas de tu partida.",Rect2(195,522,785,42),26,Color("a8c0c5"),false,0,tabla)
	boton_tutor=_ui.boton("Escuchar al tutor",Rect2(195,575,290,49),func():g.get_node("PantallaFin/Tutor").pressed.emit(),tabla)
	_ui.boton("Volver al menú",Rect2(0,864,285,55),func():g.get_node("PantallaFin/Menu").pressed.emit(),hoja)
	_ui.boton("Nueva aventura",Rect2(1190,864,310,55),func():g.get_node("PantallaFin/Reiniciar").pressed.emit(),hoja)
	var saldo=HBoxContainer.new()
	saldo.alignment=BoxContainer.ALIGNMENT_CENTER
	saldo.add_theme_constant_override("separation",12)
	_ui.rect(saldo,Rect2(500,864,500,55),hoja)
	var moneda=MONEDA.new()
	moneda.custom_minimum_size=Vector2(36,36)
	moneda.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	saldo.add_child(moneda)
	for dato in [[str(datos.saldo),30,UI.PAPEL],["Monedas restantes",23,Color("a8c0c5")]]:
		var n=Label.new()
		n.text=dato[0]
		n.add_theme_font_size_override("font_size",dato[1])
		n.add_theme_color_override("font_color",dato[2])
		n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		saldo.add_child(n)
	resized.connect(_centrar)
	_centrar()
	boton_tutor.grab_focus()

func _centrar() -> void:
	if not is_instance_valid(_lienzo):return
	var escala=minf(size.x/1920.0,size.y/1080.0)
	_lienzo.scale=Vector2.ONE*escala
	_lienzo.position=(size-Vector2(1920,1080)*escala)*0.5
