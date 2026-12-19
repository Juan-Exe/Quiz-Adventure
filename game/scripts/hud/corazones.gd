@tool
extends Control
## Indicador de vida con los corazones del diseño, dibujados con geometría nativa.
## El rediseño añade contornos negros, borde claro y bisel al relleno original.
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

const TRAZO := preload("res://scripts/hud/trazos_tienda.gd")
var _recuperaciones: Dictionary = {}
var _tweens_recuperacion: Dictionary = {}
var _alfa_recuperacion := 1.0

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
## Se deja algo mas de aire porque el repaso que suaviza el contorno
## se dibuja centrado en el borde y sobresale media linea por lado.
const RAZON_HUECO := 0.055
## Altura de la linea de hombros, el punto mas ancho del corazon.
const RAZON_HOMBROS := 0.397

const CUADROS_POR_CORAZON := 3

## Grosor del repaso que suaviza los bordes. Un valor bajo basta para
## tapar el escalonado sin engordar la figura.
const GROSOR_CONTORNO := 0.6

## Sacudida del corazon golpeado: se desplaza y vuelve, sin rebotes
## exagerados. El resto de la fila no se mueve, de modo que la vista
## se dirige sola al corazon que acaba de recibir.
const SACUDIDA_PIXELES := 3.2
const SACUDIDA_DURACION := 0.26
## Destello breve antes de asentarse en el tono apagado.
const DESTELLO_DURACION := 0.16
const COLOR_DESTELLO := Color("#FFD9D9")

## Al vaciarse un corazon, sus tres cuadros salen despedidos y se
## desvanecen. Es el unico momento con particulas, para que marque.
const ESQUIRLAS_DURACION := 0.42
const ESQUIRLA_DISTANCIA := 13.0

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

@export_group("Rediseño")
@export_range(20.0,96.0,1.0) var ancho_corazon: float = ANCHO:
	set(valor):
		ancho_corazon=clampf(valor,20.0,96.0)
		_actualizar_tamano()
@export var color_relleno: Color = COLOR_LLENO:
	set(valor):
		color_relleno=valor
		queue_redraw()
@export var color_borde_claro := Color("e1f5ec"):
	set(valor):
		color_borde_claro=valor
		queue_redraw()
@export var color_borde_oscuro := Color.BLACK:
	set(valor):
		color_borde_oscuro=valor
		queue_redraw()

func _escala_redisenio() -> float:
	return ancho_corazon/ANCHO

func _margen_redisenio() -> float:
	return 12.0*_escala_redisenio()

func _paso_corazon() -> float:
	return ancho_corazon+2.0*_margen_redisenio()+ancho_corazon*RAZON_HUECO


## Desplazamiento de cada corazon mientras dura su sacudida.
var _sacudida: Dictionary = {}
## Corazones que estan destellando tras recibir el golpe.
var _destello: Dictionary = {}
## Esquirlas en vuelo: cada una guarda centro, direccion y avance.
var _esquirlas: Array = []


func _ready() -> void:
	_actualizar_tamano()


func configurar(maximos: int, cuadros_actuales: int) -> void:
	for tween in _tweens_recuperacion.values():
		if tween.is_valid():tween.kill()
	_tweens_recuperacion.clear()
	_recuperaciones.clear()
	corazones_maximos = maximos
	cuadros = cuadros_actuales
	_sacudida.clear()
	_destello.clear()
	_esquirlas.clear()


func actualizar(cuadros_actuales: int) -> void:
	var antes := cuadros
	cuadros = cuadros_actuales
	if cuadros_actuales < antes:
		_animar_golpe(antes, cuadros_actuales)
	elif cuadros_actuales > antes:
		_animar_recuperacion(antes,cuadros_actuales)


func _animar_recuperacion(antes: int, ahora: int) -> void:
	for indice in range(floori(antes/3.0),mini(corazones_maximos,ceili(ahora/3.0))):
		if _tweens_recuperacion.has(indice):_tweens_recuperacion[indice].kill()
		_recuperaciones[indice]={"avance":0.0,"nuevo":antes<=indice*3}
		var tween:=create_tween()
		_tweens_recuperacion[indice]=tween
		tween.tween_method(_fijar_recuperacion.bind(indice),0.0,1.0,0.62)
		tween.tween_callback(_terminar_recuperacion.bind(indice))

func _fijar_recuperacion(valor: float, indice: int) -> void:
	if _recuperaciones.has(indice):
		_recuperaciones[indice].avance=valor
		queue_redraw()

func _terminar_recuperacion(indice: int) -> void:
	_recuperaciones.erase(indice)
	_tweens_recuperacion.erase(indice)
	queue_redraw()


