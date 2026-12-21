"""Evidencia de respuestas por partida. La clasificación procede de la versión."""
from datetime import datetime, timezone

from fastapi import HTTPException
from sqlalchemy import JSON, Column, DateTime, ForeignKey, Integer, String, select
from sqlalchemy.orm import relationship, selectinload

from .database import Base
from .models import PreguntaVersion


class Registro(Base):
    __tablename__ = "desempeno_partidas"
    partida = Column(String(32), primary_key=True)
    estudiante_id = Column(ForeignKey("estudiantes.id"), nullable=False, index=True)
    fecha = Column(DateTime(timezone=True), nullable=False)
    total = Column(Integer, nullable=False)
    huella = Column(String(64), nullable=False)
    respuestas = relationship("Respuesta", order_by="Respuesta.orden")


class Respuesta(Base):
    __tablename__ = "desempeno_respuestas"
    partida = Column(ForeignKey("desempeno_partidas.partida"), primary_key=True)
    orden = Column(Integer, primary_key=True)
    pregunta_id = Column(Integer, nullable=False)
    version = Column(ForeignKey("preguntas_versiones.id"), nullable=False)
    competencia_id = Column(Integer, nullable=True, index=True)
    dificultad = Column(String(20), nullable=False)
    resultado = Column(String(12), nullable=False)
    seleccion = Column(String(1), nullable=False)
    tiempo_ms = Column(Integer, nullable=False)
    comodines = Column(JSON, nullable=False)
    descartada = Column(ForeignKey("preguntas_versiones.id"), nullable=True)
    original = relationship(PreguntaVersion, foreign_keys=[version], lazy="joined")


def construir(db, estudiante, partida, fecha, firma, total, turnos, niveles):
    registro = Registro(partida=partida, estudiante_id=estudiante, fecha=fecha,
                        total=total, huella=firma)
    ids = {v for _, t in turnos for v in (t.version, t.descartada) if v}
    versiones = {v.id: v.contenido for v in db.scalars(
        select(PreguntaVersion).where(PreguntaVersion.id.in_(ids)))}
    anterior = 0
    for orden, turno in turnos:
        original = versiones.get(turno.version)
        if not anterior < orden <= total or not original or original["dificultad"] != niveles[(orden-1)//5]:
            raise HTTPException(422, "Turno, versión o dificultad inválidos.")
        anterior = orden
        if not turno.seleccion and turno.tiempo != 150:
            raise HTTPException(422, "Tiempo agotado sin completar el límite.")
        resultado = ("tiempo" if not turno.seleccion else
                     "acierto" if turno.seleccion == original["correcta"] else "error")
        usos = turno.comodines
        if usos is None:
            # Los cierres antiguos solo identificaban los efectos aplicados.
            usos = [k for k in ("doble", "escudo") if getattr(turno, k)]
        acierto = resultado == "acierto"
        if turno.doble != (acierto and "doble" in usos) or turno.escudo != (not acierto and "escudo" in usos):
            raise HTTPException(422, "Efectos incompatibles con el resultado.")
        if len(set(usos)) != len(usos) or ("cambiar" in usos) != bool(turno.descartada):
            raise HTTPException(422, "Uso de comodines inconsistente.")
        if turno.descartada:
            otra = versiones.get(turno.descartada)
            if (not otra or otra["id"] == original["id"] or
                    otra["dificultad"] != original["dificultad"] or otra["tema"] != original["tema"]):
                raise HTTPException(422, "La versión descartada no corresponde al cambio.")
        registro.respuestas.append(Respuesta(
            orden=orden, pregunta_id=original["id"], version=turno.version,
            competencia_id=original.get("competencia_id"), dificultad=original["dificultad"],
            resultado=resultado, seleccion=turno.seleccion, tiempo_ms=round(turno.tiempo * 1000),
            comodines=usos, descartada=turno.descartada))
    return registro


def consultar(db, estudiante, modelo_resultado):
    registros = db.scalars(select(Registro).where(Registro.estudiante_id == estudiante)
                           .options(selectinload(Registro.respuestas))).all()
    partidas = []
    for reg in registros:
        turnos = [dict(orden=t.orden, pregunta_id=t.pregunta_id, version=t.version,
                       competencia_nombre=t.original.contenido.get("competencia_nombre"),
                       enunciado=t.original.contenido.get("enunciado"),
                       competencia_id=t.competencia_id, pendiente=t.competencia_id is None,
                       dificultad=t.dificultad, resultado=t.resultado, seleccion=t.seleccion,
                       tiempo=t.tiempo_ms / 1000, comodines=t.comodines, descartada=t.descartada)
                  for t in reg.respuestas]
        partidas.append(dict(partida=reg.partida, fecha=reg.fecha, total=reg.total,
                             parcial=len(turnos) != reg.total, turnos=turnos))
    # Antes de HU-04 solo se conservaba el total de puntos. No inferir turnos.
    anteriores = select(modelo_resultado).where(
        modelo_resultado.estudiante_id == estudiante,
        ~select(Registro.partida).where(Registro.partida == modelo_resultado.partida).exists())
    for fila in db.scalars(anteriores):
        partidas.append(dict(partida=fila.partida, fecha=fila.fecha, total=None, parcial=True, turnos=[]))
    for partida in partidas:
        if partida["fecha"].tzinfo is None:
            partida["fecha"] = partida["fecha"].replace(tzinfo=timezone.utc)
    return {"partidas": sorted(partidas, key=lambda p: (p["fecha"], p["partida"]), reverse=True)}
