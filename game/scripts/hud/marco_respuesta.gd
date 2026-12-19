@tool
extends Control
## Piezas nativas con esquinas fijas; solo se extiende el centro.
## El fondo se toma del enunciado para compartir su tono y opacidad.

const TRAZO:=preload("res://scripts/hud/trazos_tienda.gd")

@export_range(2.0,5.0,0.5) var espacio_puntas: float = 3.0:
	set(valor):
		espacio_puntas=valor
		queue_redraw()
@export_range(0.8,1.2,0.05) var escala_detalles: float = 1.0:
	set(valor):
		escala_detalles=valor
		queue_redraw()
@export_range(55.0,100.0,1.0) var ancho_remate: float = 70.0:
	set(valor):
		ancho_remate=clampf(valor,55.0,100.0)
		queue_redraw()
@export var color_fondo := Color(0.2235,0.2784,0.2784,0.7):
	set(valor):
		color_fondo=valor
		queue_redraw()
@export var color_borde := Color("394747"):
	set(valor):
		color_borde=valor
		queue_redraw()
@export var color_remate := Color("4b6c7b"):
	set(valor):
		color_remate=valor
		queue_redraw()
@export var color_hover := Color("3e5b5c"):
	set(valor):
		color_hover=valor
		queue_redraw()
@export var color_acierto := Color("4e6f65"):
	set(valor):
		color_acierto=valor
		queue_redraw()
@export var color_fallo := Color("765860"):
	set(valor):
		color_fallo=valor
		queue_redraw()
@export_range(0.85,1.0,0.01) var opacidad_hover: float = 0.92

