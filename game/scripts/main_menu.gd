extends Control

const Guardado := preload("res://scripts/guardado_checkpoint.gd")
@export var ruta_guardado: String = Guardado.RUTA
@export var base_url: String = "http://127.0.0.1:8000"
var _abriendo := false

func _ready() -> void:
	$ConfirmarNueva.confirmed.connect(_nueva_partida)
	$CenterContainer/VBoxContainer/BotonContinuar.pressed.connect(_continuar)
	_refrescar_guardado()

func _refrescar_guardado() -> void:
	var guardado := Guardado.new(ruta_guardado)
	var datos := guardado.cargar()
	$CenterContainer/VBoxContainer/BotonContinuar.visible = not datos.is_empty()
	var aviso: Label = $CenterContainer/VBoxContainer/Estado
	aviso.text = "Continuar retoma el último checkpoint guardado." if not datos.is_empty() else guardado.error
	aviso.visible = not aviso.text.is_empty()

func _on_jugar_pressed() -> void:
	if not Guardado.new(ruta_guardado).cargar().is_empty():
		$ConfirmarNueva.popup_centered()
	else:
		_nueva_partida()

func _nueva_partida() -> void:
	if _abriendo:
		return
	var guardado := Guardado.new(ruta_guardado)
	if not guardado.descartar():
		$CenterContainer/VBoxContainer/Estado.text = guardado.error
		$CenterContainer/VBoxContainer/Estado.show()
		return
	_abrir_combate(false)

func _continuar() -> void:
	if Guardado.new(ruta_guardado).cargar().is_empty():
		_refrescar_guardado()
		return
	_abrir_combate(true)

func _abrir_combate(recuperar: bool) -> void:
	if _abriendo:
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
