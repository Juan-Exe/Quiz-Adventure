extends RefCounted
## Controles nativos compartidos por resultados y tutor.
const PANEL=preload("res://scripts/hud/marco_panel_tienda.gd")
const TRAZO=preload("res://scripts/hud/trazos_tienda.gd")
const TINTA=Color("313c3d")
const PAPEL=Color("e1f2f5")
var capa: Control
func _init(padre: Control) -> void:
	capa=padre

class ControlDialogo extends Button:
	var cerrar=false
	var realce=0.0
	var tiempo=0.0
	func _ready() -> void:
		mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		for estado in ["normal","hover","pressed","focus"]:
			add_theme_stylebox_override(estado,StyleBoxEmpty.new())
	func _process(delta: float) -> void:
		realce=move_toward(realce,1.0 if is_hovered() or has_focus() else 0.0,delta/0.18)
		tiempo+=delta
		queue_redraw()
	func _draw() -> void:
		var centro=size*0.5
		var tinta=Color("a8c0c5").lightened(realce*0.08)
		if cerrar:
			for signo in [-1,1]:
				TRAZO.linea(self,PackedVector2Array([centro+Vector2(-8,-8*signo),centro+Vector2(8,8*signo)]),tinta,2.5,false)
		else:
			centro.y+=sin(tiempo*3.0)*1.2
			draw_colored_polygon(PackedVector2Array([centro+Vector2(-10,-5),centro+Vector2(10,-5),centro+Vector2(0,7)]),tinta)
		if has_focus():draw_arc(centro,21,0,TAU,48,Color(tinta,0.5),1,true)

class Detalle extends Control:
	var tipo="linea"
	var color=Color("394747")
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if tipo=="dialogo":
			# Cuerpo regular con chaflanes iguales; solo la cola sobresale.
			var puntos=PackedVector2Array([Vector2(14,0),Vector2(size.x-14,0),Vector2(size.x,14),Vector2(size.x,size.y-14),Vector2(size.x-14,size.y),Vector2(14,size.y),Vector2(0,size.y-14),Vector2(0,98),Vector2(-38,38),Vector2(0,62),Vector2(0,14)])
			draw_colored_polygon(puntos,Color("44616b"))
			TRAZO.linea(self,puntos,Color("313c3d"),4.5)
			for dentro in Geometry2D.offset_polygon(puntos,-8.0,Geometry2D.JOIN_MITER):
				TRAZO.linea(self,dentro,Color("394747"),1.5)
		elif tipo=="nombre":
			var puntos=PackedVector2Array([Vector2(0,8),Vector2(size.x-18,0),Vector2(size.x,size.y-10),Vector2(12,size.y)])
			draw_colored_polygon(puntos,Color("313c3d"))
			TRAZO.linea(self,puntos,Color("a8c0c5"),1.5)
		elif tipo=="linea":
			TRAZO.linea(self,PackedVector2Array([Vector2(0,size.y/2),Vector2(size.x,size.y/2)]),color,1.4,false)
			var c=Vector2(size.x/2,size.y/2)
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,-5),c+Vector2(5,0),c+Vector2(0,5),c-Vector2(5,0)]),color)
		elif tipo=="separador":
			TRAZO.linea(self,PackedVector2Array([Vector2.ZERO,Vector2(size.x,0)]),color,1.0,false)
		elif tipo=="sello":
			draw_arc(size/2,70,0,TAU,96,color,2,true)
			draw_arc(size/2,62,0,TAU,96,color,1,true)
			for i in 4:
				var c=size/2+Vector2.from_angle(i*PI/2)*78
				draw_colored_polygon(PackedVector2Array([c+Vector2(0,-4),c+Vector2(4,0),c+Vector2(0,4),c-Vector2(4,0)]),color)

func rect(n: Control,r: Rect2,padre: Control=null) -> Control:
	(padre if padre else capa).add_child(n)
	n.position=r.position
	n.size=r.size
	# Label recalcula su mínimo al heredar la fuente; aplicar la caja final
	# después evita conservar la altura calculada cuando aún tenía ancho cero.
	if n is Label:
		n.set_deferred("size",r.size)
		# La vista puede prepararse oculta durante la celebración. Godot vuelve
		# a calcular la altura mínima al mostrarla: restaurar entonces su caja.
		n.minimum_size_changed.connect(func():n.set_deferred("size",r.size))
		n.visibility_changed.connect(func():
			if n.is_visible_in_tree():n.set_deferred("size",r.size)
		)
	return n

func texto(s: String,r: Rect2,t: int=28,c: Color=PAPEL,negrita=false,alineacion: int=0,padre: Control=null) -> Label:
	var n=Label.new()
	n.text=s
	n.add_theme_font_size_override("font_size",t)
	n.add_theme_color_override("font_color",c)
	if negrita:n.add_theme_font_override("font",capa.get_theme_font("font","Button"))
	n.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	n.horizontal_alignment=alineacion
	n.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect(n,r,padre)
	return n

func imagen(tex: Texture2D,r: Rect2,padre: Control=null) -> TextureRect:
	var n=TextureRect.new()
	n.texture=tex
	n.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	n.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect(n,r,padre)
	return n

func panel(r: Rect2,padre: Control=null) -> Control:
	var n=Control.new()
	rect(n,r,padre)
	var marco=PANEL.new()
	n.add_child(marco)
	return n

func detalle(r: Rect2,tipo="linea",color: Color=TINTA,padre: Control=null) -> void:
	var n=Detalle.new()
	n.tipo=tipo
	n.color=color
	rect(n,r,padre)

func boton(s: String,r: Rect2,accion: Callable,padre: Control=null) -> Button:
	var b=Button.new()
	b.text=s
	b.add_theme_font_size_override("font_size",27)
	b.add_theme_color_override("font_color",TINTA)
	b.add_theme_color_override("font_hover_color",TINTA)
	b.add_theme_color_override("font_focus_color",TINTA)
	for estado in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(estado,StyleBoxEmpty.new())
	rect(b,r,padre)
	var borde=PANEL.new()
	borde.variante=1
	b.add_child(borde)
	borde.show_behind_parent=true
	b.pressed.connect(accion)
	return b


