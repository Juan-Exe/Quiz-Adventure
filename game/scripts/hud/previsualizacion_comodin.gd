extends Control
## Usa los mismos marcos nativos de pregunta, respuestas y corazones del combate.
## Todo el ejemplo es local: no solicita preguntas ni consume efectos de la partida.
const REGLAS:=preload("res://scripts/reglas.gd")
const MARCO:=preload("res://scripts/hud/marco_decorado.gd")
const RESPUESTA:=preload("res://scripts/hud/marco_respuesta.gd")
const CORAZONES:=preload("res://scripts/hud/corazones.gd")
const ESTILO:=preload("res://scripts/hud/estilo_tienda.gd")
const MEDIDA:=Vector2(780,700)
var comodin: String="mitad"
var segundos:=0.0
var puntos_base:=8
var _lienzo: Control
var _pregunta: Label
var _panel_pregunta: Control
var _marco_pregunta: Control
var _opciones: Array[Button]=[]
var _marcos: Array[Control]=[]
var _reloj: Label
var _vida: Control
var _aviso: Label
var _pista: Label
var _fase:=false
var _ganancia: HBoxContainer
var _ganancia_texto: Label

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	_lienzo=Control.new()
	_lienzo.size=MEDIDA
	add_child(_lienzo)
	_reloj=_texto("01:18",Rect2(550,10,210,55),42)
	_vida=CORAZONES.new()
	_vida.ancho_corazon=42
	_colocar(_vida,Rect2(25,10,250,75))
	_vida.configurar(3,6)
	_panel_pregunta=Panel.new()
	var fondo_pregunta:=StyleBoxFlat.new()
	fondo_pregunta.bg_color=ESTILO.INTERIOR
	_panel_pregunta.add_theme_stylebox_override("panel",fondo_pregunta)
	_colocar(_panel_pregunta,Rect2(15,120,750,148))
	var marco:=MARCO.new()
	_marco_pregunta=marco
	marco.set_meta("trazo_minimo_px",0.9)
	marco.tamano_esquina=32
	marco.grosor_exterior=3.0
	marco.separacion=8.0
	marco.color_borde=ESTILO.BORDE
	marco.color_esquina=ESTILO.BASE
	_panel_pregunta.add_child(marco)
	marco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pregunta=_texto("¿Cuánto es 5 + 5?",Rect2(40,161,700,68),46)
	for i in 4:
		var b:=Button.new()
		b.text=["10","15","20","25"][i]
		b.add_theme_font_size_override("font_size",42)
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE
		b.focus_mode=Control.FOCUS_NONE
		for estado in ["normal","hover","pressed","disabled","focus"]:
			b.add_theme_stylebox_override(estado,StyleBoxEmpty.new())
		_colocar(b,Rect2(20+(i%2)*385,310+floori(i/2.0)*130,355,100))
		var dibujo:=RESPUESTA.new()
		dibujo.set_meta("trazo_minimo_px",0.9)
		dibujo.color_fondo=ESTILO.INTERIOR
		dibujo.color_borde=ESTILO.BORDE
		dibujo.color_remate=ESTILO.BASE
		b.add_child(dibujo)
		dibujo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_opciones.append(b)
		_marcos.append(dibujo)
	_ganancia=HBoxContainer.new()
	_ganancia.alignment=BoxContainer.ALIGNMENT_CENTER
	_ganancia.add_theme_constant_override("separation",10)
	_colocar(_ganancia,Rect2(200,535,380,52))
	var moneda:=preload("res://scripts/hud/moneda.gd").new()
	moneda.custom_minimum_size=Vector2(40,40)
	moneda.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_ganancia.add_child(moneda)
	_ganancia_texto=Label.new()
	_ganancia_texto.add_theme_font_size_override("font_size",40)
	_ganancia_texto.add_theme_color_override("font_color",ESTILO.TEXTO)
	_ganancia_texto.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_ganancia.add_child(_ganancia_texto)
	_ganancia.hide()
	_aviso=_texto("",Rect2(10,600,760,90),35)
	_aviso.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_pista=_texto("",Rect2(40,285,700,270),37)
	_pista.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_pista.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var fondo:=StyleBoxFlat.new()
	fondo.bg_color=ESTILO.INTERIOR
	fondo.border_color=ESTILO.BORDE
	fondo.set_border_width_all(2)
	fondo.set_content_margin_all(20)
	_pista.add_theme_stylebox_override("normal",fondo)
	_pista.hide()
	resized.connect(_ajustar)
	get_window().size_changed.connect(func():_ajustar.call_deferred())
	visibility_changed.connect(_visibilidad)
	_ajustar()
	configurar(comodin,2)
	_visibilidad()

func _colocar(nodo: Control, rect: Rect2) -> void:
	nodo.position=rect.position
	nodo.size=rect.size
	_lienzo.add_child(nodo)
	if nodo is Label:nodo.set_deferred("size",rect.size)

func _texto(valor: String, rect: Rect2, tamano: int) -> Label:
	var label:=Label.new()
	label.text=valor
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size",tamano)
	label.add_theme_color_override("font_color",ESTILO.TEXTO)
	_colocar(label,rect)
	return label

