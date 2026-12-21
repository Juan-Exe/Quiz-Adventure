import random

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy import func
from sqlalchemy.orm import Session

from .. import models, schemas
from ..database import get_db
from ..acceso import requiere_autor
from ..catalogo import clasificar, normalizar
from ..escritas import Rubrica
from ..versiones import versionar

router = APIRouter(prefix="/preguntas", tags=["preguntas"])

def original_para(db,version,pregunta_id):
    registro=db.get(models.PreguntaVersion,version)
    if not registro or registro.contenido["id"]!=pregunta_id:
        raise HTTPException(409,detail="La versión no corresponde a esta pregunta")
    return registro.contenido


autor = [Depends(requiere_autor)]


def jugables(db):
    p = models.Pregunta
    return db.query(p).join(p.categoria).filter(
        p.estado == "publicada", p.clasificacion == "clasificada",
        p.tipo == "seleccion_multiple", p.correcta.in_(list("abcd")),
        func.trim(p.enunciado) != "",
        *(func.trim(getattr(p, f"respuesta_{l}")) != "" for l in "abcd"))


def bloquear(db, pregunta_id):
    p = db.get(models.Pregunta, pregunta_id, with_for_update=True)
    if not p:
        raise HTTPException(404, "Pregunta no encontrada")
    return p


def validar_publicacion(p):
    if not p.categoria or p.clasificacion != "clasificada":
        raise HTTPException(422, "Selecciona una competencia y un tema.")
    if not all((v or "").strip() for v in (p.explicacion, p.enunciado, p.capacidad)):
        raise HTTPException(422, "Completa enunciado, capacidad y explicación.")
    if p.tipo == "respuesta_abierta":
        if p.competencia != "CE" or not p.rubrica_id:
            raise HTTPException(422, "Selecciona la rúbrica de Comunicación Escrita.")
        return
    opciones = {" ".join(getattr(p, f"respuesta_{l}").casefold().split()) for l in "abcd"}
    if "" in opciones or len(opciones) != 4 or p.correcta not in list("abcd"):
        raise HTTPException(422, "Completa cuatro opciones distintas y elige la correcta.")


@router.post("/{pregunta_id}/publicar", dependencies=autor, response_model=schemas.Pregunta)
def publicar(pregunta_id: int, db: Session = Depends(get_db)):
    p = bloquear(db, pregunta_id)
    validar_publicacion(p)
    p.estado = "publicada"
    db.commit()
    return p


@router.post("/{pregunta_id}/desactivar", dependencies=autor, response_model=schemas.Pregunta)
def desactivar(pregunta_id: int, db: Session = Depends(get_db)):
    p = bloquear(db, pregunta_id)
    if p.estado == "borrador":
        raise HTTPException(409, "La pregunta ya es un borrador.")
    p.estado = "inactiva"
    db.commit()
    return p


@router.get("/catalogo", dependencies=autor)
def catalogo(db: Session = Depends(get_db)):
    return [dict(codigo=c.codigo, nombre=c.nombre,
                 temas=[dict(id=t.id, nombre=t.nombre) for t in
                        db.query(models.Tema).filter_by(competencia_id=c.id).order_by(models.Tema.nombre)])
            for c in db.query(models.Competencia).order_by(models.Competencia.id)]


@router.get("", response_model=list[schemas.Pregunta], dependencies=autor)
def listar_preguntas(db: Session = Depends(get_db)):
    return db.query(models.Pregunta).all()


@router.post("", response_model=schemas.Pregunta, status_code=201, dependencies=autor)
def registrar_pregunta(pregunta: schemas.PreguntaCreate, db: Session = Depends(get_db)):
    if pregunta.rubrica_id and not db.get(Rubrica, pregunta.rubrica_id):
        raise HTTPException(422, "Rúbrica inexistente.")
    nueva = models.Pregunta()
    clasificar(db, nueva, pregunta)
    db.add(nueva)
    db.commit()
    db.refresh(nueva)
    return nueva


@router.get("/{pregunta_id}", response_model=schemas.Pregunta, dependencies=autor)
def obtener_pregunta(pregunta_id: int, db: Session = Depends(get_db)):
    pregunta = db.get(models.Pregunta, pregunta_id)
    if not pregunta:
        raise HTTPException(status_code=404, detail="Pregunta no encontrada")
    return pregunta


@router.put("/{pregunta_id}", response_model=schemas.Pregunta, dependencies=autor)
def editar_pregunta(
    pregunta_id: int, cambios: schemas.PreguntaUpdate, db: Session = Depends(get_db)
):
    pregunta = bloquear(db, pregunta_id)
    if cambios.rubrica_id and not db.get(Rubrica, cambios.rubrica_id):
        raise HTTPException(422, "Rúbrica inexistente.")
    clasificar(db, pregunta, cambios)
    if pregunta.estado == "publicada":
        validar_publicacion(pregunta)

    db.commit()
    db.refresh(pregunta)
    return pregunta


