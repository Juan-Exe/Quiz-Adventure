extends "res://tests/test_tienda.gd"
## Selección y demostración sobre el combate real, con guardado propio.

func crear() -> void:
	await super.crear()
	g.base_url="http://127.0.0.1:1"
	g.ruta_guardado="user://test_redisenio_tienda.json"
	g.Guardado.new(g.ruta_guardado).descartar()

func probar() -> void:
	await nuevo(2)
	var vista: Control=g.vista_tienda
	revisar("La tienda mantiene solo el saldo del HUD de combate",not g.indicador_corazones.visible and not g.indicador_progreso.visible and g.saldo_label.is_visible_in_tree())
	var antes: String=JSON.stringify(g._datos_checkpoint())
	for objeto in Tienda.CATALOGO:
		vista.tarjetas[objeto.id].tarjeta.pressed.emit()
		revisar("Seleccion actualiza ficha y ejemplo: "+objeto.id,vista.seleccionado==objeto.id and vista._nombre.text==objeto.nombre and vista.previsualizacion.comodin==objeto.id)
		revisar("Solo se muestra la compra seleccionada: "+objeto.id,vista.tarjetas.keys().all(func(id):return vista.tarjetas[id].boton.visible==(id==objeto.id)))
		revisar("Precio entero y descripcion detallada: "+objeto.id,vista._precio.text==str(objeto.precio) and vista._descripcion.text.length()>objeto.descripcion.length())
		vista.previsualizacion._process(2.0)
		var demo: Control=vista.previsualizacion
		var efecto:=false
		match objeto.id:
			"mitad":efecto=is_zero_approx(demo._opciones[1].modulate.a) and is_equal_approx(demo._opciones[0].modulate.a,1.0) and not demo._vida.visible
			"congelar":efecto=demo._reloj.text=="01:16" and not demo._vida.visible
			"corazon":efecto=demo._vida.visible and demo._vida.cuadros==9 and not demo._panel_pregunta.visible
			"escudo":efecto=demo._vida.cuadros==9 and demo._marcos[1]._resultado<0
			"doble":efecto=demo._marcos[0]._resultado>0 and not demo._vida.visible
			"cambiar":efecto=demo._pregunta.text.contains("6 + 6") and demo._reloj.text=="01:18"
			"tutor":efecto=demo._pista.visible and demo._reloj.text=="01:18" and not demo._vida.visible
		revisar("La demostracion muestra el efecto correcto: "+objeto.id,efecto)
		vista.tarjetas[objeto.id].tarjeta.pressed.emit()
		revisar("El ejemplo puede reiniciarse: "+objeto.id,is_zero_approx(vista.previsualizacion.segundos))
	var vida_animada:=preload("res://scripts/hud/corazones.gd").new()
	root.add_child(vida_animada)
	vida_animada.configurar(3,6)
	vida_animada.actualizar(9)
	revisar("Recuperar vida se confirma inmediatamente e inicia la animacion",vida_animada.cuadros==9 and vida_animada._recuperaciones.has(2))
	var limite_recuperacion:=Time.get_ticks_msec()+2000
	while not vida_animada._recuperaciones.is_empty() and Time.get_ticks_msec()<limite_recuperacion:
		await process_frame
	revisar("La animacion termina sin repetir la recuperacion",vida_animada.cuadros==9 and vida_animada._recuperaciones.is_empty())
	vida_animada.configurar(3,6)
	vida_animada.actualizar(9)
	vida_animada.configurar(3,6)
	await create_timer(0.7).timeout
	revisar("Recuperar checkpoint o reiniciar ejemplo cancela la animacion anterior",vida_animada.cuadros==6 and vida_animada._recuperaciones.is_empty())
	vida_animada.queue_free()
	revisar("Seleccion y animaciones no compran ni cambian el checkpoint",JSON.stringify(g._datos_checkpoint())==antes and not g.cronometro_activo and g._checkpoint_activo)
	vista.tarjetas.cambiar.tarjeta.pressed.emit()
	revisar("No se ofrece Cambiar pregunta antes de su desbloqueo",not vista.tarjetas.cambiar.tarjeta.visible)
	revisar("Se puede explicar un articulo bloqueado sin comprarlo",vista.seleccionado=="cambiar" and vista.tarjetas.cambiar.boton.disabled and g.tienda.inventario.cambiar.comprados==0)
	vista.tarjetas.escudo.tarjeta.pressed.emit()
	var saldo: int=g.saldo_compra
	vista.tarjetas.escudo.boton.pressed.emit()
	vista.tarjetas.escudo.boton.pressed.emit()
	revisar("La compra de la ficha confirma un unico cobro",g.saldo_compra==saldo-6 and g.tienda.inventario.escudo.disponibles==1 and g._guardado_listo)
	revisar("La ficha refresca su limite despues de comprar",vista._cantidad.text.begins_with("1 / 1") and vista.tarjetas.escudo.boton.disabled)
	revisar("Crimson Pro es la tipografia activa",g.theme.default_font.get_font_name().contains("Crimson"))
	for checkpoint in [1,2,3]:
		vista.previsualizacion.configurar("doble",checkpoint)
		revisar("La base del ejemplo respeta el nivel siguiente: "+str(checkpoint),vista.previsualizacion.puntos_base==[5,8,16][checkpoint-1])
	await process_frame
	await process_frame
	for objeto in Tienda.CATALOGO:
		vista._seleccionar(objeto.id)
		await process_frame
		revisar("La descripcion cabe sin recortes: "+objeto.id,vista._descripcion.get_content_height()<=vista._descripcion.size.y)
		var tarjeta: Control=vista.tarjetas[objeto.id].tarjeta
		var cabe:=true
		for hijo in tarjeta.get_children():
			if hijo is Label:
				var adentro:=Rect2(Vector2.ZERO,tarjeta.size).encloses(Rect2(hijo.position,hijo.size))
				cabe=cabe and adentro
		revisar("Textos y contador dentro del marco: "+objeto.id,cabe)
	vista.actualizar(g.tienda,3,g.saldo_compra,g.unidades_vida,false,true)
	revisar("Cambiar pregunta aparece al desbloquearse",vista.tarjetas.cambiar.tarjeta.visible and not vista.tarjetas.cambiar.boton.disabled)
	vista.actualizar(g.tienda,2,g.saldo_compra,g.unidades_vida,false,true)
	revisar("Volver al checkpoint anterior oculta de nuevo el articulo bloqueado",not vista.tarjetas.cambiar.tarjeta.visible and vista.seleccionado!="cambiar")
	vista._seleccionar("escudo")
	var bloque: Control=vista._bloque_ficha
	var alto_ficha: float=bloque.get_parent().size.y
	revisar("La ficha tiene igual margen superior e inferior",is_equal_approx(bloque.position.y,alto_ficha-bloque.position.y-bloque.size.y))
	revisar("Icono y compra comparten el eje horizontal",is_equal_approx(vista._icono.get_parent().get_global_rect().get_center().x,vista._compras.get_global_rect().get_center().x))
	var demo_ajuste: Control=vista.previsualizacion
	var medida_previa: Vector2=demo_ajuste.size
	demo_ajuste.configurar("doble",2)
	demo_ajuste._process(2.0)
	for medida in [Vector2(280,280),Vector2(354,350),Vector2(500,500)]:
		demo_ajuste.size=medida
		demo_ajuste._ajustar()
		await process_frame
		var limite: Rect2=demo_ajuste.get_global_rect()
		var completo: bool=limite.encloses(demo_ajuste._panel_pregunta.get_global_rect()) and demo_ajuste._opciones.all(func(b):return limite.encloses(b.get_global_rect()))
		revisar("Previsualizacion completa y sin escalado desigual: "+str(medida),completo and is_equal_approx(demo_ajuste._lienzo.scale.x,demo_ajuste._lienzo.scale.y))
	demo_ajuste.size=medida_previa
	demo_ajuste._ajustar()
	var ventana: Rect2=g.get_node("Checkpoint/Ventana").get_global_rect()
	revisar("La ficha de compra cabe dentro de la ventana",ventana.encloses(vista.tarjetas.escudo.boton.get_global_rect()))
	revisar("Vista previa y compra estan a la izquierda del catalogo",vista.previsualizacion.get_global_rect().end.x<vista.tarjetas.mitad.tarjeta.get_global_rect().position.x)
	g._continuar_checkpoint()
	revisar("Continuar restaura la vida y el progreso del combate",g.indicador_corazones.visible and g.indicador_progreso.visible)
	g.queue_free()
	await process_frame
	print("REDISENIO_TIENDA_COMPROBACIONES=%d FALLOS=%d"%[total,errores])
	quit(0 if errores==0 else 1)

