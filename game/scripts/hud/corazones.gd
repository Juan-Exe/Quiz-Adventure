@tool
extends Control
## Indicador de vida con los corazones del diseno.
##
## La silueta es un hexagono de seis vertices medidos sobre
## "Corazones.png" (958 x 802 px), expresados como fraccion del ancho
## y del alto. Reproduce el contorno original con un margen inferior
## al 0.5 % del ancho.
##
## La vida se cuenta en CUADROS, no en corazones: cada corazon esta
## hecho de tres cuadrados girados, de modo que tres corazones suman
## nueve cuadros. Un fallo apaga tantos cuadros como marque su
## dificultad y se consumen de derecha a izquierda, igual que en los
## archivos "Perdida de corazon *.png":
##   1 cuadro  (facil)   se apaga el lobulo derecho
##   2 cuadros (media)   se apaga tambien el cuerpo
##   3 cuadros (dificil) el corazon entero
##
## El corazon nunca se parte por la mitad ni pierde su contorno: lo
## que cambia es cuales de sus tres cuadrados siguen encendidos.

const COLOR_LLENO := Color("#C52424")
## El cuadro perdido es un gris azulado opaco, no el mismo rojo
## translucido: sobre el cielo claro de la escena la version
## semitransparente se confundia con el fondo y el primer fallo pasaba
## desapercibido. Este tono mantiene distancia tanto del cielo como del
## rojo vivo, de modo que un cuadro apagado se lee como un hueco.
const COLOR_HERIDO := Color("#4A5866")

## Ancho de un corazon; el resto de medidas se derivan de el.
const ANCHO := 30.0
## Alto respecto al ancho, segun el diseno (802 / 958).
const RAZON_ALTO := 0.837
## En el diseno los corazones casi se tocan: 22 px sobre 958 de ancho.
const RAZON_HUECO := 0.023
## Altura de la linea de hombros, el punto mas ancho del corazon.
const RAZON_HOMBROS := 0.397

const CUADROS_POR_CORAZON := 3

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

## Exportados para ver y ajustar el indicador desde el editor; en
## ejecucion los sobrescribe configurar() con el estado real.
@export var corazones_maximos: int = 3:
	set(valor):
		corazones_maximos = valor
		_actualizar_tamano()
## Cuadros de vida restantes, de 0 a corazones_maximos * 3.
@export var cuadros: int = 9:
	set(valor):
		cuadros = maxi(valor, 0)
		queue_redraw()


func _ready() -> void:
	_actualizar_tamano()


func configurar(maximos: int, cuadros_actuales: int) -> void:
	corazones_maximos = maximos
	cuadros = cuadros_actuales


func actualizar(cuadros_actuales: int) -> void:
	cuadros = cuadros_actuales


func _actualizar_tamano() -> void:
	custom_minimum_size = Vector2(
		corazones_maximos * ANCHO + maxi(corazones_maximos - 1, 0) * (ANCHO * RAZON_HUECO),
		ANCHO * RAZON_ALTO
	)
	queue_redraw()


func _draw() -> void:
	var paso := ANCHO + ANCHO * RAZON_HUECO
	for i in corazones_maximos:
		# Cuadros vivos de este corazon, de 0 a 3. El ultimo corazon de
		# la fila es el primero en vaciarse.
		var vivos := clampi(
			cuadros - i * CUADROS_POR_CORAZON, 0, CUADROS_POR_CORAZON
		)
		if vivos <= 0:
			continue
		_dibujar_corazon(Vector2(i * paso, 0.0), vivos)


func _dibujar_corazon(origen: Vector2, vivos: int) -> void:
	var silueta := _silueta(origen)

	# El contorno se dibuja siempre completo y encima se apagan los
	# cuadros perdidos. Pintar al reves, repintando en rojo lo que
	# sigue vivo, no servia: las piezas se solapan entre si y el cuerpo
	# volvia a cubrir el lobulo que acababa de caer.
	draw_colored_polygon(silueta, COLOR_LLENO)
	if vivos >= CUADROS_POR_CORAZON:
		return

	var y_hombros := origen.y + ANCHO * RAZON_ALTO * RAZON_HOMBROS
	var alto := ANCHO * RAZON_ALTO

	# Los cuadros caen de derecha a izquierda. Cada perdida se apaga
	# como una banda vertical, de modo que el corte sigue el eje de la
	# V y el corazon no pierde su forma.
	var apagado_desde := ANCHO
	match vivos:
		2:
			# Cae el lobulo derecho: se apaga la mitad derecha por
			# encima de los hombros, donde vive ese cuadro.
			var zona := _rectangulo(Rect2(
				origen.x + ANCHO * 0.5, origen.y,
				ANCHO * 0.5, y_hombros - origen.y
			))
			for trozo in Geometry2D.intersect_polygons(zona, silueta):
				draw_colored_polygon(trozo, COLOR_HERIDO)
			return
		1:
			# Cae tambien el cuerpo: resiste solo la mitad izquierda.
			apagado_desde = ANCHO * 0.5
		0:
			apagado_desde = 0.0

	var resto := _rectangulo(Rect2(
		origen.x + apagado_desde, origen.y, ANCHO - apagado_desde, alto
	))
	for trozo in Geometry2D.intersect_polygons(resto, silueta):
		draw_colored_polygon(trozo, COLOR_HERIDO)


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


## Un cuadrado girado 45 grados: el bloque con el que esta construido
## el corazon en el diseno original.
func _rombo(centro: Vector2, diagonal: float) -> PackedVector2Array:
	var r := diagonal * 0.5
	return PackedVector2Array([
		centro + Vector2(0.0, -r),
		centro + Vector2(r, 0.0),
		centro + Vector2(0.0, r),
		centro + Vector2(-r, 0.0),
	])
