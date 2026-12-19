@tool
extends Control
## Tarjeta 420 × 140: dos contornos recortados por círculos de radio 23.5 / 24.
const ESTILO:=preload("res://scripts/hud/estilo_tienda.gd")
const TRAZO:=preload("res://scripts/hud/trazos_tienda.gd")
var seleccionado:=false:
	set(v):
		seleccionado=v
		queue_redraw()
var bloqueado:=false
var _hover:=0.0
var _seleccion:=0.0

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	show_behind_parent=true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)
	set_process(not Engine.is_editor_hint())

func _process(delta: float) -> void:
	var boton:=get_parent() as Button
	if not boton or not is_visible_in_tree():return
	var antes:=_hover
	_hover=move_toward(_hover,1.0 if boton.is_hovered() or boton.has_focus() else 0.0,delta*5)
	var seleccion_antes:=_seleccion
	_seleccion=move_toward(_seleccion,1.0 if seleccionado else 0.0,delta*6)
	if not is_equal_approx(antes,_hover) or not is_equal_approx(seleccion_antes,_seleccion):queue_redraw()

func _draw() -> void:
	if size.x<50 or size.y<50:return
	var centros: Array[Vector2]=[Vector2(size.x,0),size,Vector2(0,size.y),Vector2.ZERO]
	var exterior:=TRAZO.concavo(Rect2(Vector2(1.5,1.5),size-Vector2(3,3)),centros,23.5)
	var fuerza:=maxf(_hover*0.025,_seleccion*0.04)
	var base:=ESTILO.INTERIOR.lightened(fuerza)
	draw_colored_polygon(exterior,base)
	TRAZO.linea(self,exterior,ESTILO.BORDE,3)
	var dentro: Array[Vector2]=[Vector2(size.x-3,3),size-Vector2(3,3),Vector2(3,size.y-3),Vector2(3,3)]
	var interior:=TRAZO.concavo(Rect2(Vector2(5,5),size-Vector2(10,10)),dentro,24)
	TRAZO.linea(self,interior,ESTILO.BORDE,2)
	# Estrellas huecas de ocho vértices, ubicadas dentro del vacío de cada esquina.
	for c in [Vector2(9,7),Vector2(size.x-9,7),Vector2(size.x-9,size.y-8),Vector2(9,size.y-8)]:
		var estrella:=PackedVector2Array()
		for punto in [Vector2(0,-5),Vector2(1.35,-1.35),Vector2(5,0),Vector2(1.35,1.35),Vector2(0,5),Vector2(-1.35,1.35),Vector2(-5,0),Vector2(-1.35,-1.35)]:estrella.append(c+punto)
		TRAZO.linea(self,estrella,ESTILO.BORDE,1.2)
