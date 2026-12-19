extends SceneTree
## Propuestas visuales aisladas. No se conectan a Gemini, partidas ni guardados.
const MARCO=preload("res://scripts/hud/marco_decorado.gd")
const PANEL=preload("res://scripts/hud/marco_panel_tienda.gd")
const MONEDA=preload("res://scripts/hud/moneda.gd")
const VIDA=preload("res://scripts/hud/corazones.gd")
const RESPUESTA=preload("res://scripts/hud/marco_respuesta.gd")
const TRAZO=preload("res://scripts/hud/trazos_tienda.gd")
const TINTA=Color("313c3d")
const PAPEL=Color("e1f2f5")
const SUAVE=Color("a8c0c5")
const BASE=Color("4b6d79")
var pantalla: Control
var capa: Control
var animacion: Tween
var retrato: Texture2D
var modo="resultados"
var texto_dialogo: Label
var dialogo: Control
var escritura: Tween
var indice_dialogo=0
var exportando=false
var partida_congelada: Control
var desenfoque: ShaderMaterial
var ventana_partida: SubViewport
const LIENZO=Vector2(1920,1080)

class ControlDialogo extends Button:
	var cerrar=false
	var realce=0.0
	var tiempo=0.0
	func _ready() -> void:
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		for estado in ["normal","hover","pressed","focus"]:
			add_theme_stylebox_override(estado,StyleBoxEmpty.new())
	func _process(delta: float) -> void:
		realce=move_toward(realce,1.0 if is_hovered() or has_focus() else 0.0,delta/0.18)
		tiempo+=delta
		queue_redraw()
	func _draw() -> void:
		var centro=size*0.5
		var tinta=Color("a8c0c5").lightened(realce*0.08)
		if cerrar:
			for signo in [-1,1]:
				TRAZO.linea(self,PackedVector2Array([centro+Vector2(-8,-8*signo),centro+Vector2(8,8*signo)]),tinta,2.5,false)
		else:
			centro.y+=sin(tiempo*3.0)*1.2
			draw_colored_polygon(PackedVector2Array([centro+Vector2(-10,-5),centro+Vector2(10,-5),centro+Vector2(0,7)]),tinta)
		if has_focus():draw_arc(centro,21,0,TAU,48,Color(tinta,0.5),1,true)

class Detalle extends Control:
	var tipo="linea"
	var color=Color("394747")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if tipo=="dialogo":
			# Cuerpo regular con chaflanes iguales; solo la cola sobresale.
			var puntos=PackedVector2Array([Vector2(14,0),Vector2(size.x-14,0),Vector2(size.x,14),Vector2(size.x,size.y-14),Vector2(size.x-14,size.y),Vector2(14,size.y),Vector2(0,size.y-14),Vector2(0,98),Vector2(-38,38),Vector2(0,62),Vector2(0,14)])
			draw_colored_polygon(puntos,Color("44616b"))
			TRAZO.linea(self,puntos,Color("313c3d"),4.5)
			for dentro in Geometry2D.offset_polygon(puntos,-8.0,Geometry2D.JOIN_MITER):
				TRAZO.linea(self,dentro,Color("394747"),1.5)
		elif tipo=="nombre":
			var puntos=PackedVector2Array([Vector2(0,8),Vector2(size.x-18,0),Vector2(size.x,size.y-10),Vector2(12,size.y)])
			draw_colored_polygon(puntos,Color("313c3d"))
			TRAZO.linea(self,puntos,Color("a8c0c5"),1.5)
		elif tipo=="linea":
			TRAZO.linea(self,PackedVector2Array([Vector2(0,size.y/2),Vector2(size.x,size.y/2)]),color,1.4,false)
			var c=Vector2(size.x/2,size.y/2)
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,-5),c+Vector2(5,0),c+Vector2(0,5),c-Vector2(5,0)]),color)
		elif tipo=="separador":
			TRAZO.linea(self,PackedVector2Array([Vector2.ZERO,Vector2(size.x,0)]),color,1.0,false)
		elif tipo=="sello":
			draw_arc(size/2,70,0,TAU,96,color,2,true)
			draw_arc(size/2,62,0,TAU,96,color,1,true)
			for i in 4:
				var c=size/2+Vector2.from_angle(i*PI/2)*78
				draw_colored_polygon(PackedVector2Array([c+Vector2(0,-4),c+Vector2(4,0),c+Vector2(0,4),c-Vector2(4,0)]),color)

