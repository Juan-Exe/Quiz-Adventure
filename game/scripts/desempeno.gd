extends Control
## Solo muestra los turnos observados. El orden puede tener huecos.
const UI = preload("res://scripts/hud/ui_aventura.gd")
const Acceso = preload("res://scripts/acceso.gd")
const Tienda = preload("res://scripts/tienda_partida.gd")
const NIVEL = {"facil":"Fácil", "intermedio":"Media", "dificil":"Difícil", "master":"Master"}
const RESULTADO = {"acierto":"Acierto", "error":"Incorrecta", "tiempo":"Tiempo agotado"}
const SUAVE := Color("c3dce0")
const POR_PAGINA := 4
signal cerrar
var partidas := []
var indice := 0
var pagina := 0
var cargando := false
var filas := []
var fecha: Label
var resumen: Label
var estado: Label
var previo: Button
var proximo: Button
var anterior: Button
var siguiente: Button
var indicador: Label

func _ready() -> void:
	position = Vector2(438, 0)
	size = Vector2(1062, 795)
	var ui := UI.new(self)
	var fondo := ui.panel(Rect2(Vector2.ZERO, size))
	ui.texto("Mi desempeño", Rect2(50, 32, 620, 72), 48, UI.PAPEL, true, 0, fondo)
	var volver := ui.boton("Ver historial", Rect2(721, 36, 290, 68), func(): cerrar.emit(), fondo)
	previo = ui.boton("Más reciente", Rect2(49, 125, 226, 62), _partida.bind(-1), fondo)
	proximo = ui.boton("Más antigua", Rect2(787, 125, 226, 62), _partida.bind(1), fondo)
	fecha = ui.texto("", Rect2(280, 123, 502, 66), 28, UI.PAPEL, true, 1, fondo)
	resumen = ui.texto("", Rect2(44, 196, 974, 46), 27, UI.PAPEL, true, 1, fondo)
	estado = ui.texto("", Rect2(40, 241, 982, 48), 25, SUAVE, false, 1, fondo)
	ui.detalle(Rect2(48, 292, 966, 10), "linea", UI.TINTA, fondo)
	for i in POR_PAGINA:
		var fila := Control.new()
		ui.rect(fila, Rect2(54, 314 + 86*i, 954, 86), fondo)
		var numero := ui.texto("", Rect2(0, 0, 364, 42), 28, UI.PAPEL, true, 0, fila)
		var motivo := ui.texto("", Rect2(368, 0, 350, 42), 28, UI.PAPEL, true, 1, fila)
		var tiempo := ui.texto("", Rect2(721, 0, 230, 42), 26, SUAVE, false, 2, fila)
		var detalle := ui.texto("", Rect2(0, 40, 953, 38), 24, SUAVE, false, 0, fila)
		detalle.autowrap_mode = TextServer.AUTOWRAP_OFF
		detalle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ui.detalle(Rect2(0, 82, 954, 1), "separador", UI.TINTA, fila)
		filas.append([fila, numero, motivo, tiempo, detalle])
	anterior = ui.boton("Anterior", Rect2(52, 677, 250, 70), _pagina.bind(-1), fondo)
	siguiente = ui.boton("Siguiente", Rect2(760, 677, 250, 70), _pagina.bind(1), fondo)
	indicador = ui.texto("", Rect2(310, 670, 440, 84), 27, UI.PAPEL, false, 1, fondo)
	for boton in [anterior, siguiente, previo, proximo, volver]:
		for estilo in ["font_color", "font_hover_color", "font_focus_color"]:
			boton.add_theme_color_override(estilo, UI.PAPEL)
		boton.visible = boton == volver
	volver.grab_focus()
	for fila in filas:
		fila[0].hide()
	_consultar()

func _consultar() -> void:
	cargando = true
	resumen.text = "Consultando tus respuestas…"
	var http := HTTPRequest.new()
	add_child(http)
	http.max_redirects = 0
	http.timeout = 8
	var error := http.request(Acceso.origen + "/perfil/desempeno", ["Authorization: Bearer " + Acceso.token])
	var aviso := "No se pudo consultar el desempeño. Vuelve a intentarlo."
	if error == OK:
		var r: Array = await http.request_completed
		if r[1] == 401:
			aviso = "Tu sesión venció. Vuelve al menú e inicia sesión."
		elif r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			var datos = JSON.parse_string(r[3].get_string_from_utf8())
			if datos is Dictionary and datos.get("partidas") is Array:
				partidas = datos.partidas
				aviso = "Aún no hay respuestas guardadas."
	http.queue_free()
	cargando = false
	if partidas.is_empty():
		resumen.text = aviso
	else:
		_partida(0)

func _partida(delta: int) -> void:
	indice = clampi(indice + delta, 0, partidas.size() - 1)
	pagina = 0
	previo.visible = indice > 0
	proximo.visible = indice + 1 < partidas.size()
	var d: Dictionary = partidas[indice]
	var f := Time.get_datetime_dict_from_datetime_string(d.fecha, false)
	fecha.text = "Partida %d de %d  ·  %02d/%02d/%04d  %02d:%02d UTC" % [indice+1, partidas.size(), f.day, f.month, f.year, f.hour, f.minute]
	var cuenta := {"acierto":0, "error":0, "tiempo":0}
	for t in d.turnos:
		cuenta[t.resultado] += 1
	resumen.text = "%d aciertos     ·     %d incorrectas     ·     %d sin tiempo" % [cuenta.acierto, cuenta.error, cuenta.tiempo]
	estado.text = "Competencia pendiente de clasificación" if d.turnos.any(func(t): return t.pendiente) else "Competencias de las versiones jugadas"
	if d.parcial:
		estado.text = "Historial parcial  ·  " + estado.text
	if d.turnos.is_empty():
		resumen.text = "Esta partida no conserva respuestas individuales."
		estado.text = "Historial parcial"
	_pagina(0)

func _pagina(delta: int) -> void:
	var turnos: Array = partidas[indice].turnos
	var paginas := ceili(turnos.size() / float(POR_PAGINA))
	pagina = clampi(pagina + delta, 0, maxi(0, paginas - 1))
	anterior.visible = pagina > 0
	siguiente.visible = pagina + 1 < paginas
	indicador.text = "Página %d de %d" % [pagina+1, paginas] if paginas else ""
	for i in POR_PAGINA:
		var fila: Array = filas[i]
		var pos := pagina * POR_PAGINA + i
		fila[0].visible = pos < turnos.size()
		if pos >= turnos.size():
			continue
		var t: Dictionary = turnos[pos]
		fila[1].text = "Turno %d   ·   %s" % [t.orden, NIVEL[t.dificultad]]
		fila[2].text = RESULTADO[t.resultado]
		fila[3].text = ("%.3f s" % t.tiempo).replace(".", ",")
		var usos: Array = t.comodines.map(func(id): return Tienda.articulo(id).nombre)
		var detalle := "Pregunta %d" % t.pregunta_id
		if not t.pendiente:
			detalle += "   ·   " + str(t.get("competencia_nombre") if t.get("competencia_nombre") else "Competencia pendiente de clasificación")
		if not usos.is_empty():
			detalle += "   ·   " + ", ".join(usos)
		if t.descartada != null:
			detalle += "   ·   Descarte sin penalización"
		fila[4].text = detalle
		fila[0].tooltip_text = detalle + "\nVersión " + t.version
