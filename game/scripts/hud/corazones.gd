@tool
extends Control
## Indicador de vida con los corazones del diseno.
##
## La silueta es un hexagono de seis vertices medidos sobre
## "Corazones.png" (958 x 802 px), expresados como fraccion del ancho
## y del alto. Reproduce el contorno original con un margen inferior
## al 0.5 % del ancho.
##
## El corazon se dibuja entero en tono atenuado y encima se repinta en
## rojo pleno la fraccion que sigue viva, recortada de izquierda a
## derecha. La silueta nunca se rompe: solo cambia cuanto de ella esta
## encendido, igual que en los archivos "Perdida de corazon *.png".
##
## El corte es proporcional y no por piezas, porque el dano del juego
## llega en cuartos de corazon (0.5 en facil, 0.75 en media) y los tres
## cuadrados del diseno solo permitirian tercios.

const COLOR_LLENO := Color("#C52424")
## El cuadro herido es el mismo rojo con opacidad reducida.
const COLOR_HERIDO := Color("#C52424", 0.45)

## Ancho de un corazon; el resto de medidas se derivan de el.
const ANCHO := 30.0
## Alto respecto al ancho, segun el diseno (802 / 958).
const RAZON_ALTO := 0.837
## En el diseno los corazones casi se tocan: 22 px sobre 958 de ancho.
const RAZON_HUECO := 0.023

## Contorno en fracciones (x del ancho, y del alto), en orden horario
## desde la cima del lobulo izquierdo.
const PERFIL: Array[Vector2] = [
	Vector2(0.332, 0.000),  # cima del lobulo izquierdo
	Vector2(0.499, 0.197),  # fondo de la V central
	Vector2(0.667, 0.000),  # cima del lobulo derecho
	Vector2(0.998, 0.397),  # hombro derecho
	Vector2(0.500, 1.000),  # punta
	Vector2(0.001, 0.397),  # hombro izquierdo
]

## Altura de la linea de hombros, el punto mas ancho del corazon.
const RAZON_HOMBROS := 0.397

## Exportados para ver y ajustar el indicador desde el editor; en
## ejecucion los sobrescribe configurar() con el estado real.
@export var corazones_maximos: int = 3:
	set(valor):
		corazones_maximos = valor
		_actualizar_tamano()
@export var vida: float = 3.0:
	set(valor):
		vida = valor
		queue_redraw()


func _ready() -> void:
	_actualizar_tamano()


func configurar(maximos: int, vida_actual: float) -> void:
	corazones_maximos = maximos
	vida = vida_actual


func actualizar(vida_actual: float) -> void:
	vida = vida_actual


func _actualizar_tamano() -> void:
	custom_minimum_size = Vector2(
		corazones_maximos * ANCHO + maxi(corazones_maximos - 1, 0) * (ANCHO * RAZON_HUECO),
		ANCHO * RAZON_ALTO
	)
	queue_redraw()


func _draw() -> void:
	var paso := ANCHO + ANCHO * RAZON_HUECO
	for i in corazones_maximos:
		# Porcion de este corazon que sigue viva, de 0.0 a 1.0.
		var porcion := clampf(vida - float(i), 0.0, 1.0)
		if porcion <= 0.0:
			continue
		_dibujar_corazon(Vector2(i * paso, 0.0), porcion)


func _dibujar_corazon(origen: Vector2, porcion: float) -> void:
	var silueta := _silueta(origen)

	# El corazon conserva siempre su silueta completa: el dano no borra
	# partes, solo atenua uno o dos de los tres cuadrados. Asi aparece
	# en los archivos "Perdida de corazon *.png".
	draw_colored_polygon(silueta, COLOR_LLENO if porcion >= 1.0 else COLOR_HERIDO)
	if porcion >= 1.0:
		return

	# La parte viva se recorta por proporcion y no por piezas enteras.
	# El dano del juego llega en cuartos (0.5, 0.75, 0.25 de corazon) y
	# los tres cuadrados solo permiten tercios, asi que repartir por
	# pieza dejaba fallos sin cambio visible. Cortando por area el
	# descuento siempre se nota.
	var alto := ANCHO * RAZON_ALTO
	var recorte := _rectangulo(
		Rect2(origen.x, origen.y, ANCHO * porcion, alto)
	)
	for trozo in Geometry2D.intersect_polygons(recorte, silueta):
		draw_colored_polygon(trozo, COLOR_LLENO)


func _silueta(origen: Vector2) -> PackedVector2Array:
	var alto := ANCHO * RAZON_ALTO
	var puntos := PackedVector2Array()
	for p in PERFIL:
		puntos.append(origen + Vector2(p.x * ANCHO, p.y * alto))
	return puntos


func _rectangulo(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		r.position,
		r.position + Vector2(r.size.x, 0.0),
		r.position + r.size,
		r.position + Vector2(0.0, r.size.y),
	])