func _initialize() -> void:
	call_deferred("preparar")

func preparar() -> void:
	DisplayServer.window_set_title("Quiz Adventure · Propuestas de resultados y tutor")
	pantalla=Control.new()
	pantalla.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pantalla.theme=load("res://assets/fonts/theme_principal.tres")
	root.add_child(pantalla)
	var margen=ColorRect.new()
	margen.color=Color("263b40")
	margen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	pantalla.add_child(margen)
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pantalla.resized.connect(_centrar_lienzo)
	var imagen=Image.load_from_file(ProjectSettings.globalize_path("res://tests/propuestas/assets/tutor-concepto.png"))
	retrato=ImageTexture.create_from_image(imagen)
	exportando="--exportar" in OS.get_cmdline_user_args()
	_mostrar("resultados")
	if exportando:
		await process_frame
		await process_frame
		for vista in ["resultados","devolucion","pista"]:
			_mostrar(vista)
			await process_frame
			await RenderingServer.frame_post_draw
			var destino=ProjectSettings.globalize_path("res://../docs/propuestas/"+vista+".png")
			var error=root.get_texture().get_image().save_png(destino)
			print("PROPUESTA_EXPORTADA ",vista," ",error)
		exportando=false
		_mostrar("resultados")
	print("PROPUESTAS_LISTAS · datos de ejemplo · sin llamadas de IA")

func _rect(n: Control,r: Rect2,padre: Control=null) -> Control:
	(padre if padre else capa).add_child(n)
	n.position=r.position
	n.size=r.size
	# Label recalcula su mínimo al heredar la fuente; aplicar la caja final
	# después evita conservar la altura calculada cuando aún tenía ancho cero.
	if n is Label:n.set_deferred("size",r.size)
	return n

func _texto(s: String,r: Rect2,t: int=28,c: Color=PAPEL,negrita=false,alineacion: int=0,padre: Control=null) -> Label:
	var n=Label.new()
	n.text=s
	n.add_theme_font_size_override("font_size",t)
	n.add_theme_color_override("font_color",c)
	if negrita:n.add_theme_font_override("font",pantalla.theme.get_font("font","Button"))
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.horizontal_alignment=alineacion
	n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_rect(n,r,padre)
	return n

func _imagen(tex: Texture2D,r: Rect2,padre: Control=null) -> TextureRect:
	var n=TextureRect.new()
	n.texture=tex
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_rect(n,r,padre)
	return n

func _panel(r: Rect2,padre: Control=null) -> Control:
	var n=Control.new()
	_rect(n,r,padre)
	var marco=PANEL.new()
	n.add_child(marco)
	return n

func _detalle(r: Rect2,tipo="linea",color: Color=TINTA,padre: Control=null) -> void:
	var n=Detalle.new()
	n.tipo=tipo
	n.color=color
	_rect(n,r,padre)

func _boton(s: String,r: Rect2,accion: Callable,padre: Control=null) -> Button:
	var b=Button.new()
	b.text=s
	b.add_theme_font_size_override("font_size",27)
	b.add_theme_color_override("font_color",TINTA)
	b.add_theme_color_override("font_hover_color",TINTA)
	b.add_theme_color_override("font_focus_color",TINTA)
	for estado in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(estado,StyleBoxEmpty.new())
	_rect(b,r,padre)
	var borde=PANEL.new()
	borde.variante=1
	b.add_child(borde)
	borde.show_behind_parent=true
	b.pressed.connect(accion)
	return b

func _encabezado(padre: Control,titulo: String,subtitulo: String) -> void:
	_texto(subtitulo,Rect2(0,20,1500,32),23,SUAVE,false,1,padre)
	_texto(titulo,Rect2(0,58,1500,76),62,PAPEL,true,1,padre)
	_detalle(Rect2(440,144,620,10),"linea",SUAVE,padre)

func _fondo() -> void:
	_imagen(load("res://assets/fondos/fondo_combate.png"),Rect2(0,0,1920,1080))
	var velo=ColorRect.new()
	velo.color=Color(0.09,0.17,0.19,0.70)
	velo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_rect(velo,Rect2(0,0,1920,1080))

