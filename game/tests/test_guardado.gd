extends SceneTree
const Guardado := preload("res://scripts/guardado_checkpoint.gd")
const Puntuacion := preload("res://scripts/puntuacion_partida.gd")
const RUTA := "user://test_guardado_aislado.json"
var total := 0
var errores := 0

func revisar(nombre: String, valor: bool) -> void:
	total += 1
	if not valor:
		errores += 1
		push_error(nombre)

func datos(cantidad: int = 1) -> Dictionary:
	var economia := Puntuacion.new()
	var bloques := ["facil", "intermedio", "dificil"].slice(0, cantidad)
	var resultados: Array[bool] = []
	for i in cantidad * 5:
		resultados.append(true)
		economia.acreditar("respuesta:%d" % (i + 1), [4, 6, 9][i / 5], "acierto")
		if i % 5 == 4:
			economia.acreditar("bono_bloque:%s" % bloques[i / 5], 5, "bloque_sin_fallos")
	return {"sesion": "a".repeat(32), "bloques": bloques, "dificultad": bloques.back(),
		"vida": 9, "aciertos_bloque": 5, "fallos_bloque": 0, "fallos": 0, "lentas": 0,
		"respondidas": cantidad * 5, "resultados": resultados, "usadas": {"facil|prueba": [1,2,3,4,5]},
		"economia": economia.exportar()}

func limpiar() -> void:
	for sufijo in ["", ".bak", ".tmp", ".bak.tmp", ".cerrada", ".cerrada.tmp"]:
		if FileAccess.file_exists(RUTA + sufijo):
			DirAccess.remove_absolute(RUTA + sufijo)

func _initialize() -> void:
	var guardado := Guardado.new(RUTA)
	# Dos invocaciones separadas permiten probar un cierre real del proceso.
	var argumentos := OS.get_cmdline_user_args()
	if "preparar" in argumentos:
		limpiar()
		quit(0 if guardado.guardar(datos(2)) else 1)
		return
	if "recuperar" in argumentos:
		var recuperado := guardado.cargar()
		revisar("Otro proceso restaura checkpoint 2",recuperado.get("respondidas") == 10)
		var economia := Puntuacion.new()
		revisar("Otro proceso restaura los dos contadores",economia.restaurar(recuperado.get("economia")) and economia.puntaje == 60 and economia.saldo_compra == 60)
		limpiar()
		print("REAPERTURA_COMPROBACIONES=%d FALLOS=%d" % [total, errores])
		quit(0 if errores == 0 else 1)
		return
	limpiar()
	revisar("Ausencia no se trata como checkpoint",guardado.cargar().is_empty() and guardado.error.is_empty())
	var d: Dictionary = JSON.parse_string(JSON.stringify(datos()))
	revisar("Checkpoint completo válido",Guardado.validar(d))
	for cambio in [{"vida":0}, {"vida":1.5}, {"vida":true}, {"respondidas":4}, {"bloques":["dificil"]}, {"fallos":1}, {"lentas":6}, {"economia":[]}, {"resultados":[true]}, {"usadas":{"x":[-1]}}, {"sesion":""}]:
		var invalido := d.duplicate(true)
		invalido.merge(cambio,true)
		revisar("Estado inválido rechazado " + str(cambio.keys()),not Guardado.validar(invalido))
	revisar("Guarda y verifica lectura",guardado.guardar(d) and guardado.cargar() == d)
	revisar("Sin temporal tras confirmar",not FileAccess.file_exists(RUTA + ".tmp"))
	revisar("Segundo checkpoint confirmado",guardado.guardar(datos(2)) and guardado.cargar().respondidas == 10)
	revisar("Conserva backup anterior válido",guardado._leer(RUTA + ".bak") == d)
	guardado._escribir(RUTA,"archivo truncado")
	revisar("Archivo dañado recupera copia previa",guardado.cargar() == d)
	revisar("Rechazar estado no sustituye copia válida",not guardado.guardar({}) and guardado.cargar() == d)
	guardado._escribir(RUTA + ".bak","archivo truncado")
	revisar("Dos copias dañadas no crean partida",guardado.cargar().is_empty() and not guardado.error.is_empty())
	guardado._escribir(RUTA,JSON.stringify({"version":999,"contenido":JSON.stringify(d),"sha256":JSON.stringify(d).sha256_text()}))
	revisar("Versión incompatible no se restaura",guardado.cargar().is_empty())
	limpiar()
	guardado.guardar(d)
	guardado.guardar(datos(2))
	revisar("Derrota invalida principal y backup",guardado.descartar() and guardado.cargar().is_empty())
	# Incluso una copia reaparecida queda bloqueada por el cierre confirmado.
	guardado._escribir(RUTA + ".bak",JSON.stringify({"version":1,"contenido":JSON.stringify(d),"sha256":JSON.stringify(d).sha256_text()}))
	revisar("Marcador impide resucitar partida terminada",guardado.cargar().is_empty())
	revisar("Nueva aventura habilita su propio checkpoint",guardado.guardar(d) and guardado.cargar() == d)
	var fallo := Guardado.new("user://carpeta_que_no_existe_" + str(Time.get_ticks_usec()) + "/checkpoint.json")
	revisar("Fallo de escritura explícito",not fallo.guardar(d) and not fallo.error.is_empty())
	var economia := Puntuacion.new()
	economia.acreditar("previo",3,"prueba")
	var corrupta: Array = d.economia.duplicate(true)
	corrupta[0].saldo_monedas = 999
	revisar("Economía inválida no altera estado actual",not economia.restaurar(corrupta) and economia.puntaje == 3 and economia.saldo_compra == 3)
	revisar("Restaura economía válida",economia.restaurar(d.economia) and economia.puntaje == 25 and economia.saldo_compra == 25)
	revisar("IDs restaurados impiden repetir bono",not economia.acreditar("bono_bloque:facil",5,"bono"))
	limpiar()
	print("GUARDADO_COMPROBACIONES=%d FALLOS=%d" % [total, errores])
	quit(0 if errores == 0 else 1)
