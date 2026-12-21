extends Control

signal cerrar
signal cargado

const UI = preload("res://scripts/hud/ui_aventura.gd")
const Acceso = preload("res://scripts/acceso.gd")
const Puntos = preload("res://scripts/puntuacion_partida.gd")
const SUAVE := Color("bde9dd")
const DORADO := Color("edcf94")

var filas: VBoxContainer
var posicion: Label
var estado: Label
var anterior: Button
var siguiente: Button
var actualizar: Button
var scroll: ScrollContainer
var pagina := 1
var cargando := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lienzo := Control.new()
	add_child(lienzo)
	lienzo.size = Vector2(1500, 900)
	var ajustar := func():
		var factor := minf(1.0, minf(size.x / 1540, size.y / 940))
		lienzo.scale = Vector2.ONE * factor
		lienzo.position = (size - lienzo.size * factor) / 2
	resized.connect(ajustar)
	ajustar.call()
	var ui := UI.new(lienzo)
	var resumen := ui.panel(Rect2(0, 0, 410, 900))
	ui.texto("Tu posición", Rect2(20, 80, 370, 80), 52, UI.PAPEL, true, 1, resumen)
	posicion = ui.texto("", Rect2(20, 230, 370, 230), 44, DORADO, true, 1, resumen)
	actualizar = _boton(resumen, "Actualizar", 70, 620, func(): cargar(pagina))
	var volver := _boton(resumen, "Volver al menú", 70, 725, func(): cerrar.emit())
	volver.grab_focus()
	var tabla := ui.panel(Rect2(438, 0, 1062, 900))
	ui.texto("Ranking global", Rect2(36, 32, 990, 76), 52, UI.PAPEL, true, 1, tabla)
	var cabecera := _fila(["Puesto", "Nombre", "Puntos"], SUAVE)
	tabla.add_child(cabecera)
	cabecera.position = Vector2(50, 120)
	cabecera.size = Vector2(920, 50)
	scroll = ScrollContainer.new()
	tabla.add_child(scroll)
	scroll.position = Vector2(50, 183)
	scroll.size = Vector2(962, 545)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	filas = VBoxContainer.new()
	filas.custom_minimum_size.x = 920
	scroll.add_child(filas)
	estado = ui.texto("", Rect2(36, 730, 990, 55), 30, SUAVE, false, 1, tabla)
	anterior = _boton(tabla, "Anterior", 200, 790, func(): cargar(pagina - 1))
	siguiente = _boton(tabla, "Siguiente", 590, 790, func(): cargar(pagina + 1))
	cargar(1)

func _boton(panel: Control, titulo: String, x: int, y: int, accion: Callable) -> Button:
	var b := Button.new()
	panel.add_child(b)
	b.text = titulo
	b.position = Vector2(x, y)
	b.size = Vector2(270, 68)
	b.add_theme_font_override("font", posicion.get_theme_font("font"))
	b.add_theme_font_size_override("font_size", 32)
	for tipo in ["normal", "hover", "focus", "pressed", "disabled"]:
		var fondo := StyleBoxFlat.new()
		fondo.bg_color = Color("247479") if tipo in ["hover", "focus"] else Color("103c45")
		fondo.border_color = DORADO if tipo == "focus" else Color("60948e")
		fondo.set_border_width_all(3)
		fondo.set_corner_radius_all(18)
		b.add_theme_stylebox_override(tipo, fondo)
	b.pressed.connect(accion)
	return b

func _fila(valores: Array, color: Color) -> HBoxContainer:
	var linea := HBoxContainer.new()
	for i in 3:
		var etiqueta := Label.new()
		etiqueta.text = str(valores[i])
		etiqueta.custom_minimum_size = Vector2(160, 54)
		etiqueta.add_theme_font_override("font", posicion.get_theme_font("font"))
		etiqueta.add_theme_font_size_override("font_size", 32)
		etiqueta.add_theme_color_override("font_color", color)
		etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if i == 1:
			etiqueta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			etiqueta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			etiqueta.tooltip_text = etiqueta.text
			etiqueta.mouse_filter = Control.MOUSE_FILTER_PASS
		linea.add_child(etiqueta)
	return linea

func cargar(numero: int) -> void:
	if cargando or numero < 1:
		return
	cargando = true
	actualizar.disabled = true
	anterior.disabled = true
	siguiente.disabled = true
	estado.text = "Consultando ranking…"
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 8
	http.max_redirects = 0
	var token: String = Acceso.token
	var codigo := 0
	var datos = null
	if http.request(Acceso.origen + "/ranking?pagina=%d" % numero, ["Authorization: Bearer " + token]) == OK:
		var r: Array = await http.request_completed
		if r[0] == HTTPRequest.RESULT_SUCCESS and token == Acceso.token:
			codigo = r[1]
			datos = decodificar(r[3].get_string_from_utf8())
	http.queue_free()
	mostrar(codigo, datos)
	actualizar.disabled = false
	cargando = false
	cargado.emit()

func decodificar(texto: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(texto) == OK else null

func _numero(valor: Variant) -> bool:
	return valor is int or valor is float

func _posicion(valores: Variant) -> bool:
	return valores is Dictionary and _numero(valores.get("puesto")) and _numero(valores.get("puntos"))

func mostrar(codigo: int, datos: Variant) -> void:
	for fila in filas.get_children():
		filas.remove_child(fila)
		fila.queue_free()
	posicion.text = "—"
	anterior.disabled = true
	siguiente.disabled = true
	estado.text = "No se pudo consultar el ranking. Pulsa Actualizar."
	if codigo == 401:
		estado.text = "Sesión vencida. Vuelve al menú e inicia sesión."
		return
	if codigo != 200 or not datos is Dictionary or not datos.get("items") is Array:
		return
	for campo in ["pagina", "total", "tamano"]:
		if not _numero(datos.get(campo)):
			return
	if datos.tamano <= 0 or datos.pagina < 1 or datos.total < 0:
		return
	for f in datos.items:
		if not _posicion(f) or not f.get("nombre") is String or not f.get("yo") is bool:
			return
	pagina = int(datos.pagina)
	var propia = datos.get("mi_posicion")
	if _posicion(propia):
		posicion.text = "Puesto %d\n%s puntos" % [int(propia.puesto), Puntos.texto(propia.puntos)]
	for f in datos.items:
		var nombre: String = ("Tú · " if f.yo else "") + f.nombre
		filas.add_child(_fila([int(f.puesto), nombre, Puntos.texto(f.puntos)], DORADO if f.yo else UI.PAPEL))
	scroll.scroll_vertical = 0
	anterior.disabled = pagina <= 1
	siguiente.disabled = pagina * datos.tamano >= datos.total
	estado.text = "Página %d de %d" % [pagina, ceili(float(datos.total) / datos.tamano)] if datos.total else "Todavía no hay estudiantes."
