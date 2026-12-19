extends CanvasLayer
signal terminada
const UI=preload("res://scripts/hud/ui_aventura.gd")
const TRAZO=preload("res://scripts/hud/trazos_tienda.gd")
var _raiz: Control
var _lienzo: Control
var _adorno: Floritura
var _efecto: ShaderMaterial
var _tween: Tween
var _cerrada=false

class Floritura extends Control:
	var tiempo=0.0
	func _ready() -> void:mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		tiempo+=delta
		queue_redraw()
	func _draw() -> void:
		var centro=Vector2(960,530)
		var tinta=Color("a8c0b5")
		var avance=clampf(tiempo/0.7,0,1)
		for signo in [-1,1]:
			var puntos=PackedVector2Array()
			for j in 61:
				var t=j/60.0*avance
				puntos.append(centro+Vector2(signo*(180+400*t),100+32*sin(t*PI)))
			TRAZO.linea(self,puntos,tinta,2,false)
			for i in 7:
				var x=230+i*47
				var y=100+32*sin((x-180)/400.0*PI)
				var a=centro+Vector2(signo*x,y)
				var hoja=PackedVector2Array([a,a+Vector2(signo*9,-23),a+Vector2(signo*25,-32),a+Vector2(signo*17,-8)])
				if avance>(i+1)/8.0:draw_colored_polygon(hoja,Color(tinta,0.7))
		for i in 32:
			var angulo=i*2.39996
			var radio=150.0+fmod(i*43.0+tiempo*32.0,540.0)
			var c=centro+Vector2.from_angle(angulo)*Vector2(radio,radio*0.54)
			var alfa=sin(clampf(tiempo/0.45,0,1)*PI/2)*0.5
			var s=2.0+(i%3)
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,-s),c+Vector2(s,0),c+Vector2(0,s),c-Vector2(s,0)]),Color(tinta,alfa))

func mostrar(detalle: String) -> void:
	layer=4
	_raiz=Control.new()
	_raiz.theme=load("res://assets/fonts/theme_principal.tres")
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var copia=BackBufferCopy.new()
	copia.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	_raiz.add_child(copia)
	var post=ColorRect.new()
	post.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_efecto=ShaderMaterial.new()
	_efecto.shader=load("res://assets/shaders/victoria.gdshader")
	post.material=_efecto
	_raiz.add_child(post)
	post.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lienzo=Control.new()
	_lienzo.size=Vector2(1920,1080)
	_raiz.add_child(_lienzo)
	var ui=UI.new(_lienzo)
	_adorno=Floritura.new()
	ui.rect(_adorno,Rect2(0,0,1920,1080))
	ui.texto("VICTORIA",Rect2(300,360,1320,170),136,UI.PAPEL,true,1)
	ui.texto(detalle,Rect2(400,540,1120,62),37,Color("a8c0b5"),false,1)
	var pasar=ui.boton("Ver resultados",Rect2(800,790,320,58),_terminar)
	pasar.grab_focus()
	_raiz.resized.connect(_centrar)
	_centrar()
	_lienzo.modulate.a=0
	_tween=create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_lienzo,"modulate:a",1.0,0.4)
	_tween.tween_method(func(v):_efecto.set_shader_parameter("fuerza",v),0.0,1.0,0.5)
	_tween.chain().tween_interval(1.6)
	_tween.chain().tween_property(_lienzo,"modulate:a",0.0,0.3)
	_tween.chain().tween_callback(_terminar)

func _process(_delta: float) -> void:
	if is_instance_valid(_adorno) and _efecto:_efecto.set_shader_parameter("avance",_adorno.tiempo)

func _centrar() -> void:
	var s=minf(_raiz.size.x/1920.0,_raiz.size.y/1080.0)
	_lienzo.scale=Vector2.ONE*s
	_lienzo.position=(_raiz.size-Vector2(1920,1080)*s)*0.5

func _terminar() -> void:
	if _cerrada:return
	_cerrada=true
	if _tween and _tween.is_valid():_tween.kill()
	hide()
	terminada.emit()
	queue_free()
