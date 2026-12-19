extends RefCounted
## Resultado en medios puntos y saldo en monedas enteras, independientes.
## Este estado pertenece a una sola partida; no acredita puntos a un perfil.

signal cambiada
signal movimiento_aplicado(movimiento: Dictionary)

var _puntos: int = 0
var _saldo: int = 0
var _eventos: Dictionary = {}
var _movimientos: Array[Dictionary] = []

var puntaje: float:
	get:
		return _puntos / 2.0

var saldo_compra: int:
	get:
		return _saldo

var movimientos: Array[Dictionary]:
	get:
		return _movimientos.duplicate(true)


func acreditar(id: String, puntos: float, motivo: String) -> bool:
	var unidades := _unidades(puntos)
	if not _puede_aplicar(id, unidades):
		return false
	var monedas := roundi(puntos)
	_registrar(id, motivo, _puntos + unidades, _saldo + monedas, monedas)
	return true


func penalizar(id: String, puntos: float, motivo: String) -> bool:
	var unidades := _unidades(puntos)
	if not _puede_aplicar(id, unidades):
		return false
	var monedas := roundi(puntos)
	_registrar(id, motivo, maxi(_puntos - unidades, 0), maxi(_saldo - monedas, 0), -monedas)
	return true


func gastar(id: String, monedas: float, motivo: String) -> bool:
	var unidades := _unidades(monedas)
	if not _puede_aplicar(id, unidades) or unidades % 2 != 0:
		return false
	var costo := unidades / 2
	if costo > _saldo:
		return false
	_registrar(id, motivo, _puntos, _saldo - costo, -costo)
	return true


func _puede_aplicar(id: String, unidades: int) -> bool:
	return not id.strip_edges().is_empty() and unidades > 0 and not _eventos.has(id)


func _unidades(puntos: float) -> int:
	if not is_finite(puntos) or puntos <= 0.0:
		return -1
	var medios := puntos * 2.0
	if not is_equal_approx(medios, roundf(medios)):
		return -1
	return roundi(medios)


func _registrar(id: String, motivo: String, puntos_nuevos: int, saldo_nuevo: int, cambio_monedas: int) -> void:
	_movimientos.append({
		"id": id, "motivo": motivo,
		"delta_puntos_medios": puntos_nuevos - _puntos,
		"delta_saldo_monedas": saldo_nuevo - _saldo,
		"cambio_monedas": cambio_monedas,
		"puntos_medios": puntos_nuevos, "saldo_monedas": saldo_nuevo,
	})
	_eventos[id] = true
	_puntos = puntos_nuevos
	_saldo = saldo_nuevo
	cambiada.emit()
	movimiento_aplicado.emit(_movimientos.back().duplicate(true))


static func texto(puntos: float) -> String:
	var medios := roundi(puntos * 2.0)
	var entero := medios / 2
	return str(entero) if medios % 2 == 0 else "%d,5" % entero


func exportar() -> Array[Dictionary]:
	return movimientos


func restaurar(datos: Variant) -> bool:
	# Se valida todo en un modelo temporal antes de reemplazar el actual.
	if not datos is Array or datos.size() > 1000:
		return false
	var copia: Variant = get_script().new()
	for m in datos:
		if not m is Dictionary or not m.get("id") is String or not m.get("motivo") is String:
			return false
		for campo in ["delta_puntos_medios", "delta_saldo_monedas", "cambio_monedas", "puntos_medios", "saldo_monedas"]:
			var valor: Variant = m.get(campo)
			if not (valor is int or valor is float) or not is_finite(float(valor)) or float(valor) != floorf(float(valor)) or absf(float(valor)) > 1000000:
				return false
		var dp := int(m.delta_puntos_medios)
		var ds := int(m.delta_saldo_monedas)
		var cambio := int(m.cambio_monedas)
		if m.id.is_empty() or copia._eventos.has(m.id) or cambio == 0:
			return false
		if int(m.puntos_medios) != copia._puntos + dp or int(m.saldo_monedas) != copia._saldo + ds:
			return false
		if int(m.puntos_medios) < 0 or int(m.saldo_monedas) < 0:
			return false
		if cambio > 0:
			if dp <= 0 or ds != cambio or roundi(dp / 2.0) != cambio:
				return false
		elif dp > 0 or ds != maxi(copia._saldo + cambio, 0) - copia._saldo:
			return false
		copia._registrar(m.id, m.motivo, int(m.puntos_medios), int(m.saldo_monedas), cambio)
	_puntos = copia._puntos
	_saldo = copia._saldo
	_eventos = copia._eventos.duplicate()
	_movimientos.assign(copia._movimientos)
	cambiada.emit()
	return true