var _resultado := 0
var _modo_anterior := -1
var _hover := 0.0
var _foco_teclado := false
var _edad_resultado := 0.0
var _fractura := 0.0
var _mitad_izquierda := PackedVector2Array()
var _mitad_derecha := PackedVector2Array()
var _rebote_activo := false
var _pivote_antes_rebote := Vector2.ZERO

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	show_behind_parent=true
	resized.connect(queue_redraw)
	var boton:=get_parent() as Button
	if boton:
		for senal in [boton.mouse_entered,boton.mouse_exited,boton.focus_entered,boton.focus_exited]:
			senal.connect(queue_redraw)
		boton.focus_entered.connect(func():_foco_teclado=not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		boton.focus_exited.connect(func():_foco_teclado=false)
		boton.mouse_exited.connect(func():_foco_teclado=false)
	set_process(boton!=null)
	var panel:=get_node_or_null("../../../Enunciado") as Panel
	if panel:
		panel.get_theme_stylebox("panel").changed.connect(queue_redraw)

func _process(delta: float) -> void:
	var boton:=get_parent() as Button
	var modo: int=boton.get_draw_mode()
	var objetivo:=1.0 if not boton.disabled and (boton.is_hovered() or _foco_teclado) else 0.0
	var anterior:=_hover
	_hover=move_toward(_hover,objetivo,delta/(0.18 if objetivo>_hover else 0.26))
	var animando:=_resultado!=0 and _edad_resultado<1.5
	if animando:
		_edad_resultado+=delta
		_fractura=smoothstep(0.02,0.24,_edad_resultado) if _resultado<0 else 0.0
	if _rebote_activo:
		_actualizar_rebote(boton)
	if modo!=_modo_anterior or not is_equal_approx(anterior,_hover) or animando:
		_modo_anterior=modo
		queue_redraw()

func establecer_resultado(color: Color) -> void:
	_restaurar_rebote()
	_resultado=1 if color.g>color.r else -1
	_edad_resultado=0.0
	_fractura=0.0
	if _resultado>0:
		var boton:=get_parent() as Button
		_pivote_antes_rebote=boton.pivot_offset
		_rebote_activo=true
	queue_redraw()

func limpiar_resultado() -> void:
	_restaurar_rebote()
	_resultado=0
	_edad_resultado=0.0
	_fractura=0.0
	queue_redraw()

func _actualizar_rebote(boton: Button) -> void:
	if _edad_resultado>=0.46:
		_restaurar_rebote()
		return
	var factor: float
	if _edad_resultado<0.07:
		factor=lerpf(1.0,0.985,smoothstep(0.0,0.07,_edad_resultado))
	elif _edad_resultado<0.19:
		factor=lerpf(0.985,1.035,smoothstep(0.07,0.19,_edad_resultado))
	elif _edad_resultado<0.33:
		factor=lerpf(1.035,0.995,smoothstep(0.19,0.33,_edad_resultado))
	else:
		factor=lerpf(0.995,1.0,smoothstep(0.33,0.46,_edad_resultado))
	# El pivote inferior convierte la expansión uniforme en un pequeño salto.
	# Se anima el Button completo, incluido su texto y el marco nativo.
	boton.pivot_offset=boton.size*0.5+Vector2(0,180.0)
	boton.scale=Vector2.ONE*factor

func _restaurar_rebote() -> void:
	if not _rebote_activo:
		return
	var boton:=get_parent() as Button
	if boton:
		boton.scale=Vector2.ONE
		boton.pivot_offset=_pivote_antes_rebote
	_rebote_activo=false

func _fondo_comun() -> Color:
	var panel:=get_node_or_null("../../../Enunciado") as Panel
	if panel:
		var estilo:=panel.get_theme_stylebox("panel") as StyleBoxFlat
		if estilo:
			return estilo.bg_color
	return color_fondo

func _reflejar(puntos: PackedVector2Array, derecha: bool, abajo: bool=false) -> PackedVector2Array:
	var reflejo:=PackedVector2Array()
	for p in puntos:
		reflejo.append(Vector2(size.x-p.x if derecha else p.x,size.y-p.y if abajo else p.y))
	return reflejo

func _superficie(puntos: PackedVector2Array, color: Color) -> void:
	if _resultado<0 and _fractura>0 and not _mitad_izquierda.is_empty():
		for izquierda in [true,false]:
			var mascara:=_mitad_izquierda if izquierda else _mitad_derecha
			var desplazamiento:=Vector2(-2.8,1.0) if izquierda else Vector2(2.8,-1.0)
			for fragmento in Geometry2D.intersect_polygons(puntos,mascara):
				var movido:=PackedVector2Array()
				for p in fragmento:
					movido.append(p+desplazamiento*_fractura)
				_superficie_directa(movido,color)
		return
	_superficie_directa(puntos,color)

func _superficie_directa(puntos: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(puntos,color)
	if color.is_equal_approx(color_borde):
		TRAZO.linea(self,puntos,color,0.75)
	else:
		var linea:=puntos.duplicate()
		linea.append(linea[0])
		draw_polyline(linea,color,0.65,true)

func _rellenar_rectangulo(rect: Rect2, color: Color) -> void:
	_superficie(PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]),color)

func _preparar_grieta(s: float) -> void:
	var centro:=size.x*0.5
	var grieta:=PackedVector2Array([
		Vector2(centro,-20),Vector2(centro,size.y*0.05),
		Vector2(centro-3*s,size.y*0.22),Vector2(centro+4*s,size.y*0.39),
		Vector2(centro-4*s,size.y*0.55),Vector2(centro+4*s,size.y*0.72),
		Vector2(centro,size.y*0.9),Vector2(centro,size.y+20),
	])
	_mitad_izquierda=PackedVector2Array([Vector2(-20,-20)])
	_mitad_izquierda.append_array(grieta)
	_mitad_izquierda.append(Vector2(-20,size.y+20))
	_mitad_derecha=PackedVector2Array([Vector2(size.x+20,-20),Vector2(size.x+20,size.y+20)])
	grieta.reverse()
	_mitad_derecha.append_array(grieta)