func _mostrar(vista: String) -> void:
	modo=vista
	if animacion and animacion.is_valid():animacion.kill()
	if escritura and escritura.is_valid():escritura.kill()
	if is_instance_valid(capa):
		pantalla.remove_child(capa)
		capa.queue_free()
	capa=Control.new()
	capa.size=LIENZO
	capa.clip_contents=true
	pantalla.add_child(capa)
	_centrar_lienzo()
	if vista!="pista":_fondo()
	match vista:
		"resultados":_resultados()
		"devolucion":_devolucion()
		"pista":_pista()
	# Navegación del prototipo, fuera del área de presentación del diseño.
	for i in 3:
		var opciones=["resultados","devolucion","pista"]
		var b=_boton(["1 · Resultados","2 · Devolución","3 · Pista"][i],Rect2(38+i*225,24,212,43),func():_mostrar(opciones[i]))
		b.add_theme_font_size_override("font_size",20)
	_texto("PROPUESTAS VISUALES  ·  DATOS DE EJEMPLO",Rect2(1270,24,610,40),18,SUAVE,false,2)
	if not exportando:
		capa.modulate.a=0
		animacion=create_tween()
		animacion.tween_property(capa,"modulate:a",1.0,0.35)

func _centrar_lienzo() -> void:
	if not is_instance_valid(capa):return
	var factor=minf(pantalla.size.x/LIENZO.x,pantalla.size.y/LIENZO.y)
	capa.scale=Vector2.ONE*factor
	capa.position=(pantalla.size-LIENZO*factor)*0.5

func _resultados() -> void:
	var hoja=Control.new()
	_rect(hoja,Rect2(210,70.5,1500,919))
	_encabezado(hoja,"Resultados","DIFÍCIL COMPLETADO")
	var izquierda=_panel(Rect2(0,190,430,650),hoja)
	_texto("PUNTAJE FINAL",Rect2(30,28,370,38),25,SUAVE,true,1,izquierda)
	_texto("93",Rect2(30,58,370,150),126,PAPEL,true,1,izquierda)
	_detalle(Rect2(75,213,280,10),"linea",TINTA,izquierda)
	_imagen(load("res://assets/sprites/heroe/heroe_idle.png"),Rect2(80,228,270,300),izquierda)
	_texto("Un paso más lejos",Rect2(25,540,380,44),32,PAPEL,true,1,izquierda)
	_texto("Superaste las tres dificultades.",Rect2(25,584,380,36),23,SUAVE,false,1,izquierda)
	var tabla=_panel(Rect2(454,190,1046,650),hoja)
	for i in 3:
		var x=28+i*335
		_texto(["14 / 15","1","14"][i],Rect2(x,22,320,70),59,PAPEL,true,1,tabla)
		_texto(["Aciertos","Intento perdido","Respuestas rápidas"][i],Rect2(x,91,320,35),25,SUAVE,false,1,tabla)
	_detalle(Rect2(36,154,974,1),"separador",TINTA,tabla)
	_texto("EL RECORRIDO",Rect2(40,168,460,36),24,TINTA,true,0,tabla)
	_texto("ACIERTOS",Rect2(565,168,190,36),22,SUAVE,true,2,tabla)
	_texto("RÁPIDAS",Rect2(790,168,206,36),22,SUAVE,true,2,tabla)
	for i in 3:
		var y=216+i*56
		_texto(["Fácil","Media","Difícil"][i],Rect2(40,y,460,46),31,PAPEL,true,0,tabla)
		_texto(["5 / 5","5 / 5","4 / 5"][i],Rect2(565,y,190,46),31,PAPEL,false,2,tabla)
		_texto(["5","5","4"][i],Rect2(790,y,206,46),31,PAPEL,false,2,tabla)
		_detalle(Rect2(40,y+49,956,1),"separador",Color(TINTA,0.55),tabla)
	_texto("Base 72     ·     Rapidez +14     ·     Bloques +10     ·     Fallos −3",Rect2(40,392,956,42),25,SUAVE,false,1,tabla)
	_detalle(Rect2(40,450,956,1),"separador",TINTA,tabla)
	var icono=_imagen(load("res://assets/ui/comodines/tutor.svg"),Rect2(59,480,96,96),tabla)
	var tinta=ShaderMaterial.new()
	tinta.shader=load("res://assets/shaders/icono_tienda.gdshader")
	icono.material=tinta
	_texto("Devolución del tutor",Rect2(195,474,785,44),32,PAPEL,true,0,tabla)
	_texto("Revisa cada respuesta y encuentra tu próximo reto.",Rect2(195,522,785,42),26,SUAVE,false,0,tabla)
	_boton("Escuchar al tutor",Rect2(195,575,290,49),func():_mostrar("devolucion"),tabla)
	_boton("Volver al menú",Rect2(0,864,285,55),func():_mostrar("resultados"),hoja)
	_boton("Nueva aventura",Rect2(1190,864,310,55),func():_mostrar("pista"),hoja)
	var saldo=HBoxContainer.new()
	saldo.alignment=BoxContainer.ALIGNMENT_CENTER
	saldo.add_theme_constant_override("separation",12)
	_rect(saldo,Rect2(500,864,500,55),hoja)
	var moneda=MONEDA.new()
	moneda.custom_minimum_size=Vector2(36,36)
	moneda.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	saldo.add_child(moneda)
	for dato in [["78",30,PAPEL],["Monedas restantes",23,SUAVE]]:
		var etiqueta=Label.new()
		etiqueta.text=dato[0]
		etiqueta.add_theme_font_size_override("font_size",dato[1])
		etiqueta.add_theme_color_override("font_color",dato[2])
		etiqueta.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		saldo.add_child(etiqueta)

