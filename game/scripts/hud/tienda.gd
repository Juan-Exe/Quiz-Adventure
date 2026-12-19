extends ScrollContainer
signal compra_solicitada(id: String)
const Tienda:=preload("res://scripts/tienda_partida.gd")
const MONEDA:=preload("res://scripts/hud/moneda.gd")
const MarcoTarjeta:=preload("res://scripts/hud/marco_tarjeta_tienda.gd")
const Previsualizacion:=preload("res://scripts/hud/previsualizacion_comodin.gd")
const DETALLES: Dictionary={
	"mitad":"Elimina dos respuestas incorrectas. Conserva las otras dos opciones y el tiempo restante.",
	"congelar":"Pausa el reloj durante 30 segundos. Puedes seguir leyendo y responder sin perder tiempo.",
	"corazon":"Recupera un corazón completo al comprarlo: tres cuadrados, sin superar la vida máxima.",
	"escudo":"Protege tu vida del siguiente fallo. La penalización de puntos y monedas se conserva.",
	"doble":"Duplica la base de tu próximo acierto. Los bonos van aparte; un fallo no lo consume.",
	"cambiar":"Recibe otra pregunta de la misma dificultad, conservando el tiempo y los efectos activos.",
	"tutor":"Recibe una pista sin revelar la respuesta. El reloj se pausa mientras consultas y lees."
}
const MarcoPanel := preload("res://scripts/hud/marco_panel_tienda.gd")
const ESTILO := preload("res://scripts/hud/estilo_tienda.gd")
const TINTA := ESTILO.NOMBRE
const PAPEL := ESTILO.TEXTO
# Medidas del conjunto de Figma. Solo se permite una escala uniforme del conjunto.
const MEDIDA := Vector2(1350,886)
var tarjetas: Dictionary={}
var grilla: Control
var seleccionado: String="mitad"
var previsualizacion: Control
var _nombre: Label
var _descripcion: RichTextLabel
var _icono: TextureRect
var _precio: Label
var _cantidad: Label
var _saldo: Label
var _compras: Control
var _bloque_ficha: Control
var _texto_compra: Label
var _moneda_compra: Control
var _checkpoint: int=-1
var _lienzo: Control
var _soporte: Control

func _ready() -> void:
	horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus=false
	_soporte=Control.new()
	_soporte.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_soporte.size_flags_vertical=Control.SIZE_EXPAND_FILL
	add_child(_soporte)
	_lienzo=Control.new()
	_lienzo.size=MEDIDA
	_soporte.add_child(_lienzo)
	_soporte.resized.connect(_ajustar)
	_crear_ficha()
	_crear_catalogo()
	_crear_texto_compra()
	_seleccionar("mitad")
	_ajustar.call_deferred()

func _ajustar() -> void:
	var factor:=minf(_soporte.size.x/MEDIDA.x,_soporte.size.y/MEDIDA.y)
	_lienzo.scale=Vector2.ONE*factor
	_lienzo.position=(_soporte.size-MEDIDA*factor)*0.5

func etiqueta(texto: String, tamano: int, color: Color=PAPEL) -> Label:
	var label:=Label.new()
	label.text=texto
	label.add_theme_font_size_override("font_size",tamano)
	label.add_theme_color_override("font_color",color)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return label

func _colocar(nodo: Control, parent: Node, rect: Rect2) -> void:
	nodo.position=rect.position
	nodo.size=rect.size
	parent.add_child(nodo)
	# Label invalida su mínimo al cambiar el ancho de envoltura.
	# Fijar el rectángulo después de esa notificación evita conservar una altura vieja.
	if nodo is Label:nodo.set_deferred("size",rect.size)

func _marco(parent: Node, rect: Rect2, variante: int=0) -> Control:
	var panel:=Control.new()
	_colocar(panel,parent,rect)
	var dibujo:=MarcoPanel.new()
	dibujo.variante=variante
	panel.add_child(dibujo)
	return panel

func _moneda(parent: Node, rect: Rect2) -> void:
	var icono:=MONEDA.new()
	_colocar(icono,parent,rect)

func _circulo_icono(parent: Node, rect: Rect2) -> TextureRect:
	var circulo:=Panel.new()
	circulo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var fondo:=StyleBoxFlat.new()
	fondo.bg_color=ESTILO.CIRCULO
	fondo.border_color=ESTILO.BORDE
	fondo.set_border_width_all(2)
	fondo.set_corner_radius_all(int(rect.size.x/2))
	circulo.add_theme_stylebox_override("panel",fondo)
	_colocar(circulo,parent,rect)
	var icono:=TextureRect.new()
	icono.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icono.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icono.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var material_icono:=ShaderMaterial.new()
	material_icono.shader=preload("res://assets/shaders/icono_tienda.gdshader")
	icono.material=material_icono
	_colocar(icono,circulo,Rect2(Vector2(6,6),rect.size-Vector2(12,12)))
	return icono

