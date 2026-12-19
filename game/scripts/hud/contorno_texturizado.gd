extends Control
## Conserva el estilo del control y reemplaza únicamente su contorno liso.
const TRAZO:=preload("res://scripts/hud/trazos_tienda.gd")
var estilos: Dictionary={}
var _modo:=-1
var _foco:=false

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	set_process(get_parent() is Button)

func _process(_delta: float) -> void:
	var boton:=get_parent() as Button
	if not is_visible_in_tree():return
	var modo:=boton.get_draw_mode()
	var foco:=boton.has_focus()
	if modo!=_modo or foco!=_foco:
		_modo=modo
		_foco=foco
		queue_redraw()

func _borde(estilo: StyleBoxFlat) -> void:
	var ancho:=maxi(maxi(estilo.border_width_top,estilo.border_width_bottom),maxi(estilo.border_width_left,estilo.border_width_right))
	if ancho<1:return
	var radio:=float(maxi(maxi(estilo.corner_radius_top_left,estilo.corner_radius_top_right),maxi(estilo.corner_radius_bottom_left,estilo.corner_radius_bottom_right)))
	var rect:=Rect2(Vector2.ONE*ancho*0.5,size-Vector2.ONE*ancho)
	var forma:=TRAZO.redondeado(rect,maxf(1.0,radio)) if radio>0 else TRAZO.rectangulo(rect)
	TRAZO.linea(self,forma,estilo.border_color,ancho)

func _draw() -> void:
	if size.x<4 or size.y<4:return
	var clave:="panel"
	if get_parent() is Button:
		clave=["normal","pressed","hover","disabled","hover_pressed"][clampi((get_parent() as Button).get_draw_mode(),0,4)]
	if not estilos.has(clave):clave="normal" if estilos.has("normal") else "panel"
	if estilos.has(clave):_borde(estilos[clave])
	if get_parent() is Button and (get_parent() as Button).has_focus() and estilos.has("focus"):_borde(estilos.focus)