func _devolucion() -> void:
	var hoja=Control.new()
	_rect(hoja,Rect2(180,88.5,1560,879))
	_texto("El tutor dice",Rect2(0,24,1560,76),60,PAPEL,true,1,hoja)
	_detalle(Rect2(450,118,660,10),"linea",SUAVE,hoja)
	_imagen(retrato,Rect2(0,190,450,600),hoja)
	var panel=_panel(Rect2(510,196,1050,584),hoja)
	_texto("Una mirada a tu partida",Rect2(40,30,960,54),39,PAPEL,true,0,panel)
	_texto("14 aciertos  ·  1 intento perdido  ·  Historial completo",Rect2(40,89,960,38),25,SUAVE,false,0,panel)
	_detalle(Rect2(40,147,970,1),"separador",TINTA,panel)
	_texto("PREGUNTA 15  ·  RESPUESTA INCORRECTA",Rect2(40,169,970,35),23,SUAVE,true,0,panel)
	_texto("¿Cuánto es 8 + 9?",Rect2(40,219,970,55),39,PAPEL,true,0,panel)
	_texto("Elegiste 18. El resultado es 17: puedes separar el 9 en 2 y 7, completar primero la decena con 8 + 2 y sumar después los 7 restantes.",Rect2(40,286,965,134),31,PAPEL,false,0,panel)
	_detalle(Rect2(40,444,970,1),"separador",TINTA,panel)
	_texto("PARA SEGUIR PRACTICANDO",Rect2(40,463,970,30),23,SUAVE,true,0,panel)
	_texto("Prueba esta estrategia con otras sumas cercanas a diez.",Rect2(40,503,970,50),29,PAPEL,false,0,panel)
	_texto("EL TUTOR",Rect2(20,818,410,42),29,PAPEL,true,1,hoja)
	_boton("Volver a resultados",Rect2(510,822,300,57),func():_mostrar("resultados"),hoja)
	_boton("Otra observación",Rect2(1245,822,315,57),_otra_observacion,hoja)
	_texto("15 / 15",Rect2(1000,824,215,50),27,SUAVE,false,2,hoja)

func _otra_observacion() -> void:
	# Demuestra el mismo lector con texto distinto, sin simular una consulta real.
	_mostrar("devolucion")
	var etiquetas=capa.find_children("*","Label",true,false)
	for n in etiquetas:
		if n.text=="PREGUNTA 15  ·  RESPUESTA INCORRECTA":n.text="PREGUNTA 7  ·  ACIERTO"
		elif n.text=="¿Cuánto es 8 + 9?":n.text="¿Cuánto es 5 + 5?"
		elif n.text.begins_with("Elegiste 18."):n.text="Elegiste 10 y acertaste. Una forma de comprobar esta suma es pensar en dos grupos iguales de cinco. El resultado observado es correcto."
		elif n.text=="15 / 15":n.text="7 / 15"
		elif n.text.begins_with("Prueba esta estrategia"):n.text="Puedes practicar con otros pares de grupos iguales."

