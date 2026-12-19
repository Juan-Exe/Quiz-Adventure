extends SceneTree
## Regresión sobre los colores reales del fondo y su recorte al redimensionar.
var comprobaciones:=0
var fallos:=0

func _initialize() -> void:
	call_deferred("probar")

func verificar(nombre: String, condicion: bool) -> void:
	comprobaciones+=1
	if not condicion:
		fallos+=1
		push_error(nombre)

func probar() -> void:
	var fondo:=TextureRect.new()
	fondo.texture=load("res://assets/fondos/fondo_combate.png")
	fondo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	root.add_child(fondo)
	var ambiente: Control=load("res://scenes/ambiente_combate.tscn").instantiate()
	fondo.add_child(ambiente)
	ambiente.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for tamano in [Vector2(1280,720),Vector2(1920,1080),Vector2(2560,1080)]:
		fondo.size=tamano
		ambiente.size=tamano
		await process_frame
		await process_frame
		ambiente._actualizar_terreno()
		var textura:=Vector2(fondo.texture.get_size())
		var escala:=maxf(tamano.x/textura.x,tamano.y/textura.y)
		var recorte: Vector2=(textura*escala-tamano)*0.5
		# Puntos interiores medidos en el PNG original: verde principal,
		# zona clara amarillenta y camino beige, respectivamente.
		for caso in [[Vector2(660,1300),true],[Vector2(400,1300),false],[Vector2(820,1420),false]]:
			verificar("Clasificacion real del terreno en %s, punto %s"%[tamano,caso[0]],ambiente._es_verde(caso[0]*escala-recorte)==caso[1])
		verificar("Cantidad de matas sobre verde en %s"%tamano,ambiente._matas.size()==ambiente.cantidad_matas)
		var todas_verdes:=true
		for mata in ambiente._matas:
			todas_verdes=todas_verdes and ambiente._zona_verde(mata.posicion*tamano,mata.alto*tamano.y/1080.0,19.0*tamano.y/1080.0)
		verificar("Las matas conservan margen frente a caminos en %s"%tamano,todas_verdes)
	for perfil in [["facil",10,0.45],["intermedio",16,0.65],["dificil",22,0.90],["master",26,1.0]]:
		ambiente.establecer_dificultad(perfil[0])
		verificar("Cantidad de hojas de "+perfil[0],ambiente._hojas.size()==perfil[1])
		verificar("Viento de "+perfil[0],is_equal_approx(ambiente.viento,perfil[2]))
		var franjas: Array[int]=[]
		for hoja in ambiente._hojas:
			var y: float=ambiente._posicion_hoja(hoja,0.5).y/ambiente.size.y
			var franja:=clampi(int(y*4),0,3)
			if not franjas.has(franja):
				franjas.append(franja)
		verificar("Hojas repartidas arriba y abajo en "+perfil[0],franjas.size()==4)
		var muestra: Dictionary=ambiente._hojas[0]
		verificar("Recorrido de lado a lado en "+perfil[0],ambiente._posicion_hoja(muestra,0.10).x<ambiente.size.x*0.03 and ambiente._posicion_hoja(muestra,0.90).x>ambiente.size.x*0.97)
	# Recuperar una dificultad anterior vuelve a aplicar su ambiente.
	ambiente.establecer_dificultad("intermedio")
	verificar("Recuperar Media restaura hojas y viento",ambiente._hojas.size()==16 and is_equal_approx(ambiente.viento,0.65))
	var fase_antes: float=ambiente._deriva_hojas
	ambiente.establecer_dificultad("dificil")
	verificar("Cambiar viento no teletransporta las hojas",ambiente._deriva_hojas==fase_antes)
	print("TERRENO_AMBIENTE_COMPROBACIONES=%d FALLOS=%d"%[comprobaciones,fallos])
	quit(0 if fallos==0 else 1)
