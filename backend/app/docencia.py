"""Ámbito académico. Las asignaciones son exclusivas de administración."""
from typing import Annotated, Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import (CheckConstraint, Column, DateTime, ForeignKey, Integer,
                        String, UniqueConstraint, delete, func, select)
from sqlalchemy.exc import IntegrityError

from .acceso import DB, Estudiante, RutaPrivada, requiere_autor
from .catalogo import normalizar
from .config_docente import minimo
from .database import Base


class Grupo(Base):
    __tablename__ = "grupos"
    __table_args__ = (UniqueConstraint("docente_id", "nombre"), CheckConstraint("trim(nombre) <> ''"))
    id = Column(Integer, primary_key=True)
    nombre = Column(String(80), nullable=False)
    docente_id = Column(ForeignKey("estudiantes.id", ondelete="RESTRICT"), nullable=False, index=True)
    creado_en = Column(DateTime(timezone=True), nullable=False, server_default=func.now())


class MiembroGrupo(Base):
    __tablename__ = "miembros_grupo"
    grupo_id = Column(ForeignKey("grupos.id", ondelete="CASCADE"), primary_key=True)
    estudiante_id = Column(ForeignKey("estudiantes.id", ondelete="RESTRICT"), primary_key=True, index=True)


class Datos(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True, str_strip_whitespace=True)


Id = Annotated[int, Field(gt=0, le=2147483647)]


class Rol(Datos):
    rol: Literal["profesor", "estudiante"]


class Asignacion(Datos):
    nombre: str = Field(min_length=1, max_length=80, pattern=r"^[^\x00-\x1f]+$")
    docente_id: Id


class Alta(Datos):
    estudiante_id: Id


router = APIRouter(prefix="/docencia", route_class=RutaPrivada)
Docente = Annotated[Estudiante, Depends(requiere_autor)]


def requiere_admin(actor: Docente):
    if actor.rol != "admin":
        raise HTTPException(403, "Se requiere una cuenta de administración.")
    return actor


Admin = Annotated[Estudiante, Depends(requiere_admin)]


def exigir(fila):
    if fila is None:
        raise HTTPException(404, "Recurso no encontrado en tu ámbito.")
    return fila


def visibles(actor):
    consulta = select(Grupo)
    return consulta if actor.rol == "admin" else consulta.where(Grupo.docente_id == actor.id)


def alumnado(db, actor, grupo_id=None):
    consulta = select(Estudiante.id, Estudiante.nombre).where(Estudiante.rol == "estudiante")
    grupos = visibles(actor)
    if grupo_id is not None:
        grupos = grupos.where(Grupo.id == grupo_id)
        exigir(db.scalar(grupos))
    if grupo_id is not None or actor.rol != "admin":
        miembros = select(MiembroGrupo.estudiante_id).where(
            MiembroGrupo.grupo_id.in_(grupos.with_only_columns(Grupo.id)))
        consulta = consulta.where(Estudiante.id.in_(miembros))
    return consulta.order_by(Estudiante.nombre, Estudiante.id)


def confirmar(db):
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        raise HTTPException(409, "El grupo o la pertenencia ya existe. Actualiza la lista.") from None


@router.get("/grupos")
def grupos(db: DB, actor: Docente):
    filas = db.scalars(visibles(actor).order_by(Grupo.nombre, Grupo.id))
    datos = {g.id: dict(id=g.id, nombre=g.nombre, docente_id=g.docente_id, miembros=[]) for g in filas}
    for grupo, estudiante, nombre in db.execute(
        select(MiembroGrupo.grupo_id, Estudiante.id, Estudiante.nombre)
        .join(Estudiante, Estudiante.id == MiembroGrupo.estudiante_id)
        .where(MiembroGrupo.grupo_id.in_(datos.keys()), Estudiante.rol == "estudiante")
        .order_by(Estudiante.nombre, Estudiante.id)
    ):
        datos[grupo]["miembros"].append(dict(id=estudiante, nombre=nombre))
    return list(datos.values())


@router.get("/contexto")
def contexto(db: DB, actor: Docente):
    return dict(id=actor.id, nombre=actor.nombre, rol=actor.rol, grupos=grupos(db, actor),
                minimo_observaciones=minimo())


@router.get("/cuentas")
def cuentas(db: DB, actor: Admin, buscar: Annotated[str, Query(max_length=254)] = ""):
    filas = db.execute(select(Estudiante.id, Estudiante.nombre, Estudiante.correo, Estudiante.rol)
                       .order_by(Estudiante.nombre, Estudiante.id)).mappings()
    return [dict(f) for f in filas if normalizar(buscar) in normalizar(f.nombre + " " + f.correo)]


@router.put("/cuentas/{cuenta_id}/rol")
def cambiar_rol(cuenta_id: Id, datos: Rol, db: DB, actor: Admin):
    cuenta = exigir(db.get(Estudiante, cuenta_id, with_for_update=True))
    if cuenta.rol == "admin":
        raise HTTPException(409, "No se puede modificar una cuenta de administración.")
    if cuenta.rol != datos.rol:
        # Una promoción no debe restaurar matrículas anteriores.
        db.execute(delete(MiembroGrupo).where(MiembroGrupo.estudiante_id == cuenta_id))
        cuenta.rol = datos.rol
        confirmar(db)
    return dict(id=cuenta_id, rol=datos.rol)


def validar_cuenta(db, identificador, rol):
    cuenta = db.get(Estudiante, identificador, with_for_update=True)
    if not cuenta or cuenta.rol != rol:
        raise HTTPException(422, f"Selecciona una cuenta de {rol}.")


@router.post("/grupos", status_code=201)
def crear(datos: Asignacion, db: DB, actor: Admin):
    validar_cuenta(db, datos.docente_id, "profesor")
    grupo = Grupo(**datos.model_dump())
    db.add(grupo)
    confirmar(db)
    return dict(id=grupo.id, **datos.model_dump())


@router.put("/grupos/{grupo_id}")
def editar(grupo_id: Id, datos: Asignacion, db: DB, actor: Admin):
    validar_cuenta(db, datos.docente_id, "profesor")
    grupo = exigir(db.get(Grupo, grupo_id, with_for_update=True))
    grupo.docente_id, grupo.nombre = datos.docente_id, datos.nombre
    confirmar(db)
    return dict(id=grupo_id, **datos.model_dump())


@router.delete("/grupos/{grupo_id}", status_code=204)
def borrar(grupo_id: Id, db: DB, actor: Admin):
    grupo = exigir(db.get(Grupo, grupo_id, with_for_update=True))
    db.execute(delete(MiembroGrupo).where(MiembroGrupo.grupo_id == grupo_id))
    db.delete(grupo)
    confirmar(db)


@router.post("/grupos/{grupo_id}/miembros", status_code=201)
def agregar(grupo_id: Id, datos: Alta, db: DB, actor: Admin):
    validar_cuenta(db, datos.estudiante_id, "estudiante")
    exigir(db.get(Grupo, grupo_id, with_for_update=True))
    db.add(MiembroGrupo(grupo_id=grupo_id, estudiante_id=datos.estudiante_id))
    confirmar(db)
    return dict(grupo_id=grupo_id, estudiante_id=datos.estudiante_id)


@router.delete("/grupos/{grupo_id}/miembros/{estudiante_id}", status_code=204)
def quitar(grupo_id: Id, estudiante_id: Id, db: DB, actor: Admin):
    db.delete(exigir(db.get(MiembroGrupo, (grupo_id, estudiante_id), with_for_update=True)))
    confirmar(db)
