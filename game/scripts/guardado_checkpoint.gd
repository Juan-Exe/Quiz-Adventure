extends RefCounted
## Solo checkpoints completos. No guarda el turno en curso ni datos de perfil.
const RUTA := "user://checkpoint_v1.json"
const VERSION := 1
const Puntuacion := preload("res://scripts/puntuacion_partida.gd")
const Tienda := preload("res://scripts/tienda_partida.gd")
const BLOQUES := ["facil", "intermedio", "dificil"]
var ruta: String
var error := ""

func _init(destino: String = RUTA) -> void:
	ruta = destino

func cargar() -> Dictionary:
	error = ""
	# El marcador impide recuperar una copia antigua tras derrota o nueva partida.
	if FileAccess.file_exists(ruta + ".cerrada"):
		return {}
	for archivo in [ruta, ruta + ".bak"]:
		var datos := _leer(archivo)
		if validar(datos):
			return datos
	if FileAccess.file_exists(ruta) or FileAccess.file_exists(ruta + ".bak"):
		error = "El checkpoint está dañado o pertenece a una versión incompatible."
	return {}

func guardar(datos: Dictionary) -> bool:
	error = ""
	if not validar(datos):
		error = "El estado de la partida no es un checkpoint válido."
		return false
	var contenido := JSON.stringify(datos)
	var sobre := JSON.stringify({"version": VERSION, "contenido": contenido, "sha256": contenido.sha256_text()})
	if not _escribir(ruta + ".tmp", sobre):
		return false
	if not validar(_leer(ruta + ".tmp")):
		error = "No se pudo verificar el checkpoint escrito."
		return false
	if FileAccess.file_exists(ruta + ".cerrada"):
		# No habilitar una aventura nueva mientras sobreviva un backup cerrado.
		for antiguo in [ruta + ".bak", ruta + ".bak.tmp"]:
			if FileAccess.file_exists(antiguo) and DirAccess.remove_absolute(antiguo) != OK:
				error = "No se pudo retirar la copia de la aventura anterior."
				return false
	# Copia previa válida, sin mover ni borrar el archivo principal.
	if not FileAccess.file_exists(ruta + ".cerrada") and validar(_leer(ruta)):
		var copia := DirAccess.copy_absolute(ruta, ruta + ".bak.tmp")
		if copia != OK or DirAccess.rename_absolute(ruta + ".bak.tmp", ruta + ".bak") != OK:
			error = "No se pudo conservar la copia anterior del checkpoint."
			return false
	if DirAccess.rename_absolute(ruta + ".tmp", ruta) != OK:
		error = "No se pudo confirmar el guardado del checkpoint."
		return false
	if FileAccess.file_exists(ruta + ".cerrada") and DirAccess.remove_absolute(ruta + ".cerrada") != OK:
		error = "No se pudo habilitar la recuperación del checkpoint."
		return false
	return true

func descartar() -> bool:
	error = ""
	if not _escribir(ruta + ".cerrada.tmp", "cerrada"):
		return false
	if DirAccess.rename_absolute(ruta + ".cerrada.tmp", ruta + ".cerrada") != OK:
		error = "No se pudo cerrar el guardado de la partida."
		return false
	# Primero se confirma el marcador; una interrupción no resucita el backup.
	for sufijo in ["", ".bak", ".tmp", ".bak.tmp"]:
		if FileAccess.file_exists(ruta + sufijo):
			DirAccess.remove_absolute(ruta + sufijo)
	return true

func _escribir(archivo: String, contenido: String) -> bool:
	var f := FileAccess.open(archivo, FileAccess.WRITE)
	if f == null:
		error = "No se pudo escribir el checkpoint. Revisa el espacio y los permisos de la carpeta del juego."
		return false
	f.store_string(contenido)
	f.flush()
	var resultado := f.get_error()
	f.close()
	if resultado != OK:
		error = "La escritura del checkpoint no pudo completarse."
	return resultado == OK

func _leer(archivo: String) -> Dictionary:
	var f := FileAccess.open(archivo, FileAccess.READ)
	if f == null or f.get_length() > 1048576:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK:
		return {}
	var sobre: Variant = json.data
	if not sobre is Dictionary or sobre.get("version") != VERSION or not sobre.get("contenido") is String:
		return {}
	if sobre.get("sha256") != sobre.contenido.sha256_text():
		return {}
	if json.parse(sobre.contenido) != OK:
		return {}
	var datos: Variant = json.data
	return datos if datos is Dictionary else {}

