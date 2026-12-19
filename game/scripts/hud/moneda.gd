@tool
extends Control
## Moneda facetada compartida por precios, saldo y demostraciones, con el trazo de la interfaz.
const TRAZO:=preload("res://scripts/hud/trazos_tienda.gd")
const BORDE:=Color("394747")

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _pieza(puntos: PackedVector2Array, color: Color, borde: float=0.0) -> void:
	draw_colored_polygon(puntos,color)
	if borde>0:TRAZO.linea(self,puntos,BORDE,borde)

func _draw() -> void:
	if size.x<1 or size.y<1:return
	var factor:=minf(size.x,size.y)/64.0*0.98
	draw_set_transform((size-Vector2.ONE*64*factor)*0.5+Vector2(0,0.8),0,Vector2.ONE*factor)
	_pieza(PackedVector2Array([Vector2(30,3),Vector2(47,7),Vector2(59,21),Vector2(60,39),Vector2(49,54),Vector2(32,61),Vector2(15,56),Vector2(5,42),Vector2(4,25),Vector2(14,10)]),Color("527d7b"),3.5)
	_pieza(PackedVector2Array([Vector2(14,10),Vector2(30,5),Vector2(47,9),Vector2(55,20),Vector2(45,23),Vector2(33,16),Vector2(17,18),Vector2(7,30)]),Color("90afa4"))
	_pieza(PackedVector2Array([Vector2(58,37),Vector2(47,41),Vector2(39,53),Vector2(18,54),Vector2(32,59),Vector2(48,52)]),Color("3c5c63"))
	_pieza(PackedVector2Array([Vector2(29,12),Vector2(43,15),Vector2(52,26),Vector2(51,40),Vector2(40,51),Vector2(26,52),Vector2(14,42),Vector2(12,28),Vector2(18,17)]),Color("709995"),2)
	_pieza(PackedVector2Array([Vector2(33,21),Vector2(41,32),Vector2(31,44),Vector2(23,33)]),Color("476f73"),2)
	_pieza(PackedVector2Array([Vector2(33,25),Vector2(37,31),Vector2(31,38),Vector2(27,33)]),Color("9bb9ab"))
	draw_set_transform(Vector2.ZERO)