## Reacciona al golpe: sacude el corazon afectado y, si alguno quedo
## vacio, lanza sus esquirlas.
func _animar_golpe(antes: int, ahora: int) -> void:
	# El corazon golpeado es el que contenia el ultimo cuadro perdido,
	# es decir el que estaba vivo justo antes del golpe.
	var golpeado := clampi(
		(antes - 1) / CUADROS_POR_CORAZON, 0, corazones_maximos - 1
	)

	_sacudir(golpeado)
	_destellar(golpeado)

	# Corazones que se vaciaron del todo con este golpe.
	var primero_vacio := (ahora + CUADROS_POR_CORAZON - 1) / CUADROS_POR_CORAZON
	var ultimo_vacio := (antes + CUADROS_POR_CORAZON - 1) / CUADROS_POR_CORAZON
	for i in range(primero_vacio, ultimo_vacio):
		if i >= 0 and i < corazones_maximos:
			_estallar(i)


func _sacudir(indice: int) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# Un golpe seco hacia fuera y un regreso amortiguado.
	tween.tween_method(
		_fijar_sacudida.bind(indice), 0.0, SACUDIDA_PIXELES, SACUDIDA_DURACION * 0.3
	)
	tween.tween_method(
		_fijar_sacudida.bind(indice), SACUDIDA_PIXELES, -SACUDIDA_PIXELES * 0.45,
		SACUDIDA_DURACION * 0.35
	)
	tween.tween_method(
		_fijar_sacudida.bind(indice), -SACUDIDA_PIXELES * 0.45, 0.0,
		SACUDIDA_DURACION * 0.35
	)


func _fijar_sacudida(valor: float, indice: int) -> void:
	_sacudida[indice] = valor
	queue_redraw()


func _destellar(indice: int) -> void:
	var tween := create_tween()
	tween.tween_method(_fijar_destello.bind(indice), 1.0, 0.0, DESTELLO_DURACION)


func _fijar_destello(valor: float, indice: int) -> void:
	_destello[indice] = valor
	queue_redraw()


## Lanza los tres cuadros del corazon que acaba de vaciarse.
func _estallar(indice: int) -> void:
	var alto := ancho_corazon * RAZON_ALTO
	var margen:=_margen_redisenio()
	var base := Vector2(indice * _paso_corazon() + margen + ancho_corazon * 0.5, margen + alto * RAZON_HOMBROS)
	# Las tres esquirlas salen en abanico hacia arriba, no en todas
	# direcciones: queda mas contenido y no invade la fila vecina.
	var direcciones := [
		Vector2(-0.75, -0.66), Vector2(0.0, -1.0), Vector2(0.75, -0.66)
	]
	for dir in direcciones:
		var esquirla := {"centro": base, "dir": dir, "avance": 0.0}
		_esquirlas.append(esquirla)
		var tween := create_tween()
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_method(
			func(v: float):
				esquirla["avance"] = v
				queue_redraw(),
			0.0, 1.0, ESQUIRLAS_DURACION
		)
		tween.tween_callback(func():
			_esquirlas.erase(esquirla)
			queue_redraw()
		)


func _actualizar_tamano() -> void:
	custom_minimum_size = Vector2(
		corazones_maximos * (ancho_corazon+2.0*_margen_redisenio()) + maxi(corazones_maximos - 1, 0) * (ancho_corazon * RAZON_HUECO),
		ancho_corazon * RAZON_ALTO+2.0*_margen_redisenio()
	)
	queue_redraw()


func _draw() -> void:
	var paso := _paso_corazon()
	for i in corazones_maximos:
		# Cuadros vivos de este corazon, de 0 a 3. El ultimo corazon de
		# la fila es el primero en vaciarse.
		var vivos := clampi(
			cuadros - i * CUADROS_POR_CORAZON, 0, CUADROS_POR_CORAZON
		)
		if vivos <= 0:
			continue
		# La sacudida desplaza solo al corazon golpeado.
		var desvio: float = _sacudida.get(i, 0.0)*_escala_redisenio()
		var origen:=Vector2(i*paso+desvio,0)+Vector2.ONE*_margen_redisenio()
		_alfa_recuperacion=1.0
		if _recuperaciones.has(i):
			var t: float=_recuperaciones[i].avance
			var nuevo: bool=_recuperaciones[i].nuevo
			var escala:=lerpf(0.82 if nuevo else 1.0,1.0,t)+sin(PI*t)*0.12
			var centro:=origen+Vector2(ancho_corazon,ancho_corazon*RAZON_ALTO)*0.5
			_alfa_recuperacion=smoothstep(0.0,0.28,t) if nuevo else 1.0
			draw_set_transform(centro*(1.0-escala)+Vector2(0,-4.0*_escala_redisenio()*sin(PI*t)),0,Vector2.ONE*escala)
		_dibujar_corazon(origen,vivos,i)
		draw_set_transform(Vector2.ZERO)
	_alfa_recuperacion=1.0
	_dibujar_esquirlas()


## Restos del corazon que acaba de romperse, alejandose y apagandose.
func _dibujar_esquirlas() -> void:
	var lado := ancho_corazon * 0.3
	for e in _esquirlas:
		var avance: float = e["avance"]
		var centro: Vector2 = e["centro"] + e["dir"] * ESQUIRLA_DISTANCIA * avance * _escala_redisenio()
		var color := color_relleno
		color.a = 1.0 - avance
		# Encogen conforme se alejan, para que el estallido se cierre.
		_poligono_suave(_rombo(centro, lado * (1.0 - avance * 0.55)), color)