@router.delete("/{pregunta_id}", status_code=204, dependencies=autor)
def eliminar_pregunta(pregunta_id: int, db: Session = Depends(get_db)):
    pregunta = bloquear(db, pregunta_id)
    v = models.PreguntaVersion
    if pregunta.estado != "borrador" or db.query(v.id).filter(
            v.contenido["id"].as_integer() == pregunta_id).first():
        raise HTTPException(409, f"Solo se borran borradores sin uso. Usa POST /preguntas/{pregunta_id}/desactivar")
    db.delete(pregunta)
    db.commit()


@router.get("/aleatoria/{dificultad}/{tema}", response_model=schemas.PreguntaParaJugar)
def pregunta_aleatoria(
    dificultad: schemas.Dificultad,
    tema: str,
    ya_usadas: str = "",
    db: Session = Depends(get_db),
):
    """Devuelve una pregunta al azar de un tema+dificultad sin revelar la correcta.

    `ya_usadas` es una lista de ids separados por coma (ej. "1,4,9") para no repetir.
    """
    excluir_ids = [int(i) for i in ya_usadas.split(",") if i.strip().isdigit()]

    query = jugables(db).filter(
        models.Tema.normalizado == normalizar(tema),
        models.Pregunta.dificultad == dificultad,
    )
    if excluir_ids:
        query = query.filter(models.Pregunta.id.notin_(excluir_ids))

    candidatas = query.all()
    if not candidatas:
        raise HTTPException(
            status_code=404, detail="No hay preguntas disponibles para ese tema/dificultad"
        )

    pregunta = random.choice(candidatas)
    version_id = versionar(db, pregunta)
    original = db.get(models.PreguntaVersion,version_id).contenido
    return schemas.PreguntaParaJugar(
        version=version_id, id=original["id"],tema=original["tema"],dificultad=original["dificultad"],
        enunciado=original["enunciado"],respuestas=original["respuestas"],
    )


@router.post("/{pregunta_id}/responder", response_model=schemas.ResultadoIntento)
def responder_pregunta(
    pregunta_id: int, intento: schemas.RespuestaIntento, db: Session = Depends(get_db)
):
    if intento.version:
        original=original_para(db,intento.version,pregunta_id)
        return schemas.ResultadoIntento(correcta=intento.opcion==original["correcta"],opcion_correcta=original["correcta"])
    pregunta = jugables(db).filter(models.Pregunta.id == pregunta_id).first()
    if not pregunta:
        raise HTTPException(status_code=404, detail="Pregunta no encontrada")

    return schemas.ResultadoIntento(
        correcta=intento.opcion == pregunta.correcta,
        opcion_correcta=pregunta.correcta,
    )


@router.get("/{pregunta_id}/mitad", response_model=schemas.AyudaMitad)
def ayuda_mitad(pregunta_id: int, version: str | None=Query(default=None,pattern=r"^[a-f0-9]{32}$"), db: Session = Depends(get_db)):
    """Apoyo de 50/50 sin calificar un intento ni devolver la clave correcta."""
    if version:
        correcta=original_para(db,version,pregunta_id)["correcta"]
    else:
        pregunta = jugables(db).filter(models.Pregunta.id == pregunta_id).first()
        if not pregunta:
            raise HTTPException(status_code=404, detail="Pregunta no encontrada")
        correcta=pregunta.correcta
    incorrectas = [opcion for opcion in "abcd" if opcion != correcta]
    return schemas.AyudaMitad(
        id=pregunta_id, opciones_eliminadas=random.sample(incorrectas, 2)
    )


@router.get("/temas/{dificultad}")
def temas_por_dificultad(dificultad: schemas.Dificultad, db: Session = Depends(get_db)):
    temas = (
        jugables(db).with_entities(models.Tema.normalizado)
        .filter(models.Pregunta.dificultad == dificultad)
        .distinct()
        .all()
    )
    return [t[0] for t in temas]


@router.get("/conteo/por-dificultad")
def conteo_por_dificultad(db: Session = Depends(get_db)):
    filas = (
        jugables(db).with_entities(models.Pregunta.dificultad, func.count(models.Pregunta.id))
        .group_by(models.Pregunta.dificultad)
        .all()
    )
    conteo = {"facil": 0, "intermedio": 0, "dificil": 0, "master": 0}
    for dificultad, cantidad in filas:
        conteo[dificultad] = cantidad
    return conteo
