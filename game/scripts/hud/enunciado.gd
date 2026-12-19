@tool
extends Label
## El texto sigue siendo un Label editable, ajustado al interior del marco nativo.

@export_range(16,48,1) var tamano_minimo: int = 20:
	set(valor):
		tamano_minimo=clampi(valor,16,48)
		_solicitar_ajuste()
@export_range(24,64,1) var tamano_maximo: int = 45:
	set(valor):
		tamano_maximo=clampi(valor,24,64)
		_solicitar_ajuste()
var _ajustando := false

func _ready() -> void:
	get_parent().resized.connect(ajustar_texto)
	minimum_size_changed.connect(_solicitar_ajuste)
	ajustar_texto.call_deferred()

func _solicitar_ajuste() -> void:
	if not _ajustando:
		ajustar_texto.call_deferred()

func ajustar_texto() -> void:
	if _ajustando or not get_parent() is Panel:
		return
	_ajustando=true
	var panel:=get_parent() as Panel
	var estilo:=panel.get_theme_stylebox("panel")
	var interior:=panel.size-estilo.get_minimum_size()
	var disponible:=interior-Vector2(12,8)
	var fuente:=get_theme_font("font")
	var minimo:=mini(tamano_minimo,tamano_maximo)
	for tamano in range(tamano_maximo,minimo-1,-1):
		var medida:=fuente.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,maxf(disponible.x,1),tamano,-1,TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE)
		if medida.y<=disponible.y or tamano==minimo:
			if get_theme_font_size("font_size")!=tamano:
				add_theme_font_size_override("font_size",tamano)
			break
	position=Vector2(estilo.get_content_margin(SIDE_LEFT),estilo.get_content_margin(SIDE_TOP))
	size=interior
	_ajustando=false
