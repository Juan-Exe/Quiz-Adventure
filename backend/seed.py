"""Carga el banco de preguntas de razonamiento cuantitativo.

El prototipo se circunscribe a la competencia de razonamiento
cuantitativo de las pruebas Saber Pro, de modo que las preguntas se
agrupan por tema matematico y por nivel de dificultad.

Ejecutar una sola vez: python seed.py
"""

import random

from app.database import Base, SessionLocal, engine
from app.models import Pregunta

LETRAS = ["a", "b", "c", "d"]

PREGUNTAS = [
    # ---------------- FACIL (preguntas 1-5) ----------------
    ("aritmetica", "Cuanto es el 20% de 250?", "50", "45", "60", "25", "a", "facil"),
    ("aritmetica", "Si un producto cuesta $18.000 y pago con $20.000, cuanto recibo de vuelto?", "$2.000", "$1.800", "$2.200", "$3.000", "a", "facil"),
    ("aritmetica", "Cual es el resultado de 144 dividido entre 12?", "12", "14", "11", "16", "a", "facil"),
    ("proporcionalidad", "Si 2 lapices cuestan $3.000, cuanto cuestan 6 lapices?", "$9.000", "$6.000", "$12.000", "$7.500", "a", "facil"),
    ("proporcionalidad", "Una receta para 4 personas lleva 2 tazas de arroz. Cuantas tazas se necesitan para 8 personas?", "4", "3", "6", "8", "a", "facil"),
    ("geometria", "Cual es el area de un rectangulo de 8 cm de base y 5 cm de altura?", "40 cm2", "26 cm2", "13 cm2", "45 cm2", "a", "facil"),
    ("geometria", "Cual es el perimetro de un cuadrado de lado 7 cm?", "28 cm", "49 cm", "14 cm", "21 cm", "a", "facil"),
    ("estadistica", "Cual es el promedio de los numeros 4, 8 y 12?", "8", "6", "10", "12", "a", "facil"),
    ("estadistica", "En el conjunto 3, 7, 7, 9, 10, cual es la moda?", "7", "9", "3", "10", "a", "facil"),
    ("algebra", "Si x + 5 = 12, cuanto vale x?", "7", "17", "5", "6", "a", "facil"),
    # ---------------- INTERMEDIO (preguntas 6-10) ----------------
    ("aritmetica", "Un articulo de $60.000 tiene un descuento del 15%. Cual es el precio final?", "$51.000", "$54.000", "$45.000", "$57.000", "a", "intermedio"),
    ("aritmetica", "Cuanto es tres quintos de 200?", "120", "100", "140", "60", "a", "intermedio"),
    ("proporcionalidad", "Un auto recorre 240 km con 20 litros. Cuantos litros necesita para 360 km?", "30", "25", "36", "28", "a", "intermedio"),
    ("proporcionalidad", "Si 4 obreros levantan un muro en 9 dias, cuantos dias tardan 6 obreros al mismo ritmo?", "6", "7", "5", "8", "a", "intermedio"),
    ("geometria", "Cual es el area de un triangulo de base 12 cm y altura 7 cm?", "42 cm2", "84 cm2", "19 cm2", "36 cm2", "a", "intermedio"),
    ("geometria", "Un circulo tiene radio 10 cm. Cual es su area aproximada usando pi = 3.14?", "314 cm2", "62.8 cm2", "100 cm2", "157 cm2", "a", "intermedio"),
    ("estadistica", "En una encuesta a 80 personas, 60 prefieren el producto A. Que porcentaje representa?", "75%", "70%", "80%", "60%", "a", "intermedio"),
    ("estadistica", "La mediana del conjunto 2, 5, 8, 11, 14 es:", "8", "5", "11", "7", "a", "intermedio"),
    ("algebra", "Si 3x - 6 = 18, cuanto vale x?", "8", "6", "4", "12", "a", "intermedio"),
    ("algebra", "Cual es el valor de 2(x + 3) cuando x = 5?", "16", "13", "10", "18", "a", "intermedio"),
    # ---------------- DIFICIL (preguntas 11-15) ----------------
    ("aritmetica", "Un precio sube 20% y luego baja 20%. Respecto al original, el precio final es:", "4% menor", "igual", "4% mayor", "20% menor", "a", "dificil"),
    ("aritmetica", "Si el 30% de un numero es 72, cuanto es el 45% de ese numero?", "108", "96", "120", "90", "a", "dificil"),
    ("proporcionalidad", "Tres maquinas producen 180 piezas en 6 horas. Cuantas piezas producen 5 maquinas en 4 horas?", "200", "180", "240", "150", "a", "dificil"),
    ("proporcionalidad", "Una mezcla tiene agua y alcohol en razon 3:2. En 40 litros de mezcla, cuantos litros son de alcohol?", "16", "24", "20", "15", "a", "dificil"),
    ("geometria", "Si el lado de un cuadrado se triplica, su area se multiplica por:", "9", "3", "6", "12", "a", "dificil"),
    ("geometria", "Un cilindro tiene radio 3 cm y altura 10 cm. Cual es su volumen con pi = 3.14?", "282.6 cm3", "94.2 cm3", "188.4 cm3", "90 cm3", "a", "dificil"),
    ("estadistica", "La media de 6 numeros es 20. Si se agrega un septimo numero y la media sube a 22, cual es ese numero?", "34", "28", "24", "42", "a", "dificil"),
    ("estadistica", "En una urna hay 5 bolas rojas y 3 azules. Cual es la probabilidad de sacar una azul?", "3/8", "5/8", "1/3", "3/5", "a", "dificil"),
    ("algebra", "Si 2x + 3y = 24 y x = 3y, cuanto vale y?", "8/3", "3", "4", "2", "a", "dificil"),
    ("algebra", "Cual es la solucion de x al cuadrado menos 9 igual a 0, con x positivo?", "3", "9", "81", "4.5", "a", "dificil"),
]


def main():
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        # Solo se comprueban los bloques que siembra este script, para
        # no confundirlos con los de Master que carga seed_master.py.
        niveles = {d for _, _, _, _, _, _, _, d in PREGUNTAS}
        ya_hay = (
            db.query(Pregunta).filter(Pregunta.dificultad.in_(niveles)).count()
        )
        if ya_hay > 0:
            print(f"Ya hay {ya_hay} preguntas en {sorted(niveles)}, no se siembra.")
            return

        # Las preguntas se redactan con la respuesta correcta en la
        # primera posicion por comodidad, asi que al insertarlas se
        # barajan las opciones. Sin esto la correcta seria siempre la A
        # y el jugador acertaria sin leer. La semilla es fija para que
        # el banco sea reproducible entre ejecuciones.
        rng = random.Random(20261008)
        for tema, enunciado, a, b, c, d, correcta, dificultad in PREGUNTAS:
            opciones = dict(zip(LETRAS, [a, b, c, d]))
            texto_correcto = opciones[correcta]
            distractores = [opciones[l] for l in LETRAS if l != correcta]
            rng.shuffle(distractores)

            destino = rng.choice(LETRAS)
            resto = iter(distractores)
            final = {
                l: (texto_correcto if l == destino else next(resto))
                for l in LETRAS
            }

            db.add(
                Pregunta(
                    tema=tema,
                    enunciado=enunciado,
                    respuesta_a=final["a"],
                    respuesta_b=final["b"],
                    respuesta_c=final["c"],
                    respuesta_d=final["d"],
                    correcta=destino,
                    dificultad=dificultad,
                )
            )
        db.commit()
        print(f"{len(PREGUNTAS)} preguntas insertadas.")
    finally:
        db.close()


if __name__ == "__main__":
    main()