func _crear_ficha() -> void:
	_marco(_lienzo,Rect2(0,0,400,70),2)
	var detalle:=_marco(_lienzo,Rect2(0,72,400,400))
	# Centrar el conjunto real (icono, nombre, descripción y compra), no cada pieza por separado.
	_bloque_ficha=Control.new()
	_colocar(_bloque_ficha,detalle,Rect2(18,44.25,364,311.5))
	_icono=_circulo_icono(_bloque_ficha,Rect2(129.5,0,105,105))
	_nombre=etiqueta("",29,TINTA)
	_nombre.clip_text=true
	_nombre.add_theme_font_override("font",get_theme_font("font","Button"))
	_nombre.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_colocar(_nombre,_bloque_ficha,Rect2(0,132.5,364,40))
	_descripcion=RichTextLabel.new()
	_descripcion.add_theme_font_size_override("normal_font_size",21)
	_descripcion.add_theme_color_override("default_color",PAPEL)
	_descripcion.bbcode_enabled=true
	_descripcion.scroll_active=false
	_colocar(_descripcion,_bloque_ficha,Rect2(9,175.5,346,72))
	_cantidad=etiqueta("",16,TINTA)
	_cantidad.visible=false
	detalle.add_child(_cantidad)
	_compras=Control.new()
	_colocar(_compras,_bloque_ficha,Rect2(69.5,261.5,225,50))
	var muestra:=_marco(_lienzo,Rect2(0,483,400,400))
	previsualizacion=Previsualizacion.new()
	_colocar(previsualizacion,muestra,Rect2(23,25,354,350))

func _crear_catalogo() -> void:
	var catalogo:=_marco(_lienzo,Rect2(410,3,940,880))
	# El saldo sigue en la esquina inferior del juego: no se duplica en el catálogo.
	_saldo=etiqueta("0",20)
	_saldo.visible=false
	catalogo.add_child(_saldo)
	grilla=Control.new()
	_colocar(grilla,catalogo,Rect2(42,43,855,788))
	for indice in Tienda.CATALOGO.size():
		_crear_tarjeta(Tienda.CATALOGO[indice],indice)

func _crear_tarjeta(objeto: Dictionary, indice: int) -> void:
	var tarjeta:=Button.new()
	for estado in ["normal","hover","pressed","disabled","focus"]:
		tarjeta.add_theme_stylebox_override(estado,StyleBoxEmpty.new())
	tarjeta.tooltip_text="Ver %s y su efecto"%objeto.nombre
	tarjeta.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	tarjeta.pressed.connect(_seleccionar.bind(objeto.id))
	_colocar(tarjeta,grilla,Rect2((indice%2)*435,floori(indice/2.0)*162,420,140))
	var marco:=MarcoTarjeta.new()
	tarjeta.add_child(marco)
	var icono:=_circulo_icono(tarjeta,Rect2(28,28,84,84))
	icono.texture=load(objeto.icono)
	var nombre:=etiqueta(objeto.nombre,26,TINTA)
	nombre.clip_text=true
	nombre.add_theme_font_override("font",get_theme_font("font","Button"))
	_colocar(nombre,tarjeta,Rect2(123,24,270,35))
	var breves: Dictionary={"mitad":"Retira dos opciones.","congelar":"Pausa el reloj 30 s.","corazon":"Recupera un corazón.","escudo":"Absorbe un golpe.","doble":"Base del acierto ×2.","cambiar":"Otra pregunta, mismo tiempo.","tutor":"Una pista, sin resolver."}
	var descripcion:=etiqueta(breves[objeto.id],22)
	descripcion.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_colocar(descripcion,tarjeta,Rect2(123,61,270,29))
	_moneda(tarjeta,Rect2(123,96,22,22))
	var precio:=etiqueta(str(objeto.precio),21)
	_colocar(precio,tarjeta,Rect2(150,91,40,29))
	var estado:=etiqueta("",16,ESTILO.SECUNDARIO)
	estado.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_colocar(estado,tarjeta,Rect2(194,108,188,22))
	var stock:=etiqueta("0 / %d"%objeto.limite,17,ESTILO.SECUNDARIO)
	stock.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_colocar(stock,tarjeta,Rect2(334,10,60,27))
	var comprar:=Button.new()
	comprar.text="Comprar"
	comprar.add_theme_font_size_override("font_size",22)
	for e in ["normal","hover","pressed","disabled","focus"]:
		comprar.add_theme_stylebox_override(e,StyleBoxEmpty.new())
	comprar.add_theme_color_override("font_color",Color.TRANSPARENT)
	comprar.add_theme_color_override("font_hover_color",Color.TRANSPARENT)
	comprar.add_theme_color_override("font_focus_color",Color.TRANSPARENT)
	comprar.add_theme_color_override("font_disabled_color",Color.TRANSPARENT)
	comprar.add_theme_color_override("font_pressed_color",Color.TRANSPARENT)
	comprar.visible=false
	comprar.disabled=true
	comprar.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	comprar.pressed.connect(func():compra_solicitada.emit(objeto.id))
	_colocar(comprar,_compras,Rect2(0,0,225,50))
	var marco_compra:=MarcoPanel.new()
	marco_compra.variante=1
	marco_compra.show_behind_parent=true
	comprar.add_child(marco_compra)
	tarjetas[objeto.id]={"boton":comprar,"stock":stock,"tarjeta":tarjeta,"marco":marco,"estado":estado}

