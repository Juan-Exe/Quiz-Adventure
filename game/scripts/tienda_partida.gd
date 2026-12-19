extends RefCounted
## Prepara transacciones sin alterar el estado confirmado de la partida.
const Puntuacion := preload("res://scripts/puntuacion_partida.gd")
const CATALOGO := [
	{"id":"mitad", "nombre":"50/50", "precio":4, "checkpoint":1, "limite":2, "descripcion":"Elimina dos opciones incorrectas.", "icono":"res://assets/ui/comodines/mitad.svg"},
	{"id":"congelar", "nombre":"Congelar tiempo", "precio":5, "checkpoint":1, "limite":1, "descripcion":"Detiene el reloj durante 30 segundos.", "icono":"res://assets/ui/comodines/congelar.svg"},
	{"id":"corazon", "nombre":"Recuperar corazón", "precio":8, "checkpoint":2, "limite":1, "descripcion":"Recupera un corazón ahora, sin superar el máximo.", "icono":"res://assets/ui/comodines/corazon.svg"},
	{"id":"escudo", "nombre":"Escudo", "precio":6, "checkpoint":2, "limite":1, "descripcion":"Protege del daño del siguiente fallo.", "icono":"res://assets/ui/comodines/escudo.svg"},
	{"id":"doble", "nombre":"Doble puntos", "precio":5, "checkpoint":2, "limite":1, "descripcion":"Duplica los puntos base de tu siguiente acierto.", "icono":"res://assets/ui/comodines/doble.svg"},
	{"id":"cambiar", "nombre":"Cambiar pregunta", "precio":10, "checkpoint":3, "limite":1, "descripcion":"Cambia la pregunta conservando el tiempo restante.", "icono":"res://assets/ui/comodines/cambiar.svg"},
	{"id":"tutor", "nombre":"Pista del tutor", "precio":10, "checkpoint":2, "limite":1, "descripcion":"Una orientación de IA, sin resolver la pregunta.", "icono":"res://assets/ui/comodines/tutor.svg"},
]
var inventario: Dictionary = vacio()

static func vacio() -> Dictionary:
	var datos := {}
	for objeto in CATALOGO:
		datos[objeto.id] = {"comprados":0, "disponibles":0, "usados":0}
	return datos

static func articulo(id: String) -> Dictionary:
	for objeto in CATALOGO:
		if objeto.id == id:
			return objeto
	return {}

static func validar(datos: Variant) -> bool:
	datos = normalizar(datos)
	if not datos is Dictionary or datos.size() != CATALOGO.size():
		return false
	for objeto in CATALOGO:
		var estado: Variant = datos.get(objeto.id)
		if not estado is Dictionary or estado.size() != 3:
			return false
		for campo in ["comprados", "disponibles", "usados"]:
			var valor: Variant = estado.get(campo)
			if not (valor is int or valor is float) or not is_finite(float(valor)) or valor != floorf(float(valor)) or valor < 0 or valor > objeto.limite:
				return false
		if estado.comprados != estado.disponibles + estado.usados:
			return false
		if objeto.id == "corazon" and estado.disponibles != 0:
			return false
	return true

static func normalizar(datos: Variant) -> Variant:
	if datos is Dictionary and datos.size()==6 and not datos.has("tutor"):
		datos=datos.duplicate(true)
		datos.tutor={"comprados":0,"disponibles":0,"usados":0}
	return datos

func exportar() -> Dictionary:
	return inventario.duplicate(true)

func restaurar(datos: Dictionary) -> bool:
	if not validar(datos):
		return false
	inventario = normalizar(datos).duplicate(true)
	return true

func consumir(id: String) -> bool:
	if not inventario.has(id) or inventario[id].disponibles <= 0:
		return false
	inventario[id].disponibles -= 1
	inventario[id].usados += 1
	return true

func impedimento(id: String, checkpoint: int, saldo: int, vida: int) -> String:
	var objeto := articulo(id)
	if objeto.is_empty():
		return "Comodín desconocido"
	if checkpoint < objeto.checkpoint:
		return "Tras %s" % ("Media" if objeto.checkpoint == 2 else "Difícil")
	if inventario[id].comprados >= objeto.limite:
		return "Agotado"
	if id == "corazon" and vida >= 9:
		return "Vida completa"
	if saldo < objeto.precio:
		return "Sin monedas"
	return ""

func preparar_compra(id: String, checkpoint: int, economia: RefCounted, vida: int) -> Dictionary:
	var motivo := impedimento(id, checkpoint, economia.saldo_compra, vida)
	if not motivo.is_empty():
		return {"exito":false, "mensaje":motivo}
	var objeto := articulo(id)
	var copia := Puntuacion.new()
	if not copia.restaurar(economia.exportar()):
		return {"exito":false, "mensaje":"No se pudo preparar la compra."}
	var cantidad := int(inventario[id].comprados) + 1
	if not copia.gastar("compra:%s:%d" % [id,cantidad], objeto.precio, "compra_" + id):
		return {"exito":false, "mensaje":"La compra ya está registrada o no hay saldo suficiente."}
	var nuevos := exportar()
	nuevos[id].comprados = cantidad
	if id == "corazon":
		nuevos[id].usados += 1
		vida = mini(vida + 3, 9)
	else:
		nuevos[id].disponibles += 1
	return {"exito":true, "id":id, "inventario":nuevos, "economia":copia.exportar(), "vida":vida}