func _iluminacion_hover(panel: Rect2, s: float, fuerza: float) -> void:
	# Luz amplia dentro del fondo, sin anillos ni reflejos sobre los bordes.
	# Los tonos oscuros azul verdosos evitan el aspecto blanco del halo.
	if fuerza<=0.001 or _resultado!=0:
		return
	var interior:=panel.grow(-9.8*s)
	if interior.size.y<=0:
		return
	var filas:=24
	var alto:=interior.size.y/filas
	for i in filas:
		var t: float=(i+0.5)/filas
		var tono:=Color("527c7e")
		tono.a=sin(PI*t)*0.12*fuerza
		# Sin contornos antialias entre franjas: no deben aparecer rayas.
		draw_rect(Rect2(interior.position+Vector2(0,i*alto),Vector2(interior.size.x,alto)),tono)

func _expandir(puntos: PackedVector2Array, distancia: float) -> PackedVector2Array:
	var resultado:=PackedVector2Array()
	for i in puntos.size():
		var p:=puntos[i]
		var entrada: Vector2=(p-puntos[(i-1+puntos.size())%puntos.size()]).normalized()
		var salida: Vector2=(puntos[(i+1)%puntos.size()]-p).normalized()
		var a:=p+Vector2(entrada.y,-entrada.x)*distancia
		var b:=p+Vector2(salida.y,-salida.x)*distancia
		var divisor:=entrada.cross(salida)
		resultado.append(a+entrada*((b-a).cross(salida)/divisor) if absf(divisor)>0.0001 else a)
	return resultado

func _tapas_figma(s: float) -> void:
	# Pieza original completa, antes de que el panel central la cubra.
	# Se recorta su zona visible ANTES de adaptarla: la pendiente no cambia.
	var pieza:=PackedVector2Array([
		Vector2(10.9297,4),Vector2(115.6015,4),Vector2(25.8268,57),
		Vector2(115.6015,110),Vector2(10.9297,110),
	])
	var banda:=PackedVector2Array([Vector2(0,0),Vector2(160,0),Vector2(160,8),Vector2(0,8)])
	var formas: Array[PackedVector2Array]=[_expandir(pieza,4),pieza]
	var extremo_original:=0.0
	for p in formas[0]:
		extremo_original=maxf(extremo_original,p.x)
	var acortar:=maxf(0.0,extremo_original-ancho_remate)
	for i in formas.size():
		for recorte in Geometry2D.intersect_polygons(formas[i],banda):
			var superior:=PackedVector2Array()
			for p in recorte:
				# Trasladar el extremo completo acorta solo la zona recta:
				# la diagonal conserva su ángulo y el trazo su espesor.
				var x: float=p.x-acortar if p.x>25.8268 else p.x
				superior.append(Vector2(x*s,(p.y+espacio_puntas)*s))
			for derecha in [false,true]:
				for abajo in [false,true]:
					_superficie(_reflejar(superior,derecha,abajo),color_borde if i==0 else color_remate)

func _borde(rect: Rect2, grosor: float) -> void:
	_rellenar_rectangulo(Rect2(rect.position,Vector2(rect.size.x,grosor)),color_borde)
	_rellenar_rectangulo(Rect2(Vector2(rect.position.x,rect.end.y-grosor),Vector2(rect.size.x,grosor)),color_borde)
	_rellenar_rectangulo(Rect2(rect.position+Vector2(0,grosor),Vector2(grosor,rect.size.y-2*grosor)),color_borde)
	_rellenar_rectangulo(Rect2(Vector2(rect.end.x-grosor,rect.position.y+grosor),Vector2(grosor,rect.size.y-2*grosor)),color_borde)

