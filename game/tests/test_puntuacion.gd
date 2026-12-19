extends SceneTree

const Puntuacion := preload("res://scripts/puntuacion_partida.gd")
var total := 0
var fallos := 0

func revisar(nombre: String, valor: bool) -> void:
	total += 1
	if not valor:
		fallos += 1
		push_error(nombre)

func _initialize() -> void:
	var p := Puntuacion.new()
	revisar("Partida nueva a cero",p.puntaje==0 and p.saldo_compra==0 and p.movimientos.is_empty())
	revisar("Acredita Facil perfecto",p.acreditar("bloque_facil",25,"prueba"))
	revisar("Ambos contadores reciben la recompensa",p.puntaje==25 and p.saldo_compra==25)
	revisar("Gasta cuatro",p.gastar("compra_1",4,"50/50"))
	revisar("Gasto solo reduce saldo",p.puntaje==25 and p.saldo_compra==21)
	revisar("Gasto duplicado se rechaza",not p.gastar("compra_1",4,"50/50") and p.saldo_compra==21)
	revisar("Premio duplicado se rechaza",not p.acreditar("bloque_facil",25,"prueba") and p.puntaje==25)
	revisar("Saldo insuficiente se rechaza",not p.gastar("compra_2",100,"prueba") and p.saldo_compra==21)
	revisar("Penaliza dos contadores",p.penalizar("fallo_1",2,"fallo") and p.puntaje==23 and p.saldo_compra==19)
	revisar("Penalizacion duplicada se rechaza",not p.penalizar("fallo_1",2,"fallo") and p.puntaje==23)
	p.acreditar("abono",90,"prueba")
	revisar("Un gasto rechazado puede reintentarse",p.gastar("compra_2",100,"prueba") and p.puntaje==113 and p.saldo_compra==9)
	p.gastar("compra_3",8,"prueba")
	p.penalizar("fallo_2",2,"fallo")
	revisar("Suelo independiente por contador",p.puntaje==111 and p.saldo_compra==0)
	var copia := p.movimientos
	copia[0]["puntos_medios"]=-100
	copia.clear()
	revisar("La copia de movimientos no altera la economia",p.movimientos.size()==7 and p.movimientos[0]["puntos_medios"]==50)
	var finito := Puntuacion.new()
	for importe in [-2.0,0.0,0.25,0.75,NAN,INF]:
		revisar("Rechaza premio invalido "+str(importe),not finito.acreditar("premio",importe,"prueba"))
		revisar("Rechaza gasto invalido "+str(importe),not finito.gastar("gasto",importe,"prueba"))
		revisar("Rechaza penalizacion invalida "+str(importe),not finito.penalizar("fallo",importe,"prueba"))
	revisar("Errores no dejan movimientos",finito.movimientos.is_empty())
	revisar("ID vacio rechazado",not finito.acreditar("  ",1,"prueba"))
	for i in 200:
		finito.acreditar("acierto:%d"%i,1.5,"lento")
	revisar("Puntos exactos y recompensas de monedas enteras",finito.puntaje==300.0 and finito.saldo_compra==400)
	finito.penalizar("penalizacion",1.5,"prueba")
	revisar("Descuento decimal exacto",finito.puntaje==298.5 and finito.saldo_compra==398)
	for par in [[0.0,"0"],[0.5,"0,5"],[3.5,"3,5"],[25.0,"25"],[220.0,"220"]]:
		revisar("Formato legible "+str(par[0]),Puntuacion.texto(par[0])==par[1])
	var otra := Puntuacion.new()
	var avisos: Array[Dictionary]=[]
	otra.movimiento_aplicado.connect(func(m):avisos.append(m))
	revisar("Rechaza precios fraccionarios",not otra.gastar("precio_medio",0.5,"precio"))
	otra.acreditar("lento",1.5,"acierto_facil")
	revisar("Acierto lento mantiene puntos y redondea monedas",otra.puntaje==1.5 and otra.saldo_compra==2 and avisos[0]["delta_saldo_monedas"]==2)
	otra.penalizar("fallo",3,"fallo_intermedio")
	revisar("Penalizacion conserva saldo entero y sin deuda",otra.saldo_compra==0 and avisos[1]["delta_saldo_monedas"]==-2 and avisos[1]["cambio_monedas"]==-3)
	revisar("Movimiento duplicado no emite otro aviso",not otra.penalizar("fallo",3,"fallo_intermedio") and avisos.size()==2)
	otra = Puntuacion.new()
	revisar("Una partida no hereda el saldo de otra",otra.puntaje==0 and otra.saldo_compra==0 and otra.movimientos.is_empty())
	print("PUNTUACION_COMPROBACIONES=%d FALLOS=%d" % [total,fallos])
	quit(0 if fallos==0 else 1)