func _crear_partida_congelada() -> void:
	# Usa directamente el encuadre de combate.tscn. Se retira el controlador
	# antes de entrar al árbol: esta propuesta no inicia red, reloj ni guardados.
	ventana_partida=SubViewport.new()
	ventana_partida.size=Vector2i(1920,1080)
	ventana_partida.gui_disable_input=true
	ventana_partida.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	capa.add_child(ventana_partida)
	partida_congelada=load("res://scenes/combate.tscn").instantiate()
	partida_congelada.set_script(null)
	for nodo in partida_congelada.get_children():
		if not nodo.name in ["FondoCombate","Ambiente","Enunciado","Heroe","Enemigo","HUD","Respuestas","CapaVida"]:
			nodo.free()
	partida_congelada.process_mode=Node.PROCESS_MODE_DISABLED
	ventana_partida.add_child(partida_congelada)
	partida_congelada.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	partida_congelada.get_node("Enunciado/Texto").text="¿Cuánto es 8 + 9?"
	var opciones=partida_congelada.get_node("Respuestas").get_children()
	for i in opciones.size():opciones[i].text=["17","18","16","19"][i]
	partida_congelada.get_node("CapaVida/Corazones").configurar(3,6)
	partida_congelada.get_node("CapaVida/SaldoCompra/Cantidad").text="78"
	var inventario=preload("res://scripts/tienda_partida.gd").vacio()
	inventario.tutor={"comprados":1,"disponibles":1,"usados":0}
	partida_congelada.get_node("CapaVida/Comodines").actualizar(inventario,true,false,false,false,false,true,false)
	var imagen=_imagen(ventana_partida.get_texture(),Rect2(0,0,1920,1080))
	desenfoque=ShaderMaterial.new()
	desenfoque.shader=load("res://tests/propuestas/desenfoque_partida.gdshader")
	desenfoque.set_shader_parameter("enfoque",1.0)
	imagen.material=desenfoque

func _pista() -> void:
	_crear_partida_congelada()
	dialogo=Control.new()
	_rect(dialogo,Rect2(0,0,1920,1080))
	_detalle(Rect2(560,760,1240,260),"dialogo",TINTA,dialogo)
	_detalle(Rect2(710,705,285,65),"nombre",TINTA,dialogo)
	_texto("EL TUTOR",Rect2(731,714,240,45),29,PAPEL,true,1,dialogo)
	_texto("Pista",Rect2(690,790,1000,38),28,SUAVE,true,0,dialogo)
	texto_dialogo=_texto("",Rect2(690,838,1000,116),34,PAPEL,false,0,dialogo)
	indice_dialogo=0
	_revelar_dialogo()
	_texto("Tiempo en pausa  ·  01:18",Rect2(1320,684,480,46),25,TINTA,true,2,dialogo)
	var cerrar=ControlDialogo.new()
	cerrar.cerrar=true
	cerrar.tooltip_text="Cerrar pista y volver a la pregunta"
	_rect(cerrar,Rect2(1734,772,52,52),dialogo)
	cerrar.pressed.connect(_cerrar_dialogo)
	var siguiente=ControlDialogo.new()
	siguiente.tooltip_text="Continuar el diálogo"
	_rect(siguiente,Rect2(1724,954,52,52),dialogo)
	siguiente.pressed.connect(_avanzar_dialogo)
	# Último en el orden de dibujo: mano por encima de la viñeta. La base del
	# retrato termina fuera de pantalla, como un personaje que emerge desde abajo.
	_imagen(retrato,Rect2(40,405,620,900),dialogo)

func _revelar_dialogo() -> void:
	if escritura and escritura.is_valid():escritura.kill()
	var paginas=["Prueba a separar el segundo número para completar primero una decena. Después suma lo que te quede.","Tómate un momento para comprobar cada paso. El tiempo seguirá en pausa hasta que vuelvas a la pregunta."]
	texto_dialogo.text=paginas[indice_dialogo%2]
	indice_dialogo+=1
	texto_dialogo.visible_ratio=0.0 if not exportando else 1.0
	if not exportando:
		escritura=create_tween()
		escritura.tween_property(texto_dialogo,"visible_ratio",1.0,0.85)

func _avanzar_dialogo() -> void:
	if texto_dialogo.visible_ratio<1.0:
		if escritura and escritura.is_valid():escritura.kill()
		texto_dialogo.visible_ratio=1.0
	elif indice_dialogo>=2:
		_cerrar_dialogo()
	else:
		_revelar_dialogo()

func _cerrar_dialogo() -> void:
	# Solo se previsualiza el cierre: no existe una partida real en esta escena.
	if escritura and escritura.is_valid():escritura.kill()
	animacion=create_tween()
	animacion.set_parallel(true)
	animacion.tween_property(dialogo,"modulate:a",0.0,0.2)
	animacion.tween_property(desenfoque,"shader_parameter/enfoque",0.0,0.2)
	animacion.chain().tween_callback(dialogo.hide)
