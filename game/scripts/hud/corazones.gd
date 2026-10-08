@tool
extends Control
## Indicador de vida con los corazones del diseno.
##
## La silueta es un hexagono de seis vertices medidos sobre
## "Corazones.png" (958 x 802 px), expresados como fraccion del ancho
## y del alto. Reproduce el contorno original con un margen inferior
## al 0.5 % del ancho.
##
## El corazon se dibuja entero en tono atenuado y encima se repintan en
## rojo pleno los cuadrados que siguen intactos. La silueta nunca se
## rompe ni se parte por la mitad: lo que cambia es que piezas quedan
## encendidas, igual que en los archivos "Perdida de corazon *.png".
##
## Para eso el corazon se construye con tres cuadrados girados, y el
## dano apaga uno cada vez:
##   -0.25 (facil)   se apaga el lobulo derecho
##   -0.50 (media)   se apaga tambien el cuerpo
##   -0.75           resiste solo el lobulo izquierdo
##   -1.00           el corazon desaparece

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

	# El dano apaga cuadrados enteros, que es para lo que el corazon se
	# construyo con tres piezas. Segun los archivos de diseno:
	#   -0.25 (facil)   se apaga el lobulo derecho
	#   -0.50 (media)   se apaga tambien el cuerpo
	#   -0.75           queda solo el lobulo izquierdo
	# El corazon nunca se parte por la mitad: cambia que cuadros siguen
	# encendidos.
	var y_hombros := origen.y + ANCHO * RAZON_ALTO * RAZON_HOMBROS
	var lobulo_izq := _rombo(Vector2(origen.x + ANCHO * 0.332, y_hombros), ANCHO * 0.664)
	var lobulo_der := _rombo(Vector2(origen.x + ANCHO * 0.667, y_hombros), ANCHO * 0.664)
	var cuerpo := _rombo(Vector2(origen.x + ANCHO * 0.5, y_hombros), ANCHO * 0.998)

	# Los umbrales se leen sobre lo que falta, no sobre lo que queda:
	# medio corazon perdido (el fallo de facil) apaga un solo cuadro, y
	# tres cuartos (el de media) apagan dos. Comparar contra la porcion
	# restante dejaba el caso de 0.5 justo en el borde y se apagaban dos
	# cuadros donde el diseno pide uno.
	var perdida := 1.0 - porcion
	var encendidas: Array = []
	if perdida <= 0.5:
		# Facil: cae el lobulo derecho. El cuerpo se queda, pero
		# recortado, porque por debajo cubre la zona del lobulo caido y
		# volveria a encender lo que acaba de apagarse.
		encendidas = [lobulo_izq]
		for resto in Geometry2D.clip_polygons(cuerpo, lobulo_der):
			encendidas.append(resto)
	elif perdida <= 0.75:
		# Media: cae tambien el cuerpo y resiste el lobulo izquierdo.
		encendidas = [lobulo_izq]

	for pieza in encendidas:
		for trozo in Geometry2D.intersect_polygons(pieza, silueta):
			draw_colored_polygon(trozo, COLOR_LLENO)


func _silueta(origen: Vector2) -> PackedVector2Array:
	var alto := ANCHO * RAZON_ALTO
	var puntos := PackedVector2Array()
	for p in PERFIL:
		puntos.append(origen + Vector2(p.x * ANCHO, p.y * alto))
	return puntos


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
