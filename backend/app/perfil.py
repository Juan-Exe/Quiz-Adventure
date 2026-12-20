"""Historial inmutable. Solo los cierres comprobados suman al perfil."""
from collections import Counter
from datetime import datetime, timezone
import hashlib
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import JSON, Column, DateTime, ForeignKey, Integer, String, select
from sqlalchemy.exc import IntegrityError

from .acceso import DB, Sesion, sesion_actual, RutaPrivada
from .database import Base
from . import desempeno
from .models import PreguntaVersion

router = APIRouter(prefix="/perfil", route_class=RutaPrivada)
NIVELES = ("facil", "intermedio", "dificil", "master")
BASE = (3, 5, 8, 16)
DANO = (1, 2, 3, 6)
# Precio, primer checkpoint y límite por partida de tienda_partida.gd.
TIENDA = {"mitad": (4, 1, 2), "congelar": (5, 1, 1), "corazon": (8, 2, 1),
          "escudo": (6, 2, 1), "doble": (5, 2, 1), "cambiar": (10, 3, 1),
          "tutor": (10, 2, 1)}


class Checkpoint(Base):
    __tablename__ = "checkpoints"
    partida = Column(String(32), primary_key=True)
    estudiante_id = Column(ForeignKey("estudiantes.id"), nullable=False)
    # Un único guardado activo por cuenta. Los cierres retienen solo la identidad.
    activa = Column(Integer, unique=True, nullable=True)
    revision = Column(Integer, nullable=False)
    datos = Column(JSON, nullable=True)
    __mapper_args__ = {"version_id_col": revision}

    def cerrar(self):
        self.activa = None
        self.datos = None


class Resultado(Base):
    __tablename__ = "resultados_partida"
    partida = Column(String(32), primary_key=True)
    estudiante_id = Column(ForeignKey("estudiantes.id"), nullable=False, index=True)
    fecha = Column(DateTime(timezone=True), nullable=False)
    desenlace = Column(String(12), nullable=False)
    niveles = Column(Integer, nullable=False)
    puntos_medios = Column(Integer, nullable=False)
    huella = Column(String(64), nullable=False)


class Datos(BaseModel):
    model_config = ConfigDict(extra="forbid", strict=True)


class Turno(Datos):
    version: str = Field(pattern=r"^[a-f0-9]{32}$")
    seleccion: Literal["a", "b", "c", "d", ""]
    tiempo: float = Field(ge=0, le=150)
    doble: bool
    escudo: bool
    comodines: list[Literal["mitad", "congelar", "doble", "escudo", "cambiar", "tutor"]] | None = Field(default=None, max_length=6)
    descartada: str | None = Field(default=None, pattern=r"^[a-f0-9]{32}$")


class TurnoParcial(Turno):
    orden: int = Field(ge=1, le=20)


class HistoriaIncompleta(Datos):
    partida: str = Field(pattern=r"^[a-f0-9]{32}$")
    total_turnos: int = Field(ge=1, le=20)
    turnos: list[TurnoParcial] = Field(max_length=19)


class Compra(Datos):
    bloque: int = Field(ge=1, le=3)
    articulo: str = Field(max_length=15)


class Parcial(Datos):
    turnos: list[Turno] = Field(min_length=1, max_length=20)
    compras: list[Compra] = Field(max_length=8)


class Cierre(Datos):
    partida: str = Field(pattern=r"^[a-f0-9]{32}$")
    desenlace: Literal["derrota", "finalizar", "victoria"]
    turnos: list[Turno] = Field(min_length=1, max_length=20)
    compras: list[Compra] = Field(max_length=8)
    puntos_medios: int = Field(ge=0)


def exigir(condicion):
    if not condicion:
        raise HTTPException(422, "El resultado no coincide con las reglas de la partida.")


