extends CanvasLayer
## Tutor real: mantiene el contrato de consultas y consumo del controlador.
signal cerrado
signal reintentar
const UI=preload("res://scripts/hud/ui_aventura.gd")
const LIENZO=Vector2(1920,1080)
var fondo: Panel
var titulo: Label
var contenido: RichTextLabel
var estado: Label
var boton_reintentar: Button
var boton_cerrar: Button
var siguiente: Button
var anterior: Button
var _lienzo: Control
var _ui: RefCounted
var _lectura: RichTextLabel
var _pagina_titulo: Label
var _contador: Label
var _paginas: Array[String]=[]
var _indice=0
var _es_pista=false
var _escritura: Tween
var _modo_ambiente=Node.PROCESS_MODE_INHERIT
var _ambiente_congelado=false

func _ready() -> void:
	layer=5
	fondo=Panel.new()
	fondo.theme=load("res://assets/fonts/theme_principal.tres")
	fondo.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.resized.connect(_centrar)
	ocultar()

func _centrar() -> void:
	if not is_instance_valid(_lienzo):return
	var factor=minf(fondo.size.x/LIENZO.x,fondo.size.y/LIENZO.y)
	_lienzo.scale=Vector2.ONE*factor
	_lienzo.position=(fondo.size-LIENZO*factor)*0.5

func _ambiente(congelar: bool) -> void:
	var nodo=get_parent().get_node_or_null("FondoCombate/Ambiente")
	if not is_instance_valid(nodo):return
	if congelar and not _ambiente_congelado:
		_modo_ambiente=nodo.process_mode
		nodo.process_mode=Node.PROCESS_MODE_DISABLED
		_ambiente_congelado=true
	elif not congelar and _ambiente_congelado:
		nodo.process_mode=_modo_ambiente
		_ambiente_congelado=false

func mostrar(encabezado: String,texto: String,detalle: String,permite_reintento: bool,es_pista: bool,cargando: bool=false) -> void:
	_es_pista=es_pista
	if _escritura and _escritura.is_valid():_escritura.kill()
	for hijo in fondo.get_children():
		fondo.remove_child(hijo)
		hijo.queue_free()
	# Copia explícita para no reutilizar el buffer de otro shader de pantalla.
	var copia=BackBufferCopy.new()
	copia.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	fondo.add_child(copia)
	var efecto=ColorRect.new()
	efecto.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var material_blur=ShaderMaterial.new()
	material_blur.shader=load("res://assets/shaders/desenfoque_tutor.gdshader")
	efecto.material=material_blur
	fondo.add_child(efecto)
	efecto.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lienzo=Control.new()
	_lienzo.size=LIENZO
	_lienzo.clip_contents=true
	fondo.add_child(_lienzo)
	_ui=UI.new(_lienzo)
	# Texto completo preservado para accesibilidad, reintentos y pruebas; el lector
	# muestra páginas aparte sin recortar ni modificar la respuesta recibida.
	contenido=RichTextLabel.new()
	contenido.bbcode_enabled=false
	contenido.text=texto
	contenido.hide()
	_lienzo.add_child(contenido)
	var origen=detalle.replace(" · El tiempo está en pausa","").replace("El tiempo está en pausa","").strip_edges()
	if es_pista:
		_ui.detalle(Rect2(560,760,1240,260),"dialogo")
		# Placa anclada a la esquina superior izquierda del recuadro.
		_ui.detalle(Rect2(580,705,285,65),"nombre")
		titulo=_ui.texto("EL TUTOR",Rect2(601,714,240,45),29,UI.PAPEL,true,1)
		_pagina_titulo=_ui.texto("Preparando pista…" if cargando else "Pista",Rect2(690,790,990,38),28,Color("a8c0c5"),true)
		_lectura=_crear_lector(Rect2(690,838,1000,120),34,false)
		estado=_ui.texto(origen,Rect2(690,977,970,26),19,Color("a8c0c5"))
		boton_cerrar=UI.ControlDialogo.new()
		boton_cerrar.cerrar=true
		boton_cerrar.tooltip_text="Cerrar pista"
		_ui.rect(boton_cerrar,Rect2(1734,772,52,52))
		siguiente=UI.ControlDialogo.new()
		siguiente.tooltip_text="Continuar"
		_ui.rect(siguiente,Rect2(1724,954,52,52))
		boton_reintentar=_ui.boton("Reintentar",Rect2(1370,967,280,44),func():reintentar.emit())
		_ui.imagen(load("res://assets/sprites/tutor/tutor.png"),Rect2(40,405,620,900))
		_paginas=_dividir_pista(texto)
		_ambiente(true)
	else:
		_ui.texto("El tutor dice",Rect2(180,112.5,1560,76),60,UI.PAPEL,true,1)
		_ui.detalle(Rect2(630,206.5,660,10),"linea",Color("a8c0c5"))
		_ui.imagen(load("res://assets/sprites/tutor/tutor.png"),Rect2(180,278.5,450,600))
		_ui.texto("EL TUTOR",Rect2(200,906.5,410,42),29,UI.PAPEL,true,1)
		var panel=_ui.panel(Rect2(690,284.5,1050,584))
		_pagina_titulo=_ui.texto("Revisando tu partida…" if cargando else "Una mirada a tu partida",Rect2(40,25,970,66),36,UI.PAPEL,true,0,panel)
		estado=_ui.texto(origen,Rect2(40,94,970,40),22,Color("a8c0c5"),false,0,panel)
		_ui.detalle(Rect2(40,147,970,1),"separador",UI.TINTA,panel)
		_lectura=_crear_lector(Rect2(40,174,970,360),30,true,panel)
		boton_cerrar=_ui.boton("Volver a resultados",Rect2(690,910.5,300,57),_cerrar)
		anterior=_ui.boton("Anterior",Rect2(1060,910.5,225,57),_retroceder)
		siguiente=_ui.boton("Siguiente",Rect2(1515,910.5,225,57),_avanzar)
		_contador=_ui.texto("",Rect2(1295,910.5,210,57),25,Color("a8c0c5"),false,1)
		boton_reintentar=_ui.boton("Reintentar",Rect2(1375,815,300,45),func():reintentar.emit())
		_paginas.assign(texto.split("\n\n",false))
		if _paginas.is_empty():_paginas.append(texto)
		_ambiente(false)
	boton_reintentar.visible=permite_reintento
	if es_pista:boton_cerrar.pressed.connect(_cerrar)
	if es_pista:siguiente.pressed.connect(_avanzar)
	siguiente.visible=not cargando and not permite_reintento
	if is_instance_valid(anterior):anterior.visible=not es_pista and not cargando and not permite_reintento
	_indice=0
	_renderizar_pagina(not cargando)
	_centrar()
	fondo.show()
	boton_cerrar.grab_focus()

