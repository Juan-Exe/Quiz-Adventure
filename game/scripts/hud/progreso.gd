@tool
extends Control
## Fila de puntos que representa el avance de la partida.
##
## Un punto por pregunta, agrupados por bloque de dificultad. El punto
## nace gris y solo toma color cuando la pregunta se responde: el color
## del bloque si se acerto, rojo si se fallo. El punto de la pregunta
## en curso se marca con un anillo para que siempre se sepa donde esta
## el jugador.

## Colores por bloque, tomados del archivo de diseno. Master no figura
## aqui a proposito: es un bloque oculto y no se anuncia en la fila.
const COLORES := {
	"facil": Color("#25353B"),
	"intermedio": Color("#D7C482"),
	"dificil": Color("#AC4161"),
}

## Bloques que la fila representa. Master queda fuera, de modo que al
## entrar en el la fila se muestra ya completa.
const BLOQUES_VISIBLES := ["facil", "intermedio", "dificil"]

## Pregunta sin responder todavia.
const COLOR_PENDIENTE := Color("#FFFFFF", 0.30)
## Pregunta fallada.
const COLOR_FALLADA := Color("#C5313A")
## Anillo que senala la pregunta en curso.
const COLOR_ACTUAL := Color("#FFFFFF")

const RADIO := 7.5
const SEPARACION := 35.0
const GROSOR_ANILLO := 2.5
## Radio extra del anillo respecto al punto.
const HOLGURA_ANILLO := 5.0

## Resultado de cada pregunta ya respondida: true si se acerto.
var _resultados: Array[bool] = []

## Exportados para que la fila se vea y se pueda ajustar desde el
## editor; en ejecucion los sobrescribe configurar() con las reglas.
@export var orden_bloques: Array = BLOQUES_VISIBLES:
	set(valor):
		orden_bloques = valor
		_actualizar_tamano()
@export var preguntas_por_bloque: int = 5:
	set(valor):
		preguntas_por_bloque = valor
		_actualizar_tamano()
## Indice de la pregunta en curso; -1 cuando no hay ninguna activa.
@export var actual: int = 0:
	set(valor):
		actual = valor
		queue_redraw()


func _ready() -> void:
	_actualizar_tamano()


func _actualizar_tamano() -> void:
	# El ancho cubre justo del borde del primer punto al del ultimo. El
	# anillo de la pregunta en curso sobresale, asi que se reserva su
	# holgura a ambos lados para que no se recorte.
	var total: int = orden_bloques.size() * preguntas_por_bloque
	var ancho := 0.0
	if total > 0:
		ancho = (total - 1) * SEPARACION + (RADIO + HOLGURA_ANILLO) * 2.0
	custom_minimum_size = Vector2(ancho, (RADIO + HOLGURA_ANILLO) * 2.0)
	queue_redraw()


func configurar(orden: Array, por_bloque: int) -> void:
	# Solo se representan los bloques visibles: Master permanece oculto
	# aunque las reglas lo incluyan en la progresion.
	orden_bloques = orden.filter(func(b): return COLORES.has(b))
	preguntas_por_bloque = por_bloque
	_resultados.clear()
	actual = 0
	queue_redraw()


## Registra el resultado de la pregunta en curso y avanza el marcador.
func registrar(acierto: bool) -> void:
	# Master no tiene puntos propios, asi que una vez completada la fila
	# se deja de registrar y el marcador se retira.
	if _resultados.size() >= _total_puntos():
		actual = -1
		queue_redraw()
		return
	_resultados.append(acierto)
	actual = _resultados.size()
	if actual >= _total_puntos():
		actual = -1
	queue_redraw()


func _total_puntos() -> int:
	return orden_bloques.size() * preguntas_por_bloque


## Situa el marcador al inicio de un bloque, sin tocar lo ya respondido.
func saltar_a_bloque(indice_bloque: int) -> void:
	var total := _total_puntos()
	var destino: int = mini(indice_bloque * preguntas_por_bloque, total)
	while _resultados.size() < destino:
		_resultados.append(true)
	# Al pasar a Master, que no tiene puntos, el marcador se retira.
	actual = -1 if destino >= total else destino
	queue_redraw()


func _draw() -> void:
	var y := maxf(size.y, (RADIO + HOLGURA_ANILLO) * 2.0) * 0.5
	var x := RADIO + HOLGURA_ANILLO
	var indice := 0

	for b in orden_bloques.size():
		var bloque: String = orden_bloques[b]
		var color_bloque: Color = COLORES.get(bloque, Color.WHITE)
		for _i in preguntas_por_bloque:
			var centro := Vector2(x, y)
			# Antialiasing explicito: el proyecto corre en GL
			# Compatibility, que no aplica MSAA en 2D, asi que cada
			# primitiva tiene que suavizar su propio contorno.
			draw_circle(
				centro, RADIO, _color_punto(indice, color_bloque), true, -1.0, true
			)
			if indice == actual:
				draw_arc(
					centro, RADIO + HOLGURA_ANILLO * 0.6, 0.0, TAU, 24,
					COLOR_ACTUAL, GROSOR_ANILLO, true
				)
			x += SEPARACION
			indice += 1


func _color_punto(indice: int, color_bloque: Color) -> Color:
	if indice >= _resultados.size():
		return COLOR_PENDIENTE
	return color_bloque if _resultados[indice] else COLOR_FALLADA
