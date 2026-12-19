extends HBoxContainer
signal uso_solicitado(id: String)
const Tienda := preload("res://scripts/tienda_partida.gd")
var cantidades := {}

func _ready() -> void:
	add_theme_constant_override("separation", 12)
	alignment = BoxContainer.ALIGNMENT_END
	for objeto in Tienda.CATALOGO:
		var pieza := Button.new()
		pieza.visible = false
		pieza.flat = true
		for estado in ["normal","hover","pressed","disabled"]:
			pieza.add_theme_stylebox_override(estado,StyleBoxEmpty.new())
		var foco := StyleBoxFlat.new()
		foco.bg_color = Color.TRANSPARENT
		foco.border_color = Color("a8d8c8")
		foco.set_border_width_all(2)
		foco.set_corner_radius_all(28)
		pieza.add_theme_stylebox_override("focus",foco)
		pieza.pressed.connect(func():uso_solicitado.emit(objeto.id))
		pieza.custom_minimum_size = Vector2(56, 60)
		pieza.mouse_filter = Control.MOUSE_FILTER_STOP
		pieza.name = objeto.id
		add_child(pieza)
		var icono := TextureRect.new()
		icono.texture = load(objeto.icono)
		icono.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icono.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icono.size = Vector2(56, 56)
		icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pieza.add_child(icono)
		var cantidad := Label.new()
		cantidad.position = Vector2(38, 32)
		cantidad.add_theme_font_size_override("font_size", 22)
		cantidad.add_theme_color_override("font_color", Color("c5e2d5"))
		cantidad.add_theme_color_override("font_outline_color", Color("15343d"))
		cantidad.add_theme_constant_override("outline_size", 6)
		cantidad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pieza.add_child(cantidad)
		cantidades[objeto.id] = {"pieza":pieza, "icono":icono, "cantidad":cantidad}
	actualizar(Tienda.vacio())

func actualizar(inventario: Dictionary, puede_usar: bool = false, mitad_aplicada: bool = false, congelado: bool = false, escudo: bool = false, doble: bool = false, tutor_listo: bool = false, pista_leida: bool = false) -> void:
	var hay_comprados := false
	for objeto in Tienda.CATALOGO:
		if not cantidades.has(objeto.id):
			continue
		var n := int(inventario[objeto.id].disponibles)
		var item: Dictionary = cantidades[objeto.id]
		# La barra representa las compras de esta partida, no el catálogo.
		# Los comprados conservan sus estados de disponible, activo o usado.
		var comprado := int(inventario[objeto.id].comprados)>0
		item.pieza.visible = comprado
		hay_comprados = hay_comprados or comprado
		item.icono.modulate = Color.WHITE if n > 0 else Color(0.65,0.73,0.73,0.6)
		item.cantidad.text = str(n) if n > 0 else ""
		item.pieza.tooltip_text = "%s · %d disponible(s)\n%s" % [objeto.nombre,n,objeto.descripcion]
		var aplicado: bool = (objeto.id=="mitad" and mitad_aplicada) or (objeto.id=="congelar" and congelado) or (objeto.id=="escudo" and escudo) or (objeto.id=="doble" and doble)
		item.pieza.disabled = not puede_usar or n<=0 or aplicado or objeto.id=="corazon"
		if objeto.id=="tutor":
			item.pieza.disabled = not puede_usar or (not pista_leida and (not tutor_listo or n<=0))
			if pista_leida:
				item.icono.modulate=Color(1.15,1.3,1.25,1)
				item.pieza.tooltip_text="Volver a leer la pista de esta pregunta"
		item.pieza.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not item.pieza.disabled else Control.CURSOR_ARROW
		if aplicado:
			item.icono.modulate = Color(1.15,1.3,1.25,1)
			item.pieza.tooltip_text = objeto.nombre + " · activo en esta pregunta"
			if objeto.id=="escudo":
				item.pieza.tooltip_text = "Escudo · protege del siguiente fallo"
			elif objeto.id=="doble":
				item.pieza.tooltip_text = "Doble puntos · se aplica al siguiente acierto"
	visible = hay_comprados
