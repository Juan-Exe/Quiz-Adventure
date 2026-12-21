import os


def minimo():
    valor = int(os.getenv("DOCENCIA_MINIMO_OBSERVACIONES", "5"))
    if valor < 2:
        raise ValueError("DOCENCIA_MINIMO_OBSERVACIONES debe ser al menos 2.")
    return valor