def reconstruir(datos):
    # Mismo contrato de turnos y compras que resultados_perfil.gd.
    turnos, compras = [], []
    for t in datos["historial"]:
        tiempo = t["tiempo"]
        if tiempo == 75 and not t.get("rapida", True):
            tiempo = 75.001
        turnos.append(Turno(version=t["pregunta"]["version"], seleccion=t["seleccion"],
                            tiempo=tiempo, comodines=t["comodines"],
                            descartada=t["descartadas"][0]["version"] if t["descartadas"] else None,
                            doble=t["motivo"] == "acierto" and "doble" in t["comodines"],
                            escudo=t["motivo"] != "acierto" and "escudo" in t["comodines"]))
    n = 0
    for m in datos["economia"]:
        if m["id"].startswith("respuesta:"):
            n += 1
        elif m["id"].startswith("compra:"):
            exigir(n % 5 == 0)
            compras.append(Compra(bloque=n // 5, articulo=m["motivo"].removeprefix("compra_")))
    return Parcial(turnos=turnos, compras=compras)


def verificar(db, cierre, *, parcial=False):
    versiones = {v.id: v.contenido for v in db.scalars(select(PreguntaVersion).where(
        PreguntaVersion.id.in_([t.version for t in cierre.turnos])))}
    puntos = monedas = fallos = 0
    libro = []
    vida = 9
    perfecta = True
    comprados, usados = Counter(), Counter()
    for i, turno in enumerate(cierre.turnos):
        nivel = i // 5
        pregunta = versiones.get(turno.version)
        exigir(vida > 0 and pregunta and pregunta["dificultad"] == NIVELES[nivel])
        acierto = turno.seleccion == pregunta["correcta"]
        exigir(turno.seleccion or turno.tiempo == 150)
        exigir(not turno.doble or acierto)
        exigir(not turno.escudo or not acierto)
        for activo, articulo in [(turno.doble, "doble"), (turno.escudo, "escudo")]:
            if activo:
                usados[articulo] += 1
                exigir(usados[articulo] <= comprados[articulo])
        if turno.comodines is not None:
            for item in turno.comodines:
                exigir(comprados[item] > 0)
                if item not in ("escudo", "doble"):
                    usados[item] += 1
                    exigir(usados[item] <= comprados[item])
            exigir(turno.doble == (acierto and "doble" in turno.comodines))
            exigir(turno.escudo == (not acierto and "escudo" in turno.comodines))
        if acierto:
            rapido = turno.tiempo <= 75
            perfecta &= rapido
            premio = 2 * BASE[nivel] * (2 if turno.doble else 1) + (2 if rapido else -3)
            puntos += premio
            monedas += (premio + 1) // 2
        else:
            perfecta = False
            fallos += 1
            puntos = max(0, puntos - 2 * DANO[nivel])
            monedas = max(0, monedas - DANO[nivel])
            if not turno.escudo:
                vida = max(0, vida - DANO[nivel])
        if parcial:
            libro.append((f"respuesta:{i+1}", puntos, monedas,
                          (premio + 1) // 2 if acierto else -DANO[nivel]))
        if (i + 1) % 5 == 0 and vida:
            if not fallos:
                puntos += 10
                monedas += 5
                if parcial:
                    libro.append(("bono_bloque:" + NIVELES[nivel], puntos, monedas, 5))
            fallos = 0
            for compra in cierre.compras:
                if compra.bloque != nivel + 1:
                    continue
                item = compra.articulo
                exigir(item in TIENDA)
                precio, minimo, limite = TIENDA[item]
                exigir(compra.bloque >= minimo and monedas >= precio and comprados[item] < limite)
                monedas -= precio
                comprados[item] += 1
                if parcial:
                    libro.append((f"compra:{item}:{comprados[item]}", puntos, monedas, -precio))
                if item == "corazon":
                    exigir(vida < 9)
                    vida = min(9, vida + 3)
    exigir(sum(comprados.values()) == len(cierre.compras))
    n = len(cierre.turnos)
    if parcial:
        exigir(vida > 0 and n in (5, 10, 15))
        return libro, vida, comprados, usados, versiones
    if not vida:
        exigir(cierre.desenlace == "derrota")
    else:
        exigir((n, cierre.desenlace) in [(15, "finalizar"), (20, "victoria")])
        if n == 20 and perfecta:
            puntos += 40
    exigir(puntos == cierre.puntos_medios)
    return puntos


def detalle(fila):
    # SQLite pierde la zona horaria al leer DateTime. Se escribe siempre en UTC.
    fecha = fila.fecha
    if fecha.tzinfo is None:
        fecha = fecha.replace(tzinfo=timezone.utc)
    return {"partida": fila.partida, "fecha": fecha, "desenlace": fila.desenlace,
            "puntaje": fila.puntos_medios / 2, "dificultades": NIVELES[:fila.niveles]}


@router.post("/resultados")
def finalizar(cierre: Cierre, db: DB, sesion: Sesion = Depends(sesion_actual)):
    estudiante = sesion.estudiante_id
    firma = hashlib.sha256(cierre.model_dump_json(exclude_none=True).encode()).hexdigest()

    def repetido(fila):
        if fila.estudiante_id != estudiante or fila.huella != firma:
            raise HTTPException(409, "La partida ya tiene otro resultado registrado.")
        return detalle(fila)

    previa = db.get(Resultado, cierre.partida)
    if previa:
        return repetido(previa)
    guardado = db.get(Checkpoint, cierre.partida, with_for_update=True)
    turnos = list(cierre.turnos)
    if guardado and guardado.activa is None:
        # Otro envío puede haber terminado mientras se esperaba el bloqueo.
        previa = db.get(Resultado, cierre.partida)
        if previa:
            return repetido(previa)
    if guardado:
        if guardado.estudiante_id != estudiante or guardado.activa is None:
            raise HTTPException(409, "La partida no está activa para esta cuenta.")
        previo = reconstruir(guardado.datos)
        exigir(len(turnos) >= len(previo.turnos))
        for i, previo_turno in enumerate(previo.turnos):
            actual = turnos[i]
            if actual.comodines is None and actual.descartada is None:
                # Compatibilidad con envíos pendientes anteriores a HU-04.
                actual = actual.model_copy(update={"comodines": previo_turno.comodines,
                                                   "descartada": previo_turno.descartada})
            exigir(actual == previo_turno)
            turnos[i] = actual
        exigir(cierre.compras[:len(previo.compras)] == previo.compras)
    puntos = verificar(db, cierre.model_copy(update={"turnos": turnos}))
    fecha = datetime.now(timezone.utc)
    registro = desempeno.construir(db, estudiante, cierre.partida, fecha, firma,
                                    len(turnos), list(enumerate(turnos, 1)), NIVELES)
    if guardado:
        guardado.cerrar()
    fila = Resultado(partida=cierre.partida, estudiante_id=estudiante, huella=firma,
                     fecha=fecha, desenlace=cierre.desenlace,
                     niveles=(len(cierre.turnos) + 4) // 5, puntos_medios=puntos)
    db.add_all([fila, registro])
    try:
        db.commit()
    except IntegrityError:
        # Dos envíos simultáneos pueden haber pasado la consulta inicial.
        db.rollback()
        previa = db.get(Resultado, cierre.partida)
        if previa is None:
            if db.get(desempeno.Registro, cierre.partida):
                raise HTTPException(409, "Ya existe un registro parcial de esa partida.") from None
            raise
        return repetido(previa)
    return detalle(fila)


@router.get("/desempeno")
def consultar_desempeno(db: DB, sesion: Sesion = Depends(sesion_actual)):
    return desempeno.consultar(db, sesion.estudiante_id, Resultado)


@router.post("/parciales")
def guardar_parcial(datos: HistoriaIncompleta, db: DB, sesion: Sesion = Depends(sesion_actual)):
    # El detalle parcial no permite verificar puntos ni cerrar un checkpoint activo.
    exigir(len(datos.turnos) < datos.total_turnos)
    firma = hashlib.sha256(datos.model_dump_json().encode()).hexdigest()
    usuario = sesion.estudiante_id
    respuesta = {"partida": datos.partida, "parcial": True}
    previo = db.get(desempeno.Registro, datos.partida)
    if previo and previo.estudiante_id == usuario and previo.huella == firma:
        return respuesta
    if previo or db.get(Checkpoint, datos.partida) or db.get(Resultado, datos.partida):
        raise HTTPException(409, "El historial no puede sustituir una partida existente.")
    registro = desempeno.construir(db, usuario, datos.partida, datetime.now(timezone.utc),
                                    firma, datos.total_turnos, [(t.orden, t) for t in datos.turnos], NIVELES)
    db.add(registro)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        previo = db.get(desempeno.Registro, datos.partida)
        if not previo or previo.estudiante_id != usuario or previo.huella != firma:
            raise HTTPException(409, "Historial en conflicto.") from None
    return respuesta


@router.get("")
def perfil(db: DB, sesion: Sesion = Depends(sesion_actual)):
    filas = db.scalars(select(Resultado).where(
        Resultado.estudiante_id == sesion.estudiante_id
    ).order_by(Resultado.fecha.desc(), Resultado.partida)).all()
    return {"puntos": sum(f.puntos_medios for f in filas) / 2,
            "finalizadas": len(filas), "historial": [detalle(f) for f in filas]}
