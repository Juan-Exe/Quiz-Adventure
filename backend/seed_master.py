"""Carga preguntas de dificultad MASTER en razonamiento cuantitativo.

El bloque Master (preguntas 16-20) quedaba sin contenido y la partida se
interrumpia al llegar a el. Estas preguntas siguen la competencia de
razonamiento cuantitativo de las pruebas Saber Pro, que es el escenario
al que se circunscribe el prototipo.

Ejecutar: python seed_master.py
"""

import random

from app.database import Base, SessionLocal, engine
from app.models import Pregunta

LETRAS = ["a", "b", "c", "d"]

PREGUNTAS = [
    (
        "razonamiento cuantitativo",
        "Un articulo cuesta $80.000. Se aumenta su precio un 25% y luego se "
        "descuenta un 20% sobre el nuevo valor. Cual es el precio final?",
        "$80.000", "$84.000", "$76.000", "$100.000", "a",
    ),
    (
        "razonamiento cuantitativo",
        "En un grupo de 40 estudiantes, 24 estudian ingles y 18 estudian frances. "
        "Si 8 estudian ambos idiomas, cuantos no estudian ninguno?",
        "6", "4", "8", "10", "a",
    ),
    (
        "razonamiento cuantitativo",
        "Si 3 maquinas producen 120 piezas en 4 horas, cuantas piezas producen "
        "5 maquinas en 6 horas al mismo ritmo?",
        "300", "240", "360", "200", "a",
    ),
    (
        "razonamiento cuantitativo",
        "La media de 5 numeros es 14. Si se elimina uno de ellos la media de los "
        "4 restantes es 15. Que numero se elimino?",
        "10", "14", "12", "16", "a",
    ),
    (
        "razonamiento cuantitativo",
        "Una poblacion de bacterias se duplica cada 3 horas. Si inicialmente hay "
        "500 bacterias, cuantas habra despues de 12 horas?",
        "8.000", "4.000", "2.000", "16.000", "a",
    ),
    (
        "razonamiento cuantitativo",
        "Un trabajo se termina en 12 dias con 6 operarios. Cuantos dias tomaria "
        "con 9 operarios trabajando al mismo ritmo?",
        "8", "9", "6", "18", "a",
    ),
    (
        "razonamiento cuantitativo",
        "El area de un circulo aumenta cuando su radio se duplica. En que factor "
        "se multiplica el area original?",
        "4", "2", "8", "6", "a",
    ),
    (
        "razonamiento cuantitativo",
        "En una encuesta a 200 personas, el 35% prefiere el producto A y el 45% "
        "el producto B. Cuantas personas no prefieren ninguno de los dos?",
        "40", "20", "60", "80", "a",
    ),
    (
        "razonamiento cuantitativo",
        "Si el 15% de un numero es 45, cual es el 40% de ese mismo numero?",
        "120", "180", "90", "150", "a",
    ),
    (
        "razonamiento cuantitativo",
        "Un vehiculo recorre 150 km en 2 horas y luego 180 km en 3 horas. Cual es "
        "su velocidad promedio en todo el recorrido?",
        "66 km/h", "75 km/h", "60 km/h", "70 km/h", "a",
    ),
]


def main():
    Base.metadata.create_all(bind=engine)
    db = SessionLocal()
    try:
        ya_existen = (
            db.query(Pregunta).filter(Pregunta.dificultad == "master").count()
        )
        if ya_existen > 0:
            print(f"Ya hay {ya_existen} preguntas master cargadas, no se siembra de nuevo.")
            return

        # Igual que en seed.py: las opciones se barajan al insertar para
        # que la correcta no quede siempre en la A.
        rng = random.Random(20261009)
        for tema, enunciado, a, b, c, d, correcta in PREGUNTAS:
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
                    dificultad="master",
                )
            )
        db.commit()
        print(f"{len(PREGUNTAS)} preguntas master insertadas.")
    finally:
        db.close()


if __name__ == "__main__":
    main()
