extends "res://scripts/combate.gd"

var solicitudes := 0
var ataques_heroe := 0
var ataques_enemigo := 0

func _ready() -> void:
	pass

func pedir_pregunta() -> void:
	solicitudes += 1

func _secuencia_ataque_heroe() -> void:
	ataques_heroe += 1
	await get_tree().process_frame

func _secuencia_ataque_enemigo() -> void:
	ataques_enemigo += 1
	await get_tree().process_frame
