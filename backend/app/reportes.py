"""Consultas de solo lectura: una fila por partida y solo turnos observados."""
from collections import Counter, defaultdict
from datetime import datetime, timedelta, timezone
from statistics import mean, median
from typing import Annotated, Literal

from fastapi import APIRouter, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field
from sqlalchemy import select

from . import estadistica
from .acceso import DB, Estudiante, RutaPrivada
from .config_docente import minimo
from .catalogo import CODIGOS, normalizar
from .desempeno import Registro, Respuesta
from .docencia import Docente, Grupo, Id, MiembroGrupo, alumnado, exigir, visibles
from .models import Competencia, RespuestaTutor
from .perfil import Resultado, detalle

router = APIRouter(prefix="/docencia", route_class=RutaPrivada)
AYUDAS = ("mitad", "congelar", "doble", "escudo", "cambiar", "tutor")
COMPETENCIAS = (*CODIGOS, "sin_clasificar")
MES = r"^[0-9]{4}-(0[1-9]|1[0-2])$"
DIA = r"^[0-9]{4}-[0-9]{2}-[0-9]{2}$"


class Ambito(BaseModel):
    model_config = ConfigDict(extra="forbid")
    grupo_id: Id | None = None


class Periodo(Ambito):
    competencia: Literal["LC", "RC", "CE", "CC", "ING"] | None = None
    periodo: str | None = Field(None, pattern=MES)
    desde: str | None = Field(None, pattern=DIA)
    hasta: str | None = Field(None, pattern=DIA)

    def limites(self):
        try:
            if self.desde is None and self.hasta is None:
                if not self.periodo:
                    return None, None
                inicio = fecha(self.periodo+"-01")
                return inicio, siguiente(inicio)
            if not self.periodo and self.desde and self.hasta and self.desde <= self.hasta:
                return fecha(self.desde), fecha(self.hasta)+timedelta(days=1)
        except (ValueError, OverflowError):
            pass
        raise HTTPException(422, "Elige un mes o dos fechas válidas en orden.")


class Pagina(Periodo):
    pagina: int = Field(1, ge=1, le=2147483647)
    tamano: int = Field(20, ge=1, le=100)

    def cortar(self, filas):
        inicio = (self.pagina-1)*self.tamano
        return dict(pagina=self.pagina, tamano=self.tamano, total=len(filas),
                    items=filas[inicio:inicio+self.tamano])


class Busqueda(Pagina):
    buscar: str = Field("", max_length=60)


def fecha(dia):
    return datetime.fromisoformat(dia).replace(tzinfo=timezone.utc)


def siguiente(mes):
    return (mes+timedelta(days=32)).replace(day=1)


def utc(valor):
    return valor.astimezone(timezone.utc) if valor.tzinfo else valor.replace(tzinfo=timezone.utc)


