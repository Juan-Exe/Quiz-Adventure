@tool
extends Control
## Ambiente dibujado detrás de los personajes y de toda la interfaz.
## No utiliza entrada, colisiones, puntuación ni el reloj de la partida.

@export var activo: bool = true:
	set(valor):
		activo=valor
		visible=valor
		_configurar_proceso()
@export var animar_en_editor: bool = false:
	set(valor):
		animar_en_editor=valor
		_configurar_proceso()
const PERFILES := {
	"facil":{"hojas":10,"viento":0.45},
	"intermedio":{"hojas":16,"viento":0.65},
	"dificil":{"hojas":22,"viento":0.90},
	"master":{"hojas":26,"viento":1.0},
}

@export_range(0.0,1.0,0.05) var viento: float = 0.45
@export_range(0.0,0.4,0.01) var intensidad_bruma: float = 0.28:
	set(valor):
		intensidad_bruma=valor
		_actualizar_bruma()
@export_range(0,30,1) var cantidad_hojas: int = 10:
	set(valor):
		cantidad_hojas=valor
		_generar_hojas()
@export_range(0,80,1) var cantidad_matas: int = 44:
	set(valor):
		cantidad_matas=valor
		_generar_hierba()

var _tiempo := 0.0
var _acumulado := 0.0
var _deriva_hojas := 0.0
var _viento_actual := 0.45
var _perfil := ""
var _hojas: Array[Dictionary] = []
var _matas: Array[Dictionary] = []
static var _imagenes_terreno: Dictionary = {}
var _imagen_terreno: Image

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	resized.connect(_actualizar_terreno)
	_generar_hojas()
	_viento_actual=viento
	_actualizar_terreno.call_deferred()
	_actualizar_bruma()
	_configurar_proceso()

func establecer_dificultad(dificultad: String, inmediato: bool=false) -> void:
	if not PERFILES.has(dificultad):
		return
	if dificultad!=_perfil:
		_perfil=dificultad
		viento=float(PERFILES[dificultad].viento)
		cantidad_hojas=int(PERFILES[dificultad].hojas)
	if inmediato:
		_viento_actual=viento

func _configurar_proceso() -> void:
	if is_inside_tree():
		set_process(activo and (not Engine.is_editor_hint() or animar_en_editor) and DisplayServer.get_name()!="headless")

func _actualizar_bruma() -> void:
	var bruma:=get_node_or_null("Bruma") as ColorRect
	if bruma and bruma.material:
		bruma.material.set_shader_parameter("intensidad",intensidad_bruma)

func _generar_hojas() -> void:
	_hojas.clear()
	var azar:=RandomNumberGenerator.new()
	azar.seed=20261206
	for i in cantidad_hojas:
		_hojas.append({
			"fase":azar.randf(),"duracion":azar.randf_range(16,24),
			# Secuencia repartida por toda la altura incluso con pocas hojas.
			"altura":lerpf(-0.03,0.94,fposmod(0.075+i*0.61803398875,1.0)),
			"tamano":azar.randf_range(8,15),
			"giro":azar.randf_range(0,TAU),"tono":i%4,
		})
	queue_redraw()

func _generar_hierba() -> void:
	_matas.clear()
	if not _imagen_terreno or size.x<=0 or size.y<=0:
		return
	var azar:=RandomNumberGenerator.new()
	azar.seed=14062026
	var intentos:=0
	var escala:=size.y/1080.0
	while _matas.size()<cantidad_matas and intentos<cantidad_matas*12:
		intentos+=1
		var profundidad:=azar.randf_range(0.03,0.95)
		var posicion:=Vector2(azar.randf_range(0.01,0.99),0.59+profundidad*0.39)
		var alto:=lerpf(11,26,profundidad)
		if not _zona_verde(posicion*size,alto*escala,19.0*escala):
			continue
		_matas.append({
			"posicion":posicion,"alto":alto,"fase":azar.randf_range(0,TAU),
			"tono":_matas.size()%3,
		})
	var hierba:=get_node_or_null("Hierba") as Control
	if hierba:
		hierba.queue_redraw()

func _actualizar_terreno() -> void:
	var fondo:=get_parent() as TextureRect
	var hierba:=get_node_or_null("Hierba") as Control
	if not fondo or not fondo.texture or not hierba:
		return
	var clave:=fondo.texture.resource_path
	if not _imagenes_terreno.has(clave):
		var imagen:=fondo.texture.get_image()
		if imagen.is_compressed():
			imagen.decompress()
		_imagenes_terreno[clave]=imagen
	_imagen_terreno=_imagenes_terreno[clave]
	hierba.material.set_shader_parameter("terreno",fondo.texture)
	hierba.material.set_shader_parameter("tamano_textura",Vector2(_imagen_terreno.get_size()))
	hierba.material.set_shader_parameter("tamano_lienzo",size)
	_generar_hierba()

