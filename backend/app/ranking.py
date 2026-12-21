"""Clasificación acumulada sobre cierres acreditados por el perfil."""
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import func, select

from .acceso import DB, Estudiante, RutaPrivada, Sesion, sesion_actual
from .docencia import Id, alumnado
from .perfil import Resultado

router = APIRouter(prefix="/ranking", route_class=RutaPrivada)


class Consulta(BaseModel):
    model_config = ConfigDict(extra="forbid")
    pagina: Id = 1
    tamano: int = Field(20, ge=1, le=100)
    grupo_id: Id | None = None


class Posicion(BaseModel):
    puesto: int
    puntos: float


class Fila(Posicion):
    nombre: str
    yo: bool


class Clasificacion(BaseModel):
    pagina: int
    tamano: int
    total: int
    ambito: Literal["global", "grupo"]
    items: list[Fila]
    mi_posicion: Posicion | None


@router.get("")
def ranking(db: DB, filtros: Annotated[Consulta, Query()],
            sesion: Sesion = Depends(sesion_actual)) -> Clasificacion:
    actor = db.get(Estudiante, sesion.estudiante_id)
    medios = func.coalesce(func.sum(Resultado.puntos_medios), 0)
    consulta = (select(Estudiante.id, Estudiante.nombre, medios)
                .outerjoin(Resultado, Resultado.estudiante_id == Estudiante.id)
                .where(Estudiante.rol == "estudiante"))
    if filtros.grupo_id is not None:
        if actor.rol not in ("profesor", "admin"):
            raise HTTPException(403, "Se requiere una cuenta de autor.")
        miembros = alumnado(db, actor, filtros.grupo_id).order_by(None).subquery()
        consulta = consulta.where(Estudiante.id.in_(select(miembros.c.id)))
    consulta = consulta.group_by(Estudiante.id, Estudiante.nombre).order_by(
        medios.desc(), func.lower(Estudiante.nombre), Estudiante.id)

    inicio = (filtros.pagina - 1) * filtros.tamano
    salida = Clasificacion(pagina=filtros.pagina, tamano=filtros.tamano, total=0,
                           ambito="grupo" if filtros.grupo_id else "global",
                           items=[], mi_posicion=None)
    anterior = None
    puesto = 0
    for indice, (identidad, nombre, puntos) in enumerate(db.execute(consulta), 1):
        if anterior != puntos:
            puesto, anterior = indice, puntos
        salida.total = indice
        yo = identidad == actor.id
        if yo:
            salida.mi_posicion = Posicion(puesto=puesto, puntos=puntos / 2)
        if inicio < indice <= inicio + filtros.tamano:
            salida.items.append(Fila(puesto=puesto, nombre=nombre, puntos=puntos / 2, yo=yo))
    return salida