def partidas(db, ids, limites, competencia=None):
    """Sin joins multiplicativos entre puntos, grupos y respuestas."""
    inicio, fin = limites
    datos = {}
    for modelo in (Resultado, Registro):
        consulta = select(modelo).where(modelo.estudiante_id.in_(ids))
        if inicio:
            consulta = consulta.where(modelo.fecha >= inicio, modelo.fecha < fin)
        for fila in db.scalars(consulta):
            clave = (fila.estudiante_id, fila.partida)
            p = datos.setdefault(clave, dict(partida=fila.partida, fecha=utc(fila.fecha),
                                            total=None, turnos=[], acredita_puntos=False))
            if modelo is Resultado:
                p.update(detalle(fila), acredita_puntos=True)
                p["fecha"] = utc(fila.fecha)
            else:
                p["total"] = fila.total
    r = Respuesta
    consulta = (select(Registro.estudiante_id, r.partida, r.orden, r.pregunta_id, r.version,
                       r.dificultad, r.resultado, r.tiempo_ms, r.comodines, Competencia.codigo)
                .join_from(Registro, r, Registro.partida == r.partida)
                .outerjoin(Competencia, Competencia.id == r.competencia_id)
                .where(Registro.estudiante_id.in_(ids)).order_by(r.partida, r.orden))
    if inicio:
        consulta = consulta.where(Registro.fecha >= inicio, Registro.fecha < fin)
    for t in db.execute(consulta):
        p = datos.get((t.estudiante_id, t.partida))
        if p:
            p["turnos"].append(dict(partida=t.partida, orden=t.orden, pregunta_id=t.pregunta_id,
                                    version=t.version, dificultad=t.dificultad, resultado=t.resultado,
                                    tiempo_ms=t.tiempo_ms, comodines=t.comodines,
                                    competencia=t.codigo or "sin_clasificar"))
    por_cuenta = defaultdict(list)
    for (cuenta, _), p in datos.items():
        p["parcial"] = p["total"] != len(p["turnos"])
        if competencia:
            p["turnos"] = [t for t in p["turnos"] if t["competencia"] == competencia]
            if not p["turnos"]:
                continue
        for turno in p["turnos"]:
            turno["parcial"] = p["parcial"]
        por_cuenta[cuenta].append(p)
    for filas in por_cuenta.values():
        filas.sort(key=lambda p: (p["fecha"], p["partida"]), reverse=True)
    return por_cuenta


def turnos(filas):
    return [t for p in filas for t in p["turnos"]]


def resumen(filas):
    puntos = [p["puntaje"] for p in filas if p["acredita_puntos"]]
    return dict(puntos_acumulados=dict(valor=sum(puntos), disponible=bool(puntos),
                                       motivo=None if puntos else "sin_partidas_finalizadas"),
                partidas_finalizadas=len(puntos), actividad_reciente=filas[0]["fecha"] if filas else None,
                evidencia=dict(partidas=len(filas), respuestas=sum(len(p["turnos"]) for p in filas),
                               parciales=sum(p["parcial"] for p in filas)))


def indicadores(ts):
    resultados = Counter(t["resultado"] for t in ts)
    tiempos = [t["tiempo_ms"] for t in ts]
    return dict(total=len(ts), disponible=bool(ts), motivo=None if ts else "sin_observaciones",
                n_preguntas=len({t["pregunta_id"] for t in ts}), n_respuestas=len(ts),
                n_partidas=len({t["partida"] for t in ts}), n_parciales=sum(t["parcial"] for t in ts),
                aciertos=resultados["acierto"], errores=resultados["error"], tiempos_agotados=resultados["tiempo"],
                porcentaje_aciertos=100*resultados["acierto"]/len(ts) if ts else None,
                tiempo_promedio_s=mean(tiempos)/1000 if ts else None,
                tiempo_mediana_s=median(tiempos)/1000 if ts else None,
                tiempo_min_s=min(tiempos)/1000 if ts else None,
                tiempo_max_s=max(tiempos)/1000 if ts else None)


def ayudas(ts):
    usos = Counter(item for t in ts for item in t["comodines"])
    con = sum(bool(t["comodines"]) for t in ts)
    return dict(con_ayuda=con, sin_ayuda=len(ts)-con, por_tipo={k: usos[k] for k in AYUDAS})


def seleccion(db, actor, grupo_id, estudiante_id):
    consulta = alumnado(db, actor, grupo_id)
    if estudiante_id is not None:
        return [exigir(db.execute(consulta.where(Estudiante.id == estudiante_id)).first())]
    return db.execute(consulta).all()


@router.get("/estudiantes")
def listado(db: DB, actor: Docente, f: Annotated[Busqueda, Query()]):
    consulta = alumnado(db, actor, f.grupo_id)
    texto = normalizar(f.buscar)
    pagina = f.cortar([dict(id=i, nombre=n, grupos=[]) for i, n in db.execute(consulta)
                       if texto in normalizar(n)])
    alumnos = {a["id"]: a for a in pagina["items"]}
    grupos = visibles(actor).with_only_columns(Grupo.id, Grupo.nombre, MiembroGrupo.estudiante_id).join_from(
        Grupo, MiembroGrupo, Grupo.id == MiembroGrupo.grupo_id).where(MiembroGrupo.estudiante_id.in_(alumnos.keys()))
    for i, nombre, alumno in db.execute(grupos):
        if f.grupo_id is None or i == f.grupo_id:
            alumnos[alumno]["grupos"].append(dict(id=i, nombre=nombre))
    datos = partidas(db, list(alumnos), f.limites(), f.competencia)
    for i, alumno in alumnos.items():
        alumno.update(resumen(datos[i]))
    return dict(**pagina, filtros=f.model_dump())


