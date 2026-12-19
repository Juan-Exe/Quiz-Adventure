@tool
extends Button
## Mantiene las opciones completas dentro de la celda, incluso al redimensionar.

func _ready() -> void:
	resized.connect(ajustar_texto)
	ajustar_texto.call_deferred()


func ajustar_texto() -> void:
	var fuente := get_theme_font("font")
	var estilo := get_theme_stylebox("normal")
	var ancho := maxf(size.x - estilo.get_minimum_size().x - 24.0, 1.0)
	var alto := maxf(size.y - estilo.get_minimum_size().y - 12.0, 1.0)
	for tamano in range(32, 15, -1):
		var medida := fuente.get_multiline_string_size(
			text, HORIZONTAL_ALIGNMENT_CENTER, ancho, tamano, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		)
		if medida.y <= alto or tamano == 16:
			add_theme_font_size_override("font_size", tamano)
			break
