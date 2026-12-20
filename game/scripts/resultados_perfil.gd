extends RefCounted
## Cola por servidor y cuenta. No guarda el token ni las claves.
const Acceso = preload("res://scripts/acceso.gd")

static func carpeta() -> String:
	return "user://resultados_%s_%d/" % [Acceso.origen.sha256_text(), int(Acceso.estudiante.id)]

static func preparar(g: Node) -> Dictionary:
	var parcial: bool = g._historial.size() != g.respondidas_totales
	var turnos := []
	var compras := []
	var numero := 0
	for m in g.economia.movimientos:
		if m.id.begins_with("respuesta:"):
			numero += 1
		elif m.id.begins_with("compra:"):
			compras.append({"bloque": int(numero / 5.0), "articulo": m.motivo.trim_prefix("compra_")})
	for t in g._historial:
		var tiempo := float(t.tiempo)
		# El tutor redondea a milisegundos. Conservar el lado exacto del umbral.
		if tiempo == 75.0 and not t.get("rapida", true):
			tiempo = 75.001
		var turno := {"version": t.pregunta.version, "seleccion": t.seleccion,
			"comodines": t.comodines.duplicate(),
			"tiempo": tiempo, "doble": t.motivo == "acierto" and "doble" in t.comodines,
			"escudo": t.motivo != "acierto" and "escudo" in t.comodines}
		if not t.descartadas.is_empty():
			turno.descartada = t.descartadas[0].version
		if parcial:
			turno.orden = int(t.orden)
		turnos.append(turno)
	if parcial:
		return {"partida": g._sesion, "total_turnos": g.respondidas_totales, "turnos": turnos}
	return {"partida": g._sesion, "desenlace": g._desenlace, "turnos": turnos,
		"compras": compras, "puntos_medios": roundi(g.puntaje * 2.0)}

static func registrar(g: Node) -> void:
	if Acceso.token.is_empty() or g.base_url != Acceso.origen:
		return
	var aviso := Label.new()
	aviso.name = "EstadoPerfil"
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.add_theme_font_size_override("font_size", 25)
	g.vista_resultados.add_child(aviso)
	aviso.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	aviso.position -= Vector2(600, 58)
	aviso.size = Vector2(1200, 46)
	if g._sesion.length() != 32 or not g._sesion.is_valid_hex_number(false):
		aviso.text = "Historial incompleto. No se pudo acreditar la partida."
		return
	var dir := carpeta()
	var ruta: String = dir + g._sesion + ".json"
	DirAccess.make_dir_recursive_absolute(dir)
	var archivo := FileAccess.open(ruta + ".tmp", FileAccess.WRITE)
	if archivo == null:
		aviso.text = "No se pudo guardar el resultado en el equipo."
		return
	archivo.store_string(JSON.stringify(preparar(g)))
	archivo.close()
	if DirAccess.rename_absolute(ruta + ".tmp", ruta) != OK:
		aviso.text = "No se pudo guardar el resultado en el equipo."
		return
	aviso.text = "Guardando en tu perfil…"
	var mensaje := await sincronizar(g)
	if is_instance_valid(aviso):
		aviso.text = "Resultado guardado en tu perfil." if mensaje.is_empty() else mensaje
		if mensaje.is_empty() and g._historial.size() != g.respondidas_totales:
			aviso.text = "Historial parcial guardado. Sin acreditación de puntos."

static func sincronizar(padre: Node) -> String:
	var dir := carpeta()
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var aviso := ""
	for nombre in DirAccess.get_files_at(dir):
		if not nombre.ends_with(".json"):
			continue
		var ruta := dir + nombre
		var http := HTTPRequest.new()
		padre.add_child(http)
		http.timeout = 8
		http.max_redirects = 0
		var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + Acceso.token])
		var cuerpo := FileAccess.get_file_as_string(ruta)
		var envio = JSON.parse_string(cuerpo)
		var destino := "/perfil/parciales" if envio is Dictionary and envio.has("total_turnos") else "/perfil/resultados"
		var error := http.request(Acceso.origen + destino, headers, HTTPClient.METHOD_POST, cuerpo)
		if error != OK:
			http.queue_free()
			return "Resultado pendiente. Abre Mi perfil para reintentar."
		var r: Array = await http.request_completed
		http.queue_free()
		if r[0] == HTTPRequest.RESULT_SUCCESS and r[1] == 200:
			var datos = JSON.parse_string(r[3].get_string_from_utf8())
			if datos is Dictionary and datos.get("partida") == nombre.get_basename():
				DirAccess.remove_absolute(ruta)
				continue
		if r[1] == 401:
			return "Resultado pendiente. Vuelve a iniciar sesión."
		if r[1] in [409, 422]:
			aviso = "Un resultado no pasó la validación del servidor."
		else:
			return "Resultado pendiente. Abre Mi perfil para reintentar."
	return aviso