@router.get("/estudiantes/{estudiante_id}")
def ficha(estudiante_id: Id, db: DB, actor: Docente, f: Annotated[Pagina, Query()]):
    alumno, = seleccion(db, actor, f.grupo_id, estudiante_id)
    filas = partidas(db, [alumno.id], f.limites(), f.competencia)[alumno.id]
    ts = turnos(filas)
    return dict(estudiante=dict(id=alumno.id, nombre=alumno.nombre), filtros=f.model_dump(),
                resumen=resumen(filas), respuestas=indicadores(ts), ayudas=ayudas(ts),
                por_competencia={c: indicadores([t for t in ts if t["competencia"] == c])
                                 for c in COMPETENCIAS if not f.competencia or c == f.competencia},
                historial=f.cortar(filas))


class Comparacion(Periodo):
    variable: Literal["puntaje", "aciertos", "tiempo"]


VARIABLES = {
    "puntaje": ("Puntaje de partida", "puntos", "Promedio de partidas finalizadas por estudiante."),
    "aciertos": ("Aciertos", "%", "Aciertos sobre todos los turnos observados, incluidos los tiempos agotados."),
    "tiempo": ("Tiempo de respuesta", "s", "Promedio por estudiante. Los tiempos agotados cuentan como 150 s."),
}


def redondear(valor):
    return round(valor, 4) if isinstance(valor, float) else valor


@router.get("/estadisticas")
def comparar(db: DB, actor: Docente, f: Annotated[Comparacion, Query()]):
    if f.competencia and f.variable == "puntaje":
        raise HTTPException(422, "El puntaje corresponde a toda la partida. Quita el filtro de competencia.")
    alumnos = seleccion(db, actor, f.grupo_id, None)
    datos = partidas(db, [a.id for a in alumnos], f.limites(), f.competencia)
    estudiantes = []
    for alumno in alumnos:
        filas = datos[alumno.id]
        if f.variable == "puntaje":
            puntos = [p["puntaje"] for p in filas if p["acredita_puntos"]]
            valor = mean(puntos) if puntos else None
            evidencia = dict(partidas=len(puntos))
        else:
            ts = turnos(filas)
            obs = indicadores(ts)
            valor = obs["porcentaje_aciertos" if f.variable == "aciertos" else "tiempo_promedio_s"]
            evidencia = dict(respuestas=len(ts), preguntas=obs["n_preguntas"], parciales=obs["n_parciales"],
                             sin_clasificar=sum(t["competencia"] == "sin_clasificar" for t in ts))
        estudiantes.append(dict(id=alumno.id, nombre=alumno.nombre, valor=valor, evidencia=evidencia))
    grupo = estadistica.resumen([a["valor"] for a in estudiantes if a["valor"] is not None])
    umbral = minimo()
    motivo = estadistica.motivo_grupo(grupo, umbral)
    for a in estudiantes:
        a["z"] = redondear(estadistica.z(a["valor"], grupo, umbral))
        a["motivo_sin_z"] = motivo if a["valor"] is not None else "sin_observaciones"
        a["valor"] = redondear(a["valor"])
    nombre, unidad, descripcion = VARIABLES[f.variable]
    salida = {k: redondear(v) for k, v in grupo.items()}
    salida.update(modas=list(map(redondear, grupo["modas"])), suficiente=motivo is None, motivo=motivo)
    return dict(**salida, estudiantes=estudiantes, filtros=f.model_dump(), minimo_observaciones=umbral,
                variable=dict(codigo=f.variable, nombre=nombre, unidad=unidad, descripcion=descripcion),
                desviacion="poblacional (ddof=0)",
                formula_z="z = (valor del estudiante − media del grupo) / desviación estándar del grupo",
                advertencia="Puntuación interna. No equivale al resultado oficial del ICFES.")


