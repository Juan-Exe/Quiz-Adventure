@tool
extends Control
## Capa independiente: la máscara de suelo no debe afectar a las hojas.

func _draw() -> void:
	var ambiente:=get_parent()
	if ambiente and ambiente.has_method("_dibujar_hierba"):
		ambiente._dibujar_hierba(self)
