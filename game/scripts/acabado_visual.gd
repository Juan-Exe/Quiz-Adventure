extends CanvasLayer
## Acabado compartido y estático: no recibe input ni altera el tiempo de la partida.
const CONTORNO:=preload("res://scripts/hud/contorno_texturizado.gd")

func _ready() -> void:
	layer=40
	var papel:=ColorRect.new()
	papel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	papel.focus_mode=Control.FOCUS_NONE
	var acabado:=ShaderMaterial.new()
	acabado.shader=preload("res://assets/shaders/grano_ilustracion.gdshader")
	papel.material=acabado
	add_child(papel)
	papel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().node_added.connect(_nodo_nuevo)
	_revisar_arbol(get_tree().root)

func _nodo_nuevo(nodo: Node) -> void:
	if nodo is Button or nodo is Panel or nodo is PanelContainer:
		_decorar_id.call_deferred(nodo.get_instance_id())

func _decorar_id(id: int) -> void:
	if is_instance_id_valid(id):_decorar(instance_from_id(id))

func _revisar_arbol(nodo: Node) -> void:
	_decorar(nodo)
	for hijo in nodo.get_children():_revisar_arbol(hijo)

func _decorar(nodo: Node) -> void:
	if not is_instance_valid(nodo) or nodo.has_meta("acabado_contorno"):return
	if not (nodo is Button or nodo is Panel or nodo is PanelContainer):return
	var control:=nodo as Control
	var claves: Array=["normal","hover","pressed","disabled","focus","hover_pressed"] if nodo is Button else ["panel"]
	var originales: Dictionary={}
	for clave in claves:
		var estilo:=control.get_theme_stylebox(clave)
		if not estilo is StyleBoxFlat:continue
		var plano:=estilo as StyleBoxFlat
		if maxi(maxi(plano.border_width_left,plano.border_width_right),maxi(plano.border_width_top,plano.border_width_bottom))==0:continue
		originales[clave]=plano.duplicate()
		var limpio:=plano.duplicate() as StyleBoxFlat
		for lado in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:limpio.set_content_margin(lado,plano.get_content_margin(lado))
		limpio.set_border_width_all(0)
		control.add_theme_stylebox_override(clave,limpio)
	if originales.is_empty():return
	control.set_meta("acabado_contorno",true)
	var trazo:=CONTORNO.new()
	trazo.estilos=originales
	control.add_child(trazo)
