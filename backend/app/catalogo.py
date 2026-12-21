import unicodedata

from fastapi import HTTPException
from sqlalchemy import event

from .models import Competencia, Tema

NOMBRES = ("Lectura Crítica", "Razonamiento Cuantitativo", "Competencias Ciudadanas",
           "Comunicación Escrita", "Inglés")
CODIGOS = ("LC", "RC", "CC", "CE", "ING")
TEMAS = ((2, "Aritmética"), (2, "Álgebra"), (2, "Estadística"), (2, "Geometría"),
         (2, "Proporcionalidad"), (1, "Comprensión lectora"), (3, "Convivencia"),
         (4, "Argumentación"), (5, "Comprensión en inglés"))


def normalizar(texto):
    plano = unicodedata.normalize("NFD", texto.casefold())
    return " ".join("".join(c for c in plano if not unicodedata.combining(c)).split())


@event.listens_for(Competencia.__table__, "after_create")
def crear_competencias(tabla, conexion, **_):
    conexion.execute(tabla.insert(), [
        dict(id=i, codigo=c, nombre=n) for i, (c, n) in enumerate(zip(CODIGOS, NOMBRES), 1)])


@event.listens_for(Tema.__table__, "after_create")
def crear_temas(tabla, conexion, **_):
    conexion.execute(tabla.insert(), [
        dict(id=i, competencia_id=c, nombre=n, normalizado=normalizar(n))
        for i, (c, n) in enumerate(TEMAS, 1)])


def clasificar(db, pregunta, datos):
    tema = db.get(Tema, datos.tema_id)
    if not tema or tema.competencia.codigo != datos.competencia:
        raise HTTPException(422, "El tema no pertenece a la competencia.")
    pregunta.categoria = tema
    pregunta.tema = tema.normalizado
    pregunta.clasificacion = "clasificada"
    for campo, valor in datos.model_dump(exclude={"competencia", "tema_id"}).items():
        setattr(pregunta, campo, valor)
