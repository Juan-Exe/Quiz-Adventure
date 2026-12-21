"""Producción escrita y revisión humana, independientes de las partidas."""
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field, StringConstraints
from sqlalchemy import JSON, Column, DateTime, ForeignKey, Integer, String, Text, event, func

from .acceso import DB, Estudiante, Sesion, requiere_autor, sesion_actual
from .database import Base
from .models import Pregunta

router = APIRouter(tags=["Producción escrita"])
Autor = Annotated[Estudiante, Depends(requiere_autor)]
Usuario = Annotated[Sesion, Depends(sesion_actual)]
Texto = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=2000)]


class Rubrica(Base):
    __tablename__ = "rubricas"
    id = Column(Integer, primary_key=True)
    formato = Column(Text, nullable=False)
    procedimiento = Column(Text, nullable=False)


class Criterio(Base):
    __tablename__ = "criterios_rubrica"
    rubrica_id = Column(ForeignKey("rubricas.id"), primary_key=True)
    orden = Column(Integer, primary_key=True)
    descripcion = Column(Text, nullable=False)


class Entrega(Base):
    __tablename__ = "entregas_texto"
    id = Column(Integer, primary_key=True)
    estudiante_id = Column(ForeignKey("estudiantes.id"), index=True, nullable=False)
    pregunta_id = Column(ForeignKey("preguntas.id"), index=True, nullable=False)
    rubrica_id = Column(ForeignKey("rubricas.id"), nullable=False)
    actividad = Column(JSON, nullable=False)
    texto = Column(Text, nullable=False)
    fecha = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)
    estado = Column(String(12), nullable=False, server_default="pendiente")
    revisor_id = Column(ForeignKey("estudiantes.id"))
    revision = Column(JSON)


@event.listens_for(Criterio.__table__, "after_create")
def inicial(tabla, conexion, **_):
    conexion.execute(Rubrica.__table__.insert(), dict(id=1, formato="Texto argumentativo",
        procedimiento="Un autor lee el texto, valora cada criterio de 0 (ausente) a 3 (logrado) y entrega comentarios."))
    conexion.execute(tabla.insert(), [dict(rubrica_id=1, orden=i, descripcion=c)
        for i, c in enumerate(("Formula una tesis clara.", "Sustenta la tesis con razones y ejemplos.",
                              "Organiza las ideas con coherencia y usa el lenguaje con precisión."), 1)])


class Datos(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class Plantilla(Datos):
    formato: Texto
    procedimiento: Texto
    criterios: list[Texto] = Field(min_length=1, max_length=20)


class Envio(Datos):
    texto: str = Field(min_length=1, max_length=30000)


class Revision(Datos):
    valoraciones: list[Annotated[int, Field(strict=True, ge=0, le=3)]] = Field(max_length=20)
    comentarios: Texto


def plantilla(db, identificador):
    r = db.get(Rubrica, identificador, with_for_update=True)
    if not r:
        raise HTTPException(404, "Rúbrica no encontrada.")
    criterios = db.query(Criterio).filter_by(rubrica_id=r.id).order_by(Criterio.orden)
    return dict(id=r.id, formato=r.formato, procedimiento=r.procedimiento,
                criterios=[c.descripcion for c in criterios])


@router.get("/rubricas/{identificador}")
def consultar(identificador: int, db: DB, usuario: Usuario):
    return plantilla(db, identificador)


@router.put("/rubricas/{identificador}")
def editar(identificador: int, datos: Plantilla, db: DB, autor: Autor):
    r = db.get(Rubrica, identificador, with_for_update=True)
    if not r:
        raise HTTPException(404, "Rúbrica no encontrada.")
    r.formato, r.procedimiento = datos.formato, datos.procedimiento
    db.query(Criterio).filter_by(rubrica_id=r.id).delete()
    db.add_all(Criterio(rubrica_id=r.id, orden=i, descripcion=c)
               for i, c in enumerate(datos.criterios, 1))
    db.commit()
    return plantilla(db, identificador)


def abiertas(db):
    return db.query(Pregunta).filter_by(estado="publicada", clasificacion="clasificada",
                                         tipo="respuesta_abierta")


def actividad(db, p):
    return dict(id=p.id, enunciado=p.enunciado, capacidad=p.capacidad,
                rubrica=plantilla(db, p.rubrica_id))


@router.get("/escritas")
def actividades(db: DB, usuario: Usuario):
    return [actividad(db, p) for p in abiertas(db).order_by(Pregunta.id)]


@router.post("/escritas/{pregunta_id}/entregas", status_code=201)
def entregar(pregunta_id: int, datos: Envio, db: DB, usuario: Usuario):
    if db.get(Estudiante, usuario.estudiante_id).rol != "estudiante":
        raise HTTPException(403, "Solo los estudiantes pueden entregar textos.")
    p = abiertas(db).filter_by(id=pregunta_id).with_for_update().first()
    if not p:
        raise HTTPException(404, "Actividad no disponible.")
    entrega = Entrega(estudiante_id=usuario.estudiante_id, pregunta_id=p.id,
                      rubrica_id=p.rubrica_id, actividad=actividad(db, p), texto=datos.texto)
    db.add(entrega)
    db.commit()
    return dict(id=entrega.id, estado=entrega.estado)


@router.get("/perfil/escritas")
def propias(db: DB, usuario: Usuario):
    return db.query(Entrega).filter_by(estudiante_id=usuario.estudiante_id).order_by(Entrega.id.desc()).all()


@router.get("/entregas-texto")
def pendientes(db: DB, autor: Autor):
    return db.query(Entrega).filter_by(estado="pendiente").order_by(Entrega.id).all()


@router.post("/entregas-texto/{identificador}/revisar")
def revisar(identificador: int, datos: Revision, db: DB, autor: Autor):
    e = db.get(Entrega, identificador, with_for_update=True)
    if not e:
        raise HTTPException(404, "Entrega no encontrada.")
    if e.estado != "pendiente":
        raise HTTPException(409, "Entrega ya revisada.")
    if len(datos.valoraciones) != len(e.actividad["rubrica"]["criterios"]):
        raise HTTPException(422, "Valora cada criterio de la rúbrica original.")
    e.revision, e.estado, e.revisor_id = datos.model_dump(), "revisada", autor.id
    db.commit()
    return dict(id=e.id, estado=e.estado)
