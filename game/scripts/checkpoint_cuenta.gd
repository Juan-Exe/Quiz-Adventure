extends RefCounted
## Caché de la última revisión confirmada. La API determina la cuenta por sesión.
const Guardado := preload("res://scripts/guardado_checkpoint.gd")
static var datos := {}
static var revision := 0
static var disponible := false
static var error := ""
static var requiere_menu := false

static func limpiar() -> void:
	datos = {}
	revision = 0
	disponible = false
	requiere_menu = false
	error = ""

static func recibir(respuesta: Dictionary) -> void:
	limpiar()
	var estado = respuesta.get("datos")
	if not estado is Dictionary or not respuesta.has("revision"):
		error = "No se pudo leer el progreso de la cuenta."
		return
	if not estado.is_empty() and not Guardado.validar(estado):
		error = "Checkpoint inválido. Se conserva el guardado anterior."
		return
	datos = estado
	revision = int(respuesta.revision)
	disponible = true

static func enviar(padre: Node, url: String, token: String, partida: String, nuevo: Dictionary) -> bool:
	requiere_menu = false
	var http := HTTPRequest.new()
	padre.add_child(http)
	http.max_redirects = 0
	http.timeout = 10
	var destino := url + "/checkpoint/" + partida
	var metodo := HTTPClient.METHOD_PUT
	var cuerpo := ""
	if nuevo.is_empty():
		metodo = HTTPClient.METHOD_DELETE
		destino += "?revision=" + str(revision)
	else:
		cuerpo = JSON.stringify({"revision":revision, "datos":nuevo})
	var cabeceras := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + token])
	error = "Sin confirmación del servidor. Reintenta el guardado."
	if http.request(destino, cabeceras, metodo, cuerpo) != OK:
		http.queue_free()
		return false
	var r: Array = await http.request_completed
	http.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS:
		return false
	if r[1] != 200:
		requiere_menu = r[1] in [401, 404, 409, 422]
		match r[1]:
			401: error = "Sesión vencida. Vuelve a iniciar sesión."
			409, 404: error = "El progreso cambió. Vuelve al menú para actualizar."
			422: error = "Guardado rechazado. Se conserva el checkpoint anterior."
		return false
	var resultado = JSON.parse_string(r[3].get_string_from_utf8())
	if not resultado is Dictionary or not resultado.has("revision"):
		return false
	revision = int(resultado.revision)
	datos = nuevo.duplicate(true)
	error = ""
	disponible = true
	return true
