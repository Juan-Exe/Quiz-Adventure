@tool
extends Control
## Rectángulo exterior, rectángulo interior y contorno redondeado independientes, como Figma.
@export_enum("Panel", "Comprar", "Titulo") var variante := 0
const ESTILO:=preload("res://scripts/hud/estilo_tienda.gd")
const TRAZO:=preload("res://scripts/hud/trazos_tienda.gd")
var _hover:=0.0

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	set_process(get_parent() is Button)

func _process(delta: float) -> void:
	var boton:=get_parent() as Button
	if not boton or not is_visible_in_tree():return
	var objetivo:=1.0 if not boton.disabled and (boton.is_hovered() or boton.has_focus()) else 0.0
	var antes:=_hover
	_hover=move_toward(_hover,objetivo,delta/0.2)
	if not is_equal_approx(antes,_hover):queue_redraw()

func _lente(y: float, mitad: float) -> void:
	var forma:=PackedVector2Array()
	for signo in [-1.0,1.0]:
		for i in 101:
			var t:=i/100.0 if signo<0 else 1.0-i/100.0
			forma.append(Vector2(t*size.x,y+signo*mitad*(1.0-pow(2.0*t-1.0,2))))
	draw_colored_polygon(forma,ESTILO.BORDE)
	TRAZO.linea(self,forma,Color(ESTILO.BORDE,0.8),0.55)

func _titulo() -> void:
	var fuente:=get_theme_font("font","Button")
	var palabra:="COMODINES"
	var avance:=0.0
	for letra in palabra:avance+=fuente.get_string_size(letra,HORIZONTAL_ALIGNMENT_LEFT,-1,40).x
	var espacio:=(288.0-avance)/8.0
	var x:=(size.x-288.0)*0.5
	for letra in palabra:
		draw_string(fuente,Vector2(x,50),letra,HORIZONTAL_ALIGNMENT_LEFT,-1,40,ESTILO.BORDE)
		x+=fuente.get_string_size(letra,HORIZONTAL_ALIGNMENT_LEFT,-1,40).x+espacio
	_lente(6.5,1.5)
	_lente(9.5,0.5)
	_lente(60.5,0.5)
	_lente(63.5,1.5)
	for y in [6.5,63.5]:
		var c:=Vector2(size.x*0.5-1.5,y)
		var rombo:=PackedVector2Array([c+Vector2(0,-6.5),c+Vector2(6.5,0),c+Vector2(0,6.5),c+Vector2(-6.5,0)])
		draw_colored_polygon(rombo,ESTILO.BORDE)
		TRAZO.linea(self,rombo,ESTILO.BORDE,0.45)

func _draw() -> void:
	if size.x<8 or size.y<8:return
	if variante==2:
		_titulo()
		return
	var comprar:=variante==1
	var exterior:=Rect2(Vector2.ONE*(1.5 if comprar else 2.5),size-Vector2.ONE*(3 if comprar else 5))
	var fondo:=ESTILO.BASE.lightened(_hover*0.035)
	draw_rect(exterior,fondo)
	if not comprar:
		draw_rect(exterior.grow(-5),Color(0,0,0,0.1),false,10,true)
	TRAZO.linea(self,TRAZO.rectangulo(exterior),ESTILO.BORDE,2.3 if comprar else 5.0)
	var margen:=5.0 if comprar else 11.5
	var interior:=Rect2(Vector2.ONE*margen,size-Vector2.ONE*margen*2)
	if comprar:
		# La banda de sombra queda dentro de la cápsula, después de los dos rectángulos.
		TRAZO.linea(self,TRAZO.redondeado(interior.grow(-2.7),15.3),Color(0.12,0.20,0.22,0.22),3.0)
	TRAZO.linea(self,TRAZO.rectangulo(interior),ESTILO.BORDE,1.5 if comprar else 3.0)
	TRAZO.linea(self,TRAZO.redondeado(interior,18.0 if comprar else 28.5),ESTILO.BORDE,1.5 if comprar else 3.0)