func _es_verde(punto: Vector2) -> bool:
	if not _imagen_terreno:
		return false
	var textura:=Vector2(_imagen_terreno.get_size())
	var escala:=maxf(size.x/textura.x,size.y/textura.y)
	var pixel: Vector2=(punto+(textura*escala-size)*0.5)/escala
	if pixel.x<0 or pixel.y<0 or pixel.x>=textura.x or pixel.y>=textura.y:
		return false
	var color:=_imagen_terreno.get_pixelv(Vector2i(pixel))
	return Vector3(color.r-145.0/255.0,color.g-200.0/255.0,color.b-130.0/255.0).length_squared()<0.03*0.03

func _zona_verde(base: Vector2, alto: float, margen: float) -> bool:
	for x in [-margen,0.0,margen]:
		for y in [0.0,-alto*0.55,-alto*1.1]:
			if not _es_verde(base+Vector2(x,y)):
				return false
	return true

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_acumulado+=delta
	if _acumulado<1.0/30.0:
		return
	_viento_actual=move_toward(_viento_actual,viento,_acumulado*0.20)
	_deriva_hojas+=_acumulado*(0.45+_viento_actual)
	_tiempo+=_acumulado
	_acumulado=0.0
	var bruma:=get_node_or_null("Bruma") as ColorRect
	if bruma and bruma.material:
		bruma.material.set_shader_parameter("tiempo",_deriva_hojas)
	var hierba:=get_node_or_null("Hierba") as Control
	if hierba:
		hierba.queue_redraw()
	queue_redraw()

func _dibujar_hierba(lienzo: Control) -> void:
	if size.x<=0 or size.y<=0:
		return
	var escala:=size.y/1080.0
	var verdes: Array[Color]=[Color("6f9f68"),Color("80ae6d"),Color("89b574")]
	for mata in _matas:
		var base: Vector2=mata.posicion*size
		var alto: float=mata.alto*escala
		var rafaga: float=sin(_tiempo*1.9-base.x*0.004+float(mata.fase))*_viento_actual
		var tono: Color=verdes[int(mata.tono)]
		tono.a=0.88
		for brizna in 2:
			var origen:=base+Vector2((brizna-0.5)*4.0*escala,0)
			var altura: float=alto*(0.80+0.20*brizna)
			var inclinacion: float=(rafaga*10.0+(brizna-0.5)*3.0)*escala
			var puntos:=PackedVector2Array([
				origen+Vector2(-1.5*escala,0),
				origen+Vector2(inclinacion*0.32-1.0*escala,-altura*0.5),
				origen+Vector2(inclinacion,-altura),
				origen+Vector2(inclinacion*0.32+1.0*escala,-altura*0.5),
				origen+Vector2(1.5*escala,0),
			])
			lienzo.draw_colored_polygon(puntos,tono)

func _posicion_hoja(hoja: Dictionary, fase: float) -> Vector2:
	return Vector2(
		(-0.10+1.20*fase)*size.x,
		(float(hoja.altura)+fase*0.10+sin(fase*TAU*2+float(hoja.giro))*(0.02+_viento_actual*0.015))*size.y
	)

func _draw() -> void:
	if size.x<=0 or size.y<=0:
		return
	var escala:=size.y/1080.0
	var colores: Array[Color]=[Color("70966a"),Color("8daa73"),Color("a7b77e"),Color("668d7b")]
	for hoja in _hojas:
		var fase: float=fposmod(float(hoja.fase)+_deriva_hojas/float(hoja.duracion),1.0)
		var centro:=_posicion_hoja(hoja,fase)
		var giro: float=float(hoja.giro)+_tiempo*0.9+sin(_tiempo+float(hoja.giro))*0.35
		var largo: float=float(hoja.tamano)*escala
		var ancho: float=largo*0.43*(0.3+0.7*absf(cos(_tiempo*2.0+float(hoja.giro))))
		var puntos:=PackedVector2Array()
		for punto in [Vector2(-largo,0),Vector2(-largo*0.25,-ancho),Vector2(largo,0),Vector2(largo*0.1,ancho)]:
			puntos.append(centro+punto.rotated(giro))
		var tono: Color=colores[int(hoja.tono)]
		tono.a=sin(PI*fase)*0.80
		draw_colored_polygon(puntos,tono)