static func entero(valor: Variant, minimo: int, maximo: int) -> bool:
	return (valor is int or valor is float) and is_finite(float(valor)) and float(valor) == floorf(float(valor)) and valor >= minimo and valor <= maximo

static func validar(d: Dictionary) -> bool:
	if not d.get("sesion") is String or d.sesion.length() != 32:
		return false
	if not d.get("bloques") is Array or d.bloques.size() < 1 or d.bloques.size() > 3:
		return false
	if d.bloques != BLOQUES.slice(0, d.bloques.size()) or d.get("dificultad") != d.bloques.back():
		return false
	var n: int = d.bloques.size() * 5
	if not entero(d.get("vida"), 1, 9) or not entero(d.get("respondidas"), n, n):
		return false
	if not d.get("resultados") is Array or d.resultados.size() != n:
		return false
	var fallos := 0
	var fallos_bloque := 0
	for i in n:
		if not d.resultados[i] is bool:
			return false
		if not d.resultados[i]:
			fallos += 1
			if i >= n - 5:
				fallos_bloque += 1
	if not entero(d.get("fallos"), fallos, fallos) or not entero(d.get("lentas"), 0, n - fallos):
		return false
	if not entero(d.get("fallos_bloque"), fallos_bloque, fallos_bloque) or not entero(d.get("aciertos_bloque"), 5 - fallos_bloque, 5 - fallos_bloque):
		return false
	if not d.get("usadas") is Dictionary or d.usadas.size() > 1000:
		return false
	for clave in d.usadas:
		if not clave is String or clave.length() > 120 or not d.usadas[clave] is Array or d.usadas[clave].size() > 10000:
			return false
		for id in d.usadas[clave]:
			if not entero(id, 1, 2147483647):
				return false
	var economia := Puntuacion.new()
	if not economia.restaurar(d.get("economia")):
		return false
	# Campo opcional para recuperar los checkpoints anteriores a la tienda.
	var inventario: Variant = Tienda.normalizar(d.get("inventario", Tienda.vacio()))
	if not Tienda.validar(inventario):
		return false
	var historial: Variant = d.get("historial",[])
	if not historial is Array or historial.size()>n:
		return false
	var orden_previo:=0
	for turno in historial:
		if not turno is Dictionary or not entero(turno.get("orden"),orden_previo+1,n):
			return false
		orden_previo=int(turno.orden)
		if not turno.get("pregunta") is Dictionary or not turno.pregunta.get("version","") is String:
			return false
		if not turno.get("seleccion") in ["","a","b","c","d"] or not turno.get("motivo") in ["acierto","error","tiempo"]:
			return false
		var tiempo: Variant=turno.get("tiempo")
		if not (tiempo is int or tiempo is float) or not is_finite(float(tiempo)) or tiempo<0 or tiempo>150:
			return false
		if not turno.get("comodines") is Array or not turno.get("descartadas") is Array:
			return false
	var efectos: Variant = d.get("efectos_pendientes",{"escudo":false,"doble":false})
	if not efectos is Dictionary or efectos.size()!=2:
		return false
	for id in ["escudo","doble"]:
		if not efectos.get(id) is bool:
			return false
		if efectos[id] and inventario[id].usados!=1:
			return false
	var compras_validas := {}
	for objeto in Tienda.CATALOGO:
		if inventario[objeto.id].comprados > 0 and d.bloques.size() < objeto.checkpoint:
			return false
		for i in int(inventario[objeto.id].comprados):
			compras_validas["compra:%s:%d" % [objeto.id,i+1]] = objeto.precio
	for id in compras_validas:
		if not economia._eventos.has(id):
			return false
	for movimiento in economia.movimientos:
		var id: String = movimiento.id
		if id.begins_with("compra:"):
			if not compras_validas.has(id) or movimiento.delta_puntos_medios != 0 or movimiento.delta_saldo_monedas != -compras_validas[id] or movimiento.cambio_monedas != -compras_validas[id]:
				return false
		if id.begins_with("respuesta:"):
			var indice := id.trim_prefix("respuesta:").to_int()
			if indice < 1 or indice > n or id != "respuesta:%d" % indice:
				return false
		if id.begins_with("bono_bloque:") and not id.trim_prefix("bono_bloque:") in d.bloques:
			return false
		if id == "bono_partida_perfecta":
			return false
	for i in n:
		if not economia._eventos.has("respuesta:%d" % (i + 1)):
			return false
	for i in d.bloques.size():
		if not false in d.resultados.slice(i * 5, (i + 1) * 5) and not economia._eventos.has("bono_bloque:%s" % BLOQUES[i]):
			return false
	return true
