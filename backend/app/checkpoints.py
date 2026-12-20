"""Un checkpoint activo por estudiante. Solo la sesión identifica a su dueño."""
import json
from collections import Counter

from fastapi import APIRouter, Depends, HTTPException
from pydantic import Field, ValidationError
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm.exc import StaleDataError

from .acceso import DB, RutaPrivada, Sesion, sesion_actual
from .desempeno import Registro
from .perfil import (Checkpoint, Datos, NIVELES, Resultado, TIENDA, exigir,
                     reconstruir, verificar)

router = APIRouter(prefix="/checkpoint", route_class=RutaPrivada)
CONFLICTO = "El guardado cambió o la partida ya se cerró. Vuelve al menú."


class Guardar(Datos):
    revision: int = Field(ge=0)
    datos: dict


def validar(db, d):
    exigir(len(json.dumps(d, ensure_ascii=False).encode()) <= 1048576)
    exigir(set(d) == {"sesion", "bloques", "dificultad", "vida", "aciertos_bloque",
                       "fallos_bloque", "fallos", "lentas", "respondidas", "resultados",
                       "usadas", "economia", "inventario", "efectos_pendientes", "historial"})
    n = len(d["historial"])
    exigir(n in (5, 10, 15) and n == d["respondidas"])
    exigir(d["bloques"] == list(NIVELES[:n // 5]) and d["dificultad"] == d["bloques"][-1])
    exigir(isinstance(d["usadas"], dict) and all(isinstance(v, list) and all(
        type(i) in (int, float) and 0 < i <= 2147483647 and i == int(i) for i in v) for v in d["usadas"].values()))
    parcial = reconstruir(d)
    libro, vida, compras, usados, versiones = verificar(db, parcial, parcial=True)
    exigir(d["vida"] == vida)
    resultados, lentas, consumos = [], 0, Counter()
    for i, t in enumerate(d["historial"]):
        exigir(t["orden"] == i + 1 and isinstance(t["comodines"], list)
               and isinstance(t["descartadas"], list) and len(t["descartadas"]) <= 1)
        exigir(not t["descartadas"] and "cambiar" not in t["comodines"])
        original = versiones[t["pregunta"]["version"]]
        acierto = t["seleccion"] == original["correcta"]
        motivo = "acierto" if acierto else ("error" if t["seleccion"] else "tiempo")
        exigir(t["motivo"] == motivo)
        resultados.append(acierto)
        lentas += int(acierto and parcial.turnos[i].tiempo > 75)
        consumos.update(t["comodines"])
    exigir(d["resultados"] == resultados and d["fallos"] == resultados.count(False))
    exigir(d["fallos_bloque"] == resultados[-5:].count(False) and
           d["aciertos_bloque"] == resultados[-5:].count(True) and d["lentas"] == lentas)
    exigir(set(d["inventario"]) == set(TIENDA) and set(consumos) <= set(TIENDA))
    exigir(set(d["efectos_pendientes"]) == {"doble", "escudo"})
    for item in TIENDA:
        cantidad = compras[item]
        if item in ("escudo", "doble"):
            activo = d["efectos_pendientes"][item]
            exigir(type(activo) is bool)
            gasto = usados[item] + int(activo)
        else:
            gasto = cantidad if item == "corazon" else consumos[item]
        exigir(gasto <= cantidad and d["inventario"][item] == {
            "comprados": cantidad, "disponibles": cantidad - gasto, "usados": gasto})
    # Verificar la secuencia del libro y su saldo, sin acreditar nada al perfil.
    exigir(len(libro) == len(d["economia"]))
    p = s = 0
    for m, (evento, puntos, saldo, cambio) in zip(d["economia"], libro):
        exigir(m["id"] == evento and isinstance(m["motivo"], str))
        exigir(m["puntos_medios"] == puntos and m["saldo_monedas"] == saldo)
        exigir(m["delta_puntos_medios"] == puntos - p and m["delta_saldo_monedas"] == saldo - s)
        exigir(m["cambio_monedas"] == cambio)
        p, s = puntos, saldo
        if evento.startswith("compra:"):
            exigir(m["motivo"] == "compra_" + evento.split(":")[1])


def confirmar(db):
    try:
        db.commit()
    except (IntegrityError, StaleDataError):
        db.rollback()
        raise HTTPException(409, CONFLICTO) from None


@router.get("")
def consultar(db: DB, sesion: Sesion = Depends(sesion_actual)):
    fila = db.scalar(select(Checkpoint).where(Checkpoint.activa == sesion.estudiante_id))
    return {"revision": fila.revision, "datos": fila.datos} if fila else {"revision": 0, "datos": {}}


@router.put("/{partida}")
def guardar(partida: str, entrada: Guardar, db: DB, sesion: Sesion = Depends(sesion_actual)):
    usuario = sesion.estudiante_id
    d = entrada.datos
    exigir(len(partida) == 32 and all(c in "0123456789abcdef" for c in partida)
           and d.get("sesion") == partida)
    fila = db.get(Checkpoint, partida, with_for_update=True)
    if db.get(Resultado, partida) or db.get(Registro, partida) or (fila and fila.activa != usuario):
        raise HTTPException(409, CONFLICTO)
    if fila and fila.datos == d:
        return {"revision": fila.revision}
    if (fila.revision if fila else 0) != entrada.revision:
        raise HTTPException(409, CONFLICTO)
    try:
        validar(db, d)
        if fila:
            for campo in ("historial", "economia"):
                previo = fila.datos[campo]
                exigir(d[campo][:len(previo)] == previo)
    except (KeyError, ValueError, TypeError, IndexError, AttributeError, ValidationError):
        raise HTTPException(422, "Checkpoint incompleto o dañado.") from None
    if not fila:
        fila = Checkpoint(partida=partida, estudiante_id=usuario, activa=usuario)
        db.add(fila)
    fila.datos = d
    confirmar(db)
    return {"revision": fila.revision}


@router.delete("/{partida}")
def descartar(partida: str, revision: int, db: DB, sesion: Sesion = Depends(sesion_actual)):
    fila = db.get(Checkpoint, partida, with_for_update=True)
    if not fila or fila.estudiante_id != sesion.estudiante_id:
        raise HTTPException(404, "No existe ese guardado.")
    if fila.activa is not None:
        if fila.revision != revision:
            raise HTTPException(409, CONFLICTO)
        fila.cerrar()
        confirmar(db)
    return {"revision": 0}