func _dibujar_corazon(origen: Vector2, vivos: int, indice: int = -1) -> void:
	var silueta := _silueta(origen)
	var escala:=_escala_redisenio()
	for capa in [[6.0,color_borde_oscuro],[4.2,color_borde_claro],[2.2,color_borde_oscuro]]:
		for forma in Geometry2D.offset_polygon(silueta,float(capa[0])*escala,Geometry2D.JOIN_MITER):
			_poligono_suave(forma,capa[1])
	var interiores:=Geometry2D.offset_polygon(silueta,-1.2*escala,Geometry2D.JOIN_MITER)

	# Justo tras el golpe el corazon aclara un instante, para que el
	# impacto se note aunque el cuadro perdido sea pequeno.
	var brillo: float = _destello.get(indice, 0.0)
	var rojo := color_relleno if brillo <= 0.0 else color_relleno.lerp(COLOR_DESTELLO, brillo)

	# El contorno se dibuja siempre completo y encima se apagan los
	# cuadros perdidos. Pintar al reves, repintando en rojo lo que
	# sigue vivo, no servia: las piezas se solapan entre si y el cuerpo
	# volvia a cubrir el lobulo que acababa de caer.
	_poligono_suave(silueta, rojo.darkened(0.25))
	for interior in interiores:
		_relleno_recuperacion(interior,rojo)
	if vivos >= CUADROS_POR_CORAZON:
		return

	var y_hombros := origen.y + ancho_corazon * RAZON_ALTO * RAZON_HOMBROS

	# Los tres cuadrados girados del diseno, medidos sobre los archivos
	# "Perdida de corazon *.png": los dos de arriba, centrados en la
	# linea de hombros a un tercio y dos tercios del ancho, forman los
	# lobulos y la V; el de abajo, centrado y mas bajo, cierra la punta.
	var alto := ancho_corazon * RAZON_ALTO
	var lado := ancho_corazon * 0.666
	var sup_izq := _rombo(Vector2(origen.x + ancho_corazon * 0.332, y_hombros), lado)
	var sup_der := _rombo(Vector2(origen.x + ancho_corazon * 0.667, y_hombros), lado)
	# El cuadro inferior se alarga un pelo para que su vertice alcance
	# la punta del contorno y no quede un pixel apagado ahi.
	var inferior := _rombo(
		Vector2(origen.x + ancho_corazon * 0.5, origen.y + alto * 0.602), lado * 1.02
	)

	# Primero se apaga todo el corazon y despues se repintan en rojo los
	# cuadrados que siguen vivos, por orden: el inferior encima del
	# derecho y el izquierdo encima de todos. Ese solapamiento es el que
	# da los bordes en diagonal del diseno; apagar las piezas una a una
	# dejaba el corte demasiado a la izquierda en la linea de hombros.
	_poligono_suave(silueta, COLOR_HERIDO.darkened(0.25))
	for interior in interiores:
		_relleno_recuperacion(interior,COLOR_HERIDO)

	var encendidos: Array = []
	match vivos:
		2:
			# El cuadro inferior se recorta contra el derecho ya caido:
			# comparten la mitad derecha del cuerpo y, sin recortar,
			# volveria a encender lo que el golpe acaba de apagar.
			encendidos = [sup_izq]
			for resto in Geometry2D.clip_polygons(inferior, sup_der):
				encendidos.append(resto)
		1:
			encendidos = [sup_izq]

	for pieza in encendidos:
		for trozo in Geometry2D.intersect_polygons(pieza, silueta):
			# Sin repasar el contorno: estas piezas van por dentro del
			# corazon y la linea sobresalia de la silueta, dejando un
			# saliente rojo fuera de la figura.
			_relleno_recuperacion(trozo, rojo.darkened(0.25))
		for interior in interiores:
			for trozo in Geometry2D.intersect_polygons(pieza,interior):
				_relleno_recuperacion(trozo,rojo)


## Rellena un poligono y repasa su contorno con una linea suavizada.
##
## El proyecto corre en GL Compatibility, que no aplica MSAA en 2D, y
## draw_colored_polygon no admite antialiasing propio: sus diagonales
## salen escalonadas. draw_polyline si lo admite, de modo que una
## pasada fina del mismo color sobre el borde disimula los escalones.
func _poligono_suave(puntos: PackedVector2Array, color: Color) -> void:
	if puntos.size() < 3:
		return
	_relleno_recuperacion(puntos, color)
	color.a*=_alfa_recuperacion
	TRAZO.linea(self,puntos,color,GROSOR_CONTORNO*_escala_redisenio())


func _relleno_recuperacion(puntos: PackedVector2Array, color: Color) -> void:
	color.a*=_alfa_recuperacion
	draw_colored_polygon(puntos,color)


func _silueta(origen: Vector2) -> PackedVector2Array:
	var alto := ancho_corazon * RAZON_ALTO
	var puntos := PackedVector2Array()
	for p in PERFIL:
		puntos.append(origen + Vector2(p.x * ancho_corazon, p.y * alto))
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