class Seguimiento(Ambito):
    estudiante_id: Id | None = None
    desde: str = Field(pattern=MES)
    hasta: str = Field(pattern=MES)

    def meses(self):
        try:
            inicio, ultimo = fecha(self.desde+"-01"), fecha(self.hasta+"-01")
            meses = []
            cursor = inicio
            while cursor <= ultimo and len(meses) < 24:
                meses.append(cursor.isoformat()[:7])
                cursor = siguiente(cursor)
            if meses and cursor > ultimo:
                return meses, (inicio, cursor)
        except (ValueError, OverflowError):
            pass
        raise HTTPException(422, "Elige de 1 a 24 meses consecutivos en orden.")


def evolucion(actual, anterior, umbral):
    resultado = dict(delta_porcentaje_aciertos=None, tendencia=None, motivo_tendencia=None)
    if not anterior or not anterior["total"]:
        resultado["motivo_tendencia"] = "sin_observaciones_anteriores"
    elif min(actual["total"], anterior["total"]) < umbral:
        resultado["motivo_tendencia"] = "observaciones_insuficientes"
    else:
        delta = actual["porcentaje_aciertos"]-anterior["porcentaje_aciertos"]
        resultado.update(delta_porcentaje_aciertos=redondear(delta),
                         tendencia="mejora" if delta > 0 else "bajada" if delta < 0 else "estable")
    return resultado


def orientaciones(db, propietarios):
    if not propietarios:
        return []
    consulta = (select(RespuestaTutor).where(RespuestaTutor.id.in_(propietarios.keys()))
                .order_by(RespuestaTutor.created_at.desc(), RespuestaTutor.id))
    salida = []
    for fila in db.scalars(consulta):
        alumno, partida = propietarios[fila.id]
        contenido = fila.contenido
        if contenido.get("sesion") == partida and contenido.get("texto"):
            salida.append(dict(estudiante_id=alumno, partida=partida, creado_en=utc(fila.created_at),
                               origen=contenido.get("origen"), parcial=contenido.get("parcial", False),
                               texto=contenido["texto"]))
    return salida


@router.get("/seguimiento")
def seguimiento(db: DB, actor: Docente, f: Annotated[Seguimiento, Query()]):
    meses, limites = f.meses()
    alumnos = seleccion(db, actor, f.grupo_id, f.estudiante_id)
    datos = partidas(db, [a.id for a in alumnos], limites)
    segmentos = defaultdict(list)
    propietarios = {}
    for alumno, filas in datos.items():
        for p in filas:
            mes = p["fecha"].isoformat()[:7]
            propietarios[p["partida"]+":resumen"] = (alumno, p["partida"])
            for t in p["turnos"]:
                segmentos[t["competencia"], mes].append(t)
    umbral = minimo()
    series = {}
    for codigo in COMPETENCIAS:
        serie = []
        for mes in meses:
            ts = segmentos[codigo, mes]
            actual = indicadores(ts)
            actual.update(evolucion(actual, serie[-1] if serie else None, umbral))
            actual.update(periodo=mes, por_comodin=ayudas(ts)["por_tipo"],
                          con_ayuda=indicadores([t for t in ts if t["comodines"]]),
                          sin_ayuda=indicadores([t for t in ts if not t["comodines"]]))
            serie.append(actual)
        series[codigo] = serie
    return dict(filtros=f.model_dump(), periodos=meses, por_competencia=series,
                minimo_observaciones=umbral, orientacion_tutor=orientaciones(db, propietarios),
                advertencia="Evolución descriptiva. Un acierto aislado no demuestra dominio.",
                etiqueta_tutor="Orientación generada por IA; no es calificación ni diagnóstico")
