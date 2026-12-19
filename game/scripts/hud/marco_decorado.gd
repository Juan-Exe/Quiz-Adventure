@tool
extends Control
## Marco nativo del rediseño de Figma: geometría recalculada al redimensionar.
## En respuestas, relleno y estados comparten el contorno; el texto sigue en el Button.

const TRAZO:=preload("res://scripts/hud/trazos_tienda.gd")
var _color_resultado := Color.TRANSPARENT
var _ultimo_modo := -1

@export_enum("Enunciado", "Respuesta") var variante: int = 0:
	set(valor):
		variante=valor
		queue_redraw()
@export var color_borde := Color("394747"):
	set(valor):
		color_borde=valor
		queue_redraw()
@export var color_esquina := Color("4b6c7b"):
	set(valor):
		color_esquina=valor
		queue_redraw()
@export_range(1.0,8.0,0.5) var grosor_exterior: float = 5.0:
	set(valor):
		grosor_exterior=valor
		queue_redraw()
@export_range(2.0,20.0,0.5) var separacion: float = 11.0:
	set(valor):
		separacion=valor
		queue_redraw()
@export_range(8.0,80.0,1.0) var tamano_esquina: float = 44.0:
	set(valor):
		tamano_esquina=valor
		queue_redraw()

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	resized.connect(queue_redraw)
	var boton:=get_parent() as Button
	if boton:
		show_behind_parent=true
		for senal in [boton.mouse_entered,boton.mouse_exited,boton.focus_entered,boton.focus_exited]:
			senal.connect(queue_redraw)
	set_process(boton!=null)

func _process(_delta: float) -> void:
	var modo: int=(get_parent() as Button).get_draw_mode()
	if modo!=_ultimo_modo:
		_ultimo_modo=modo
		queue_redraw()

func establecer_resultado(color: Color) -> void:
	_color_resultado=color
	queue_redraw()

func limpiar_resultado() -> void:
	_color_resultado=Color.TRANSPARENT
	queue_redraw()

func _contorno_interior(distancia: float) -> PackedVector2Array:
	var x:=distancia+5.0
	var y:=distancia+2.0
	var m:=size.y*0.5
	var punta:=minf(6.0,minf(size.x,size.y)*0.08)
	return PackedVector2Array([
		Vector2(x,y),Vector2(size.x-x,y),Vector2(size.x-x,m-punta),
		Vector2(size.x-x-punta,m),Vector2(size.x-x,m+punta),
		Vector2(size.x-x,size.y-y),Vector2(x,size.y-y),
		Vector2(x,m+punta),Vector2(x+punta,m),Vector2(x,m-punta),
	])

func _linea(puntos: PackedVector2Array, color: Color, grosor: float) -> void:
	if puntos.size()<2:
		return
	TRAZO.linea(self,puntos,color,grosor)

func _rectangulo(margen: float, color: Color, grosor: float) -> void:
	TRAZO.linea(self,TRAZO.rectangulo(Rect2(Vector2(margen,margen),size-Vector2.ONE*margen*2)),color,grosor)

func _rellenar_marco(interior: PackedVector2Array, color: Color) -> void:
	# Banda continua entre el contorno interior y el exterior: sin huecos que
	# dejen ver el escenario entre los trazos, ni otra capa sobre el relleno.
	var exterior:=PackedVector2Array()
	for i in interior.size():
		var p:=interior[i]
		if i==0 or i==6:
			p.x=0
		elif i>=1 and i<=5:
			p.x=size.x
		else:
			p.x=0
		if i<=1:
			p.y=0
		elif i==5 or i==6:
			p.y=size.y
		exterior.append(p)
	for i in interior.size():
		var siguiente: int=(i+1)%interior.size()
		draw_colored_polygon(PackedVector2Array([
			interior[i],exterior[i],exterior[siguiente],interior[siguiente],
		]),color)

func _reflejar(puntos: PackedVector2Array, derecha: bool, abajo: bool) -> PackedVector2Array:
	var resultado:=PackedVector2Array()
	for p in puntos:
		resultado.append(Vector2(size.x-p.x if derecha else p.x,size.y-p.y if abajo else p.y))
	return resultado

func _borde_triangulo(origen: Vector2, lado: float, grosor: float, derecha: bool, abajo: bool) -> void:
	# Figma usa un trazo exterior: su cara interior coincide con el triángulo.
	# La unión a inglete se construye como geometría, sin estirar una imagen.
	var interior:=PackedVector2Array([origen,origen+Vector2(lado,0),origen+Vector2(0,lado)])
	var exterior:=PackedVector2Array([
		origen-Vector2.ONE*grosor,
		origen+Vector2(lado+grosor*(1.0+sqrt(2.0)),-grosor),
		origen+Vector2(-grosor,lado+grosor*(1.0+sqrt(2.0))),
	])
	interior=_reflejar(interior,derecha,abajo)
	exterior=_reflejar(exterior,derecha,abajo)
	for i in 3:
		var siguiente: int=(i+1)%3
		draw_colored_polygon(PackedVector2Array([
			exterior[i],exterior[siguiente],interior[siguiente],interior[i],
		]),color_borde)
	# El mismo acabado fino y antialias del resto del marco.
	_linea(exterior,color_borde,0.65)
	_linea(interior,color_borde,0.65)

