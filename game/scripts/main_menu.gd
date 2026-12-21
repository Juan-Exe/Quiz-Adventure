extends Control

const Progreso := preload("res://scripts/checkpoint_cuenta.gd")
const Resultados := preload("res://scripts/resultados_perfil.gd")
const Guardado := preload("res://scripts/guardado_checkpoint.gd")
@export var ruta_guardado: String = Guardado.RUTA
@export var base_url: String = "http://127.0.0.1:8000"
var _abriendo := false

@onready var caja := $CenterContainer/VBoxContainer
@onready var acceso := $CenterContainer/VBoxContainer/Acceso
static var ruta_invitado := ""

func _ready() -> void:
	acceso.cambio.connect(_actualizar_menu)
	acceso.get_node("Perfil").pressed.connect(_abrir_perfil)
	caja.get_node("Ranking").pressed.connect(_abrir_perfil.bind(true))
	caja.resized.connect(_ajustar_panel)
	_ajustar_panel.call_deferred()
	$ConfirmarNueva.confirmed.connect(_nueva_partida)
	$CenterContainer/VBoxContainer/BotonContinuar.pressed.connect(_continuar)
	_actualizar_menu()

func _abrir_perfil(ranking := false) -> void:
	if acceso.token.is_empty() or not acceso.pendiente.is_empty() or not $CenterContainer.visible:
		return
	$CenterContainer.hide()
	$Panel.hide()
	var perfil = preload("res://scripts/ranking.gd").new() if ranking else preload("res://scripts/perfil.gd").new()
	perfil.name = "Ranking" if ranking else "Perfil"
	perfil.cerrar.connect(func():
		perfil.queue_free()
		$CenterContainer.show()
		$Panel.show()
		acceso._pedir("sesion")
	)
	add_child(perfil)

func _ajustar_panel() -> void:
	var mitad := maxf(300.0, caja.size.y * 0.5 + 70.0)
	$Panel.offset_top = -mitad
	$Panel.offset_bottom = mitad

func _actualizar_menu() -> void:
	var formulario: bool = acceso.get_node("Correo").visible
	var ocupado: bool = acceso.pendiente != ""
	caja.get_node("BotonJugar").visible = not formulario and not acceso.token.is_empty()
	caja.get_node("BotonJugar").disabled = ocupado
	caja.get_node("Ranking").visible = not formulario and not acceso.token.is_empty()
	caja.get_node("Ranking").disabled = ocupado
	caja.get_node("BotonContinuar").disabled = ocupado
	caja.get_node("BotonSalir").visible = not formulario
	if formulario:
		caja.get_node("Estado").hide()
		caja.get_node("BotonContinuar").hide()
		return
	if acceso.token.is_empty():
		if ruta_invitado != "":
			ruta_guardado = ruta_invitado
			ruta_invitado = ""
	else:
		if ruta_invitado == "":
			ruta_invitado = ruta_guardado
		ruta_guardado = ruta_invitado + ".estudiante_" + str(acceso.estudiante.id)
	_refrescar_guardado()

func _refrescar_guardado() -> void:
	var datos := _datos_activos()
	caja.get_node("BotonContinuar").visible = not datos.is_empty()
	var aviso: Label = caja.get_node("Estado")
	aviso.text = Progreso.error
	if acceso.token.is_empty():
		aviso.text = "Inicia sesión para jugar."
	elif not datos.is_empty():
		aviso.text = "Continuar retoma el último checkpoint guardado."
	elif not Progreso.disponible and acceso.pendiente.is_empty() and aviso.text.is_empty():
		aviso.text = "Progreso sin verificar. Pulsa Jugar para reintentar."
	aviso.visible = not aviso.text.is_empty()

func _datos_activos() -> Dictionary:
	if acceso.token.is_empty():
		return {}
	if not Progreso.disponible or Progreso.datos.is_empty():
		return {}
	var pendiente := Resultados.carpeta() + str(Progreso.datos.sesion) + ".json"
	if FileAccess.file_exists(pendiente):
		return {}
	return Progreso.datos

func _on_jugar_pressed() -> void:
	if not await _verificar_cuenta():
		return
	if not _datos_activos().is_empty():
		$ConfirmarNueva.popup_centered()
	else:
		_nueva_partida()

func _verificar_cuenta() -> bool:
	if _abriendo or acceso.token.is_empty() or acceso.pendiente != "":
		return false
	_abriendo = true
	acceso._consultar_progreso()
	while acceso.pendiente != "":
		await get_tree().process_frame
	_abriendo = false
	return not acceso.token.is_empty() and Progreso.disponible

func _nueva_partida() -> void:
	if _abriendo or acceso.token.is_empty() or not Progreso.disponible or acceso.pendiente != "":
		return
	if not Progreso.datos.is_empty():
		_abriendo = true
		acceso._bloquear("descarte")
		var ok := false
		if _datos_activos().is_empty():
			await Resultados.sincronizar(self)
			ok = not FileAccess.file_exists(Resultados.carpeta() + str(Progreso.datos.sesion) + ".json")
			Progreso.error = "Hay un resultado pendiente. Reintenta desde Mi perfil."
		else:
			ok = await Progreso.enviar(self, base_url, acceso.token, Progreso.datos.sesion, {})
		_abriendo = false
		acceso._bloquear("")
		if not ok:
			caja.get_node("Estado").text = Progreso.error
			caja.get_node("Estado").show()
			return
	Progreso.limpiar()
	_abrir_combate(false)

func _continuar() -> void:
	var partida := str(_datos_activos().get("sesion", ""))
	if partida.is_empty() or not await _verificar_cuenta():
		return
	if _datos_activos().get("sesion") == partida:
		_abrir_combate(true)

func _abrir_combate(recuperar: bool) -> void:
	if _abriendo or acceso.token.is_empty() or acceso.origen != base_url:
		return
	_abriendo = true
	var combate := preload("res://scenes/combate.tscn").instantiate()
	combate.ruta_guardado = ruta_guardado
	combate.base_url = base_url
	combate.recuperar_checkpoint = recuperar
	get_tree().root.add_child(combate)
	get_tree().current_scene = combate
	queue_free()


func _on_salir_pressed() -> void:
	get_tree().quit()