func _ajustar() -> void:
	if not is_instance_valid(_lienzo):return
	var factor:=minf(size.x/MEDIDA.x,size.y/MEDIDA.y)
	_lienzo.scale=Vector2.ONE*factor
	_lienzo.position=(size-MEDIDA*factor)*0.5
	if is_instance_valid(_marco_pregunta):_marco_pregunta.queue_redraw()
	for marco in _marcos:marco.queue_redraw()

func _visibilidad() -> void:
	set_process(is_visible_in_tree() and DisplayServer.get_name()!="headless")

func configurar(id: String, checkpoint: int=2) -> void:
	comodin=id
	var dificultad: String=REGLAS.ORDEN_DIFICULTADES[clampi(checkpoint,0,3)]
	puntos_base=REGLAS.PUNTOS_ACIERTO.get(dificultad,0)
	if dificultad=="master":
		puntos_base=int(REGLAS.PUNTOS_ACIERTO.dificil*REGLAS.MULTIPLICADOR_MASTER)
	segundos=0.0
	_fase=false
	if not is_instance_valid(_pregunta):return
	_pregunta.text="¿Cuánto es 5 + 5?"
	_pista.hide()
	_ganancia.hide()
	_panel_pregunta.modulate.a=1
	_pregunta.modulate.a=1
	for i in 4:
		_opciones[i].text=["10","15","20","25"][i]
		_opciones[i].modulate.a=1
		_marcos[i].limpiar_resultado()
	_vida.visible=comodin in ["corazon","escudo"]
	_reloj.visible=comodin in ["congelar","cambiar","tutor"]
	var solo_vida:=comodin=="corazon"
	_panel_pregunta.visible=not solo_vida
	_pregunta.visible=not solo_vida
	_vida.ancho_corazon=75 if solo_vida else 42
	_vida.position=Vector2(181,255) if solo_vida else Vector2(25,10)
	_vida.configurar(3,6 if solo_vida else 9)
	var fila_superior:=_vida.visible or _reloj.visible
	_panel_pregunta.position.y=120 if fila_superior else 75
	_pregunta.position.y=161 if fila_superior else 116
	for i in 4:
		_opciones[i].visible=not solo_vida
		_opciones[i].position.y=(310 if fila_superior else 265)+floori(i/2.0)*130
	_reloj.text="01:18"
	_aviso.text="Vista previa"
	_actualizar()

func _process(delta: float) -> void:
	segundos=fmod(segundos+delta,6.0)
	if segundos<delta:
		configurar(comodin,REGLAS.ORDEN_DIFICULTADES.find("master") if puntos_base==16 else (2 if puntos_base==8 else 1))
	_actualizar()

func _actualizar() -> void:
	if not is_instance_valid(_pregunta):return
	var activo:=smoothstep(1.0,1.6,segundos)
	match comodin:
		"mitad":
			for i in [1,3]:_opciones[i].modulate.a=1.0-activo
			_aviso.text="50/50\nDos opciones incorrectas desaparecen."
		"congelar":
			_reloj.text="01:%02d"%(18-mini(2,int(segundos*2)))
			_aviso.text="Reloj congelado · 30 s" if activo>0 else "El tiempo empieza a descontarse."
		"corazon":
			if activo>0.5 and not _fase:
				_vida.actualizar(9)
				_fase=true
			_aviso.text="+1 corazón · 6 → 9 de vida" if _fase else "Un corazón por recuperar."
		"escudo":
			if activo>0.5 and not _fase:
				_marcos[1].establecer_resultado(Color("765860"))
				_fase=true
			_aviso.text="Escudo · daño 0\nLa penalización de monedas se conserva." if _fase else "Tu próximo fallo queda protegido."
		"doble":
			if activo>0.5 and not _fase:
				_marcos[0].establecer_resultado(Color("4e6f65"))
				_fase=true
			_ganancia.visible=_fase
			_ganancia.modulate.a=smoothstep(1.4,1.8,segundos)
			_ganancia_texto.text="+%d"%(puntos_base*2)
			_aviso.text="+%d base × 2 = +%d\nEl bono de rapidez se suma aparte."%[puntos_base,puntos_base*2] if _fase else "El siguiente acierto duplica su base."
		"cambiar":
			var nueva:=segundos>=2.0
			var alpha:=1.0-smoothstep(1.0,1.8,segundos) if not nueva else smoothstep(2.0,2.8,segundos)
			_pregunta.text="¿Cuánto es 6 + 6?" if nueva else "¿Cuánto es 5 + 5?"
			_pregunta.modulate.a=alpha
			_panel_pregunta.modulate.a=alpha
			for i in 4:
				_opciones[i].modulate.a=alpha
				_opciones[i].text=(["12","18","24","30"] if nueva else ["10","15","20","25"])[i]
			_aviso.text="Otra pregunta · el mismo 01:18."
		"tutor":
			_pista.visible=activo>0
			_pista.modulate.a=activo
			_pista.text="Pista del tutor\n\nPiensa en sumar dos grupos\nde cinco elementos."
			_aviso.text="Ejemplo de pista\nEl reloj sigue en pausa mientras lees."

func animar_compra(id: String) -> void:
	if id=="corazon" and comodin==id:
		configurar(id,2 if puntos_base==8 else (3 if puntos_base==16 else 1))
		segundos=1.55
		_actualizar()