func _draw() -> void:
	if size.x<8 or size.y<8:
		return
	# El detalle tiene su propia escala, independiente de la altura de fila.
	var s:=minf(escala_detalles,minf(size.x/300.0,size.y/75.0))
	var base:=_fondo_comun()
	var relleno:=base
	var luz_hover:=smoothstep(0.0,1.0,_hover)
	relleno=base.lerp(Color(color_hover.r,color_hover.g,color_hover.b,opacidad_hover),luz_hover)
	_preparar_grieta(s)
	var sacudida:=sin(_edad_resultado*75.0)*2.0*(1.0-smoothstep(0.0,0.35,_edad_resultado)) if _resultado<0 else 0.0
	draw_set_transform(Vector2(sacudida,0))
	var margen:=16.1425*s
	var alto_remate: float=(8.0+espacio_puntas)*s
	var panel:=Rect2(Vector2(margen,alto_remate),size-Vector2(2*margen,2*alto_remate))
	# Placa exterior y segunda pieza lateral de la referencia. Solo ocupan
	# el borde: no hay superficies opacas debajo del centro translúcido.
	for derecha in [false,true]:
		var x: float=size.x-margen if derecha else 0.0
		var placa:=Rect2(Vector2(x,alto_remate),Vector2(margen,size.y-2*alto_remate))
		_rellenar_rectangulo(placa,Color("4b6c7b"))
		_borde(placa,3*s)
		var riel:=PackedVector2Array([
			Vector2(6.9297*s,alto_remate),Vector2(margen,alto_remate),
			Vector2(margen,size.y-alto_remate),Vector2(6.9297*s,size.y-alto_remate),
		])
		_superficie(_reflejar(riel,derecha),color_borde)
		for p in riel.size():
			if riel[p].x<margen-0.01:
				riel[p].x=10.9297*s
		_superficie(_reflejar(riel,derecha),color_remate)
	_tapas_figma(s)
	# Fondo común con el enunciado, aplicado una sola vez.
	_rellenar_rectangulo(panel,relleno)
	var confirmacion:=sin(PI*clampf(_edad_resultado/0.55,0.0,1.0)) if _resultado>0 else 0.0
	_iluminacion_hover(panel,s,luz_hover)
	# El acierto conserva solo el barrido: el contorno nunca se ilumina.
	if _resultado>0 and _edad_resultado<0.55:
		var avance:=clampf(_edad_resultado/0.55,0.0,1.0)
		var x:=lerpf(panel.position.x-45*s,panel.end.x+45*s,avance)
		var barrido:=PackedVector2Array([Vector2(x,panel.position.y),Vector2(x+28*s,panel.position.y),Vector2(x+8*s,panel.end.y),Vector2(x-20*s,panel.end.y)])
		var interior:=panel.grow(-9.5*s)
		var limite:=PackedVector2Array([interior.position,interior.position+Vector2(interior.size.x,0),interior.end,interior.position+Vector2(0,interior.size.y)])
		for recorte in Geometry2D.intersect_polygons(barrido,limite):
			_superficie(recorte,Color(0.80,0.91,0.86,confirmacion*0.12))
	# Separación real de las capas de Figma: borde exterior de 4, espacio
	# de 3,3 y segundo borde de 2. No se reduce todo a una línea diminuta.
	var franja:=9.3*s
	_rellenar_rectangulo(Rect2(panel.position,Vector2(panel.size.x,franja)),color_remate)
	_rellenar_rectangulo(Rect2(Vector2(panel.position.x,panel.end.y-franja),Vector2(panel.size.x,franja)),color_remate)
	_rellenar_rectangulo(Rect2(panel.position+Vector2(0,franja),Vector2(franja,panel.size.y-2*franja)),color_remate)
	_rellenar_rectangulo(Rect2(Vector2(panel.end.x-franja,panel.position.y+franja),Vector2(franja,panel.size.y-2*franja)),color_remate)
	_borde(panel,4*s)
	_borde(panel.grow(-7.3*s),2*s)
	var medio:=size.y*0.5
	var base_x:=panel.position.x+2.0*s
	var triangulo:=PackedVector2Array([
		Vector2(base_x,medio-10.3923*s),Vector2(base_x+9.3736*s,medio),Vector2(base_x,medio+10.3923*s),
	])
	for derecha in [false,true]:
		_superficie(_reflejar(_expandir(triangulo,2*s),derecha),color_borde)
		_superficie(_reflejar(triangulo,derecha),color_remate)
	draw_set_transform(Vector2.ZERO)