func _sombra_interior_panel(ancho: float) -> void:
	var exterior:=TRAZO.rectangulo(Rect2(Vector2.ZERO,size))
	var interior:=TRAZO.rectangulo(Rect2(Vector2.ONE*ancho,size-Vector2.ONE*ancho*2.0))
	for i in 4:
		var siguiente: int=(i+1)%4
		draw_colored_polygon(PackedVector2Array([
			exterior[i],exterior[siguiente],interior[siguiente],interior[i],
		]),Color(0,0,0,0.1))

func _draw() -> void:
	if size.x<8 or size.y<8:
		return
	var limite:=minf(size.x,size.y)
	var distancia:=minf(separacion,limite*0.16)
	var borde:=color_borde
	var boton:=get_parent() as Button
	var acento:=borde
	if variante==1:
		var relleno:=Color("394747b3")
		if _color_resultado.a>0:
			relleno=Color(color_borde.lerp(_color_resultado,0.72),1.0)
			borde=color_borde.lerp(_color_resultado,0.24)
			acento=_color_resultado.lerp(Color("e1f5ec"),0.28)
		elif boton and not boton.disabled:
			if boton.is_pressed():
				relleno=Color("365c65")
				acento=Color("9ac8c3")
			elif boton.is_hovered() or boton.has_focus():
				relleno=Color("4b6c7b")
				acento=Color("a8cec9")
		# El color de cada estado se recorta a la misma geometría que su borde.
		var interior_respuesta:=_contorno_interior(distancia)
		var fondo_marco:=color_esquina
		if _color_resultado.a>0:
			fondo_marco=fondo_marco.lerp(_color_resultado,0.18)
		_rellenar_marco(interior_respuesta,fondo_marco)
		draw_colored_polygon(interior_respuesta,relleno)
	if variante==0:
		var lado:=minf(tamano_esquina,limite*0.30)
		var proporcion:=lado/44.0
		var triangulo:=PackedVector2Array([Vector2.ZERO,Vector2(lado,0),Vector2(0,lado)])
		# Orden del SVG original: panel y sus dos rectángulos; encima las esquinas.
		# Así los rectángulos no atraviesan las caras interiores de los triángulos.
		_sombra_interior_panel(minf(grosor_exterior*2.0,limite*0.1))
		_rectangulo(grosor_exterior*0.5,borde,grosor_exterior)
		_rectangulo(distancia,borde,2.0)
		# Sombra interior de Figma: desplazamiento de 9 px hacia el centro,
		# opacidad 10 %, recortada a cada triángulo y reflejada con él.
		var sombra:=9.0*proporcion
		var sombra_esquina:=PackedVector2Array([
			Vector2.ZERO,Vector2(lado,0),Vector2(lado-sombra,sombra),
			Vector2(sombra,sombra),Vector2(sombra,lado-sombra),Vector2(0,lado),
		])
		for derecha in [false,true]:
			for abajo in [false,true]:
				draw_colored_polygon(_reflejar(triangulo,derecha,abajo),color_esquina)
				draw_colored_polygon(_reflejar(sombra_esquina,derecha,abajo),Color(0,0,0,0.1))
				_borde_triangulo(Vector2.ZERO,lado,grosor_exterior,derecha,abajo)
				_borde_triangulo(Vector2.ONE*6.0*proporcion,34.0*proporcion,2.0*proporcion,derecha,abajo)
	else:
		_rectangulo(grosor_exterior*0.5,borde,grosor_exterior)
		_rectangulo(distancia,borde,2.0)
		# Capas exteriores y remates sesgados, independientes del ancho del botón.
		var saliente:=minf(4.0,limite*0.04)
		_linea(PackedVector2Array([
			Vector2(-saliente,5),Vector2(size.x+saliente,5),
			Vector2(size.x+saliente,size.y-5),Vector2(-saliente,size.y-5),
		]),Color(borde,0.7),2.0)
		var largo:=minf(116.0,size.x*0.23)
		var remate:=PackedVector2Array([Vector2(0,-4),Vector2(largo,-4),Vector2(largo-14,1),Vector2(0,1)])
		for derecha in [false,true]:
			for abajo in [false,true]:
				var remate_reflejado:=_reflejar(remate,derecha,abajo)
				draw_colored_polygon(remate_reflejado,borde)
				_linea(remate_reflejado,borde,0.8)
		_linea(_contorno_interior(distancia),acento,1.5)