func _crear_lector(rect: Rect2,tamano: int,scroll: bool,padre: Control=null) -> RichTextLabel:
	var n=RichTextLabel.new()
	n.bbcode_enabled=false
	n.selection_enabled=true
	n.scroll_active=scroll
	n.add_theme_font_size_override("normal_font_size",tamano)
	n.add_theme_color_override("default_color",UI.PAPEL)
	_ui.rect(n,rect,padre)
	return n

func _dividir_pista(texto: String) -> Array[String]:
	var paginas: Array[String]=[]
	var fuente=fondo.get_theme_font("font")
	var pagina=""
	# Medición real, incluidos saltos de línea y palabras muy largas.
	for letra in texto:
		var candidato=pagina+letra
		var medida=fuente.get_multiline_string_size(candidato,HORIZONTAL_ALIGNMENT_LEFT,990,34,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
		if medida.y>112 and not pagina.is_empty():
			# Preferir fin de palabra sin perder el contenido restante.
			var corte=pagina.rfind(" ")
			if corte>pagina.length()/2:
				paginas.append(pagina.left(corte))
				pagina=pagina.substr(corte+1)+letra
			else:
				paginas.append(pagina)
				pagina=letra
		else:pagina=candidato
	if not pagina.is_empty() or paginas.is_empty():paginas.append(pagina)
	return paginas

func _renderizar_pagina(animar=true) -> void:
	if _escritura and _escritura.is_valid():_escritura.kill()
	var texto=_paginas[_indice]
	if not _es_pista:
		var corte=texto.find("\n")
		if corte>0:
			_pagina_titulo.text=texto.left(corte)
			texto=texto.substr(corte+1)
		elif _indice>0:_pagina_titulo.text="Para seguir practicando" if texto.begins_with("Para seguir") else "El tutor dice"
		anterior.disabled=_indice==0
		_contador.text="%d / %d" % [_indice+1,_paginas.size()]
	_lectura.text=texto
	_lectura.scroll_to_line(0)
	_lectura.visible_ratio=0.0 if animar and _es_pista and DisplayServer.get_name()!="headless" else 1.0
	if _lectura.visible_ratio<1:
		_escritura=create_tween()
		_escritura.tween_property(_lectura,"visible_ratio",1.0,minf(1.6,texto.length()/90.0))

func _avanzar() -> void:
	if _lectura.visible_ratio<1:
		if _escritura and _escritura.is_valid():_escritura.kill()
		_lectura.visible_ratio=1
	elif _indice+1<_paginas.size():
		_indice+=1
		_renderizar_pagina()
	elif _es_pista:_cerrar()

func _retroceder() -> void:
	_indice=maxi(0,_indice-1)
	_renderizar_pagina(false)

func _cerrar() -> void:
	ocultar()
	cerrado.emit()

func ocultar() -> void:
	if _escritura and _escritura.is_valid():_escritura.kill()
	if is_instance_valid(fondo):fondo.hide()
	_ambiente(false)

func abierto() -> bool:
	return is_instance_valid(fondo) and fondo.visible

func _unhandled_key_input(event: InputEvent) -> void:
	if not abierto():return
	if event.is_action_pressed("ui_cancel"):
		_cerrar()
		get_viewport().set_input_as_handled()
