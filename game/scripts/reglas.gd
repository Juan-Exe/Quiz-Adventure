extends Node
## Parametrizacion del juego segun "Reglas Quiz adventure.xlsx".
##
## Todos los valores de balanceo viven aqui y no dispersos en la escena,
## porque el documento de configuracion los define como parametros
## ajustables. Master se calcula multiplicando los valores de Dificil
## por MULTIPLICADOR_MASTER, tal como lo especifica la hoja de reglas.

const MULTIPLICADOR_MASTER := 2.0

const PREGUNTAS_POR_BLOQUE := 5
const CORAZONES_INICIALES := 3.0

const LIMITE_TIEMPO := 150.0
## Acierto hasta 75 s inclusive: base +1. Después: base -1,5.
const UMBRAL_PENALIZACION := 0.5
const PENALIZACION_LENTITUD := 1.5

const BONUS_RAPIDA := 1
const BONUS_BLOQUE_SIN_ERRORES := 5
const BONUS_PARTIDA_PERFECTA := 20

const ORDEN_DIFICULTADES := ["facil", "intermedio", "dificil", "master"]

# El xlsx nombra la segunda dificultad "Media"; el backend la almacena
# como "intermedio". Se mantiene la clave del backend y se traduce solo
# al mostrarla en pantalla.
const ETIQUETAS := {
	"facil": "FACIL",
	"intermedio": "MEDIA",
	"dificil": "DIFICIL",
	"master": "MASTER",
}

const PUNTOS_ACIERTO := {"facil": 3, "intermedio": 5, "dificil": 8}
const PUNTOS_FALLO := {"facil": 1, "intermedio": 2, "dificil": 3}
## Cada corazon tiene tres cuadrados, segun los disenos originales
## y la indicacion del autor. El dano consume piezas completas.
const UNIDADES_POR_CORAZON := 3
const DANO_UNIDADES := {"facil": 1, "intermedio": 2, "dificil": 3}


func puntos_acierto(dificultad: String) -> int:
	if dificultad == "master":
		return int(PUNTOS_ACIERTO["dificil"] * MULTIPLICADOR_MASTER)
	return PUNTOS_ACIERTO.get(dificultad, 0)


func puntos_fallo(dificultad: String) -> int:
	if dificultad == "master":
		return int(PUNTOS_FALLO["dificil"] * MULTIPLICADOR_MASTER)
	return PUNTOS_FALLO.get(dificultad, 0)


func dano_fallo(dificultad: String) -> float:
	return float(dano_unidades(dificultad)) / UNIDADES_POR_CORAZON


## Facil pierde un cuadrado, Media dos, Dificil tres y Master seis.
func dano_unidades(dificultad: String) -> int:
	if dificultad == "master":
		return int(DANO_UNIDADES["dificil"] * MULTIPLICADOR_MASTER)
	return DANO_UNIDADES.get(dificultad, 0)


func unidades_iniciales() -> int:
	return roundi(CORAZONES_INICIALES * UNIDADES_POR_CORAZON)


func umbral_segundos() -> float:
	return LIMITE_TIEMPO * UMBRAL_PENALIZACION


func etiqueta(dificultad: String) -> String:
	return ETIQUETAS.get(dificultad, dificultad.to_upper())
