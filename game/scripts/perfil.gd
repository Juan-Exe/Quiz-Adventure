extends Control

const UI = preload("res://scripts/hud/ui_aventura.gd")
const Acceso = preload("res://scripts/acceso.gd")
const Resultados = preload("res://scripts/resultados_perfil.gd")
const Puntos = preload("res://scripts/puntuacion_partida.gd")
const NIVELES = {"facil":"Fácil", "intermedio":"Media", "dificil":"Difícil", "master":"Master"}
const FINAL = {"derrota":"Derrota", "finalizar":"Victoria sin Master", "victoria":"Victoria en Master"}
const POR_PAGINA := 5
const SUAVE := Color("c3dce0")
signal cerrar
var historial := []
var pagina := 0
var filas := []
var cargando := false
var mensaje: Label
var puntos: Label
var cantidad: Label
var anterior: Button
var siguiente: Button
var indicador: Label
var actualizar: Button
var desempeno: Control
var tabla: Control
var ver: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var lienzo := Control.new()
	add_child(lienzo)
	lienzo.set_anchors_preset(Control.PRESET_CENTER)
	lienzo.size = Vector2(1500, 920)
	lienzo.position = (size - lienzo.size) / 2
	var ui := UI.new(lienzo)
	var resumen := ui.panel(Rect2(0, 0, 410, 795))
	ui.texto("Mi perfil", Rect2(30, 45, 350, 80), 56, UI.PAPEL, true, 1, resumen)
	ui.imagen(preload("res://assets/sprites/heroe/heroe_idle.png"), Rect2(70, 133, 270, 235), resumen)
	var nombre := ui.texto(Acceso.estudiante.nombre, Rect2(28, 374, 354, 86), 32, UI.PAPEL, true, 1, resumen)
	nombre.max_lines_visible = 2
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ui.detalle(Rect2(52, 478, 306, 10), "linea", UI.TINTA, resumen)
	puntos = ui.texto("—", Rect2(20, 500, 370, 90), 68, UI.PAPEL, true, 1, resumen)
	ui.texto("Puntos acumulados", Rect2(20, 588, 370, 45), 30, SUAVE, false, 1, resumen)
	cantidad = ui.texto("", Rect2(20, 664, 370, 65), 28, UI.PAPEL, true, 1, resumen)
	tabla = ui.panel(Rect2(438, 0, 1062, 795))
	ui.texto("Historial de partidas", Rect2(50, 38, 625, 74), 48, UI.PAPEL, true, 0, tabla)
	ver = ui.boton("Ver desempeño", Rect2(721, 40, 290, 70), abrir_desempeno, tabla)
	ui.detalle(Rect2(50, 128, 962, 10), "linea", UI.TINTA, tabla)
	for i in POR_PAGINA:
		var y := 151 + 96 * i
		var fila := Control.new()
		ui.rect(fila, Rect2(54, y, 954, 95), tabla)
		var fecha := ui.texto("", Rect2(0, 0, 310, 46), 27, SUAVE, false, 0, fila)
		var final := ui.texto("", Rect2(315, 0, 385, 46), 30, UI.PAPEL, true, 0, fila)
		var valor := ui.texto("", Rect2(702, 0, 250, 46), 32, UI.PAPEL, true, 2, fila)
		var ruta := ui.texto("", Rect2(0, 42, 940, 40), 26, SUAVE, false, 0, fila)
		ui.detalle(Rect2(0, 90, 954, 1), "separador", UI.TINTA, fila)
		filas.append([fila, fecha, final, valor, ruta])
		fila.hide()
	anterior = ui.boton("Anterior", Rect2(52, 670, 250, 72), _mover.bind(-1), tabla)
	siguiente = ui.boton("Siguiente", Rect2(760, 670, 250, 72), _mover.bind(1), tabla)
	indicador = ui.texto("", Rect2(310, 665, 440, 80), 28, UI.PAPEL, false, 1, tabla)
	mensaje = ui.texto("", Rect2(346, 811, 808, 104), 27, UI.PAPEL, false, 1)
	actualizar = ui.boton("Actualizar", Rect2(1180, 827, 320, 76), cargar)
	var volver := ui.boton("Volver al menú", Rect2(0, 827, 320, 76), func(): cerrar.emit())
	for boton in [anterior, siguiente, actualizar, volver, ver]:
		for estado in ["font_color", "font_hover_color", "font_focus_color"]:
			boton.add_theme_color_override(estado, UI.PAPEL)
	_mover(0)
	cargar()

func _mover(delta: int) -> void:
	pagina += delta
	var inicio := pagina * POR_PAGINA
	anterior.visible = pagina > 0
	siguiente.visible = inicio + POR_PAGINA < historial.size()
	indicador.text = "Página %d de %d" % [pagina + 1, ceili(historial.size() / float(POR_PAGINA))] if historial.size() else ""
	for i in POR_PAGINA:
		var fila: Array = filas[i]
		fila[0].visible = inicio + i < historial.size()
		if not fila[0].visible:
			continue
		var dato: Dictionary = historial[inicio + i]
		var fecha := Time.get_datetime_dict_from_datetime_string(dato.fecha, false)
		fila[1].text = "%02d/%02d/%04d · %02d:%02d UTC" % [fecha.day, fecha.month, fecha.year, fecha.hour, fecha.minute]
		fila[2].text = FINAL[dato.desenlace]
		fila[3].text = Puntos.texto(dato.puntaje) + " pts"
		fila[4].text = "   ›   ".join(dato.dificultades.map(func(d): return NIVELES[d]))

func abrir_desempeno() -> void:
	if cargando or not tabla.visible:
		return
	tabla.hide()
	mensaje.hide()
	actualizar.hide()
	var vista := preload("res://scripts/desempeno.gd").new()
	desempeno = vista
	vista.cerrar.connect(func():
		vista.queue_free()
		tabla.show()
		mensaje.show()
		actualizar.show()
		ver.grab_focus()
	)
	tabla.get_parent().add_child(vista)

func cargar() -> void:
	if cargando:
		return
	cargando = true
	actualizar.disabled = true
	ver.disabled = true
	mensaje.text = "Consultando tu historial…"
	var aviso := await Resultados.sincronizar(self)
	var http := HTTPRequest.new()
	add_child(http)
	http.timeout = 8
	http.max_redirects = 0
	var error := http.request(Acceso.origen + "/perfil", ["Authorization: Bearer " + Acceso.token])
	mensaje.text = "No se pudo actualizar el perfil. Inténtalo de nuevo."
	if error == OK:
		var r: Array = await http.request_completed
		if r[1] == 401:
			mensaje.text = "Tu sesión venció. Vuelve al menú e inicia sesión."
		elif r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			var datos = JSON.parse_string(r[3].get_string_from_utf8())
			if datos is Dictionary and datos.get("historial") is Array:
				historial = datos.historial
				puntos.text = Puntos.texto(datos.puntos)
				cantidad.text = "1 partida finalizada" if datos.finalizadas == 1 else "%d partidas finalizadas" % datos.finalizadas
				pagina = 0
				_mover(0)
				mensaje.text = aviso
				if historial.is_empty() and aviso.is_empty():
					indicador.text = "Aún no has terminado partidas."
	http.queue_free()
	cargando = false
	actualizar.disabled = false
	ver.disabled = false