func _crear_texto_compra() -> void:
	var fila:=HBoxContainer.new()
	fila.alignment=BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation",8)
	fila.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_colocar(fila,_compras,Rect2(8,3,209,44))
	_texto_compra=etiqueta("Comprar",22,TINTA)
	_texto_compra.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_texto_compra.add_theme_font_override("font",get_theme_font("font","Button"))
	fila.add_child(_texto_compra)
	_moneda_compra=MONEDA.new()
	_moneda_compra.custom_minimum_size=Vector2(24,24)
	_moneda_compra.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_moneda_compra.mouse_filter=Control.MOUSE_FILTER_IGNORE
	fila.add_child(_moneda_compra)
	_precio=etiqueta("",22,TINTA)
	_precio.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	fila.add_child(_precio)

func _actualizar_texto_compra() -> void:
	var boton: Button=tarjetas[seleccionado].boton
	_texto_compra.text=boton.text
	_moneda_compra.visible=not boton.disabled
	_precio.visible=not boton.disabled
	_texto_compra.add_theme_color_override("font_color",TINTA if not boton.disabled else Color("394747"))

func _seleccionar(id: String) -> void:
	if not tarjetas.has(id):
		return
	seleccionado=id
	var objeto:=Tienda.articulo(id)
	_nombre.text=objeto.nombre
	_descripcion.text="[center]"+DETALLES[id]+"[/center]"
	_descripcion.scroll_to_line(0)
	_icono.texture=load(objeto.icono)
	_precio.text=str(objeto.precio)
	for clave in tarjetas:
		tarjetas[clave].marco.seleccionado=clave==id
		tarjetas[clave].boton.visible=clave==id
	_cantidad.text=tarjetas[id].stock.text+" compras por partida"
	_actualizar_texto_compra()
	previsualizacion.configurar(id,_checkpoint)

func actualizar(tienda: RefCounted, checkpoint: int, saldo: int, vida: int, bloqueada: bool, tutor_listo: bool=false) -> void:
	var cambio_checkpoint:=_checkpoint!=checkpoint
	_checkpoint=checkpoint
	_saldo.text=str(saldo)
	for objeto in Tienda.CATALOGO:
		if not tarjetas.has(objeto.id):
			continue
		var item: Dictionary=tarjetas[objeto.id]
		var motivo: String=tienda.impedimento(objeto.id,checkpoint,saldo,vida)
		if objeto.id=="tutor" and motivo.is_empty() and not tutor_listo:
			motivo="No disponible"
		item.boton.disabled=bloqueada or not motivo.is_empty()
		item.boton.text=motivo if not motivo.is_empty() else "Comprar"
		item.stock.text="%d / %d"%[tienda.inventario[objeto.id].comprados,objeto.limite]
		item.stock.tooltip_text="Comprados en esta partida / máximo por partida"
		item.estado.text=""
		item.tarjeta.tooltip_text=objeto.nombre+(" · "+motivo if not motivo.is_empty() else " · Ver efecto")
		item.tarjeta.visible=checkpoint>=objeto.checkpoint
		item.marco.bloqueado=checkpoint<objeto.checkpoint
	var visibles: Array=[]
	for objeto in Tienda.CATALOGO:
		if tarjetas[objeto.id].tarjeta.visible:visibles.append(objeto.id)
	for indice in visibles.size():
		tarjetas[visibles[indice]].tarjeta.position=Vector2((indice%2)*435,floori(indice/2.0)*162)
	if seleccionado not in visibles and not visibles.is_empty():
		_seleccionar(visibles[0])
	if tarjetas.has(seleccionado):
		_cantidad.text=tarjetas[seleccionado].stock.text+" compras por partida"
	_actualizar_texto_compra()
	if cambio_checkpoint:
		previsualizacion.configurar(seleccionado,checkpoint)

