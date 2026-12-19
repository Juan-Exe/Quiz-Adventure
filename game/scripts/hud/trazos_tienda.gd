extends RefCounted
## Geometría editable. Equivale a los trazos con textura suave del original, no a una textura SVG.
static var _ruido: FastNoiseLite
static var _cache: Dictionary={}

static func linea(canvas: CanvasItem, puntos: PackedVector2Array, color: Color, ancho: float, cerrar: bool=true) -> void:
	var llave:=str(puntos)+str(cerrar)
	if not _cache.has(llave):
		if _ruido==null:
			_ruido=FastNoiseLite.new()
			_ruido.seed=1838
			_ruido.frequency=0.999
			_ruido.fractal_octaves=3
		var muestreo:=PackedVector2Array()
		var extremos:=puntos.duplicate()
		if cerrar:extremos.append(extremos[0])
		for i in extremos.size()-1:
			var longitud:=extremos[i].distance_to(extremos[i+1])
			var pasos:=maxi(1,ceili(longitud/1.2))
			for j in pasos:
				var p:=extremos[i].lerp(extremos[i+1],float(j)/pasos)
				var textura:=Vector2(_ruido.get_noise_2d(p.x,p.y),_ruido.get_noise_2d(p.x+713,p.y+239))*0.65
				muestreo.append(p+textura)
		if cerrar:muestreo.append(muestreo[0])
		else:muestreo.append(extremos[-1])
		if _cache.size()>=256:_cache.erase(_cache.keys()[0])
		_cache[llave]=muestreo
	var ancho_final:=ancho
	if canvas.has_meta("trazo_minimo_px"):
		var escala:=canvas.get_screen_transform().get_scale().abs()
		ancho_final=maxf(ancho,float(canvas.get_meta("trazo_minimo_px"))/maxf(0.01,minf(escala.x,escala.y)))
	canvas.draw_polyline(_cache[llave],color,ancho_final,true)

static func rectangulo(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])

static func redondeado(rect: Rect2, radio: float) -> PackedVector2Array:
	var puntos:=PackedVector2Array()
	var centros: Array[Vector2]=[Vector2(rect.end.x-radio,rect.position.y+radio),rect.end-Vector2(radio,radio),Vector2(rect.position.x+radio,rect.end.y-radio),rect.position+Vector2(radio,radio)]
	for i in 4:
		for j in 17:
			var angulo:=-PI/2+i*PI/2+j*PI/32
			puntos.append(centros[i]+Vector2.from_angle(angulo)*radio)
	return puntos

static func concavo(rect: Rect2, centros: Array[Vector2], radio: float) -> PackedVector2Array:
	# Intersecciones reales del rectángulo con los círculos de recorte del original.
	var puntos:=PackedVector2Array()
	for i in 4:
		var c:=centros[i]
		var inicio: float
		var fin: float
		match i:
			0:
				inicio=PI-asin(clampf((rect.position.y-c.y)/radio,-1,1))
				fin=acos(clampf((rect.end.x-c.x)/radio,-1,1))
			1:
				inicio=-acos(clampf((rect.end.x-c.x)/radio,-1,1))
				fin=-PI-asin(clampf((rect.end.y-c.y)/radio,-1,1))
			2:
				inicio=asin(clampf((rect.end.y-c.y)/radio,-1,1))
				fin=-acos(clampf((rect.position.x-c.x)/radio,-1,1))
			3:
				inicio=acos(clampf((rect.position.x-c.x)/radio,-1,1))
				fin=asin(clampf((rect.position.y-c.y)/radio,-1,1))
		for j in 17:
			puntos.append(c+Vector2.from_angle(lerpf(inicio,fin,j/16.0))*radio)
	return puntos
