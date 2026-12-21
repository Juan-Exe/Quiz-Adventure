"""Servidor local de pruebas: usa las rutas reales y SQLite temporal.

Ejecutar desde backend: python -m tests.fixture_server
Nunca utiliza la sesion de PostgreSQL ni se incluye en la app habitual.
"""
from pathlib import Path
import asyncio
from tempfile import TemporaryDirectory

from fastapi import FastAPI
from fastapi.responses import FileResponse, JSONResponse
from sqlalchemy import create_engine, event
from sqlalchemy.orm import sessionmaker

from app.database import Base, get_db
from app.models import Pregunta, Tema
from app.routes.preguntas import router
from app.checkpoints import router as checkpoint_router
from app.perfil import router as perfil_router
from app.escritas import router as escritas_router
from app.docencia import router as docencia_router
from app.reportes import router as reportes_router
from app.acceso import Estudiante, hasher, router as acceso_router
from app.tutor import router as tutor_router, get_generador

class TutorSimulado:
    origen="simulado"
    def disponible(self):
        return True
    def generar(self,instrucciones,datos,esquema):
        if "pista" in esquema.get("properties",{}):
            return {"pista":"Lee los datos de la pregunta y piensa qué operación relaciona las cantidades antes de elegir."}
        return {"introduccion":"Vamos a revisar lo que hiciste durante esta partida y cómo puedes seguir practicando.",
            "observaciones":[{"turno":t["turno"],"explicacion":"Identificaste correctamente la relación entre los datos." if t["resultado"]=="acierto" else "Revisa la operación entre los datos y contrasta tu procedimiento con las opciones."} for t in datos["turnos"]],
            "recomendaciones":["Explica tu procedimiento antes de elegir una opción."],"cierre":"Sigue practicando con atención a los datos de cada pregunta."}


def crear_fixture(generador=None):
    temporal = TemporaryDirectory(prefix="quiz-fixture-")
    archivo = Path(temporal.name) / "fixture.sqlite"
    engine = create_engine(f"sqlite:///{archivo.as_posix()}", connect_args={"check_same_thread": False})

    @event.listens_for(engine, "connect")
    def configurar(conexion, _):
        conexion.execute("PRAGMA busy_timeout=15000")
        conexion.execute("PRAGMA journal_mode=WAL").fetchone()

    @event.listens_for(engine, "engine_disposed")
    def limpiar(_):
        # tearDownClass llama a dispose tras detener el servidor.
        temporal.cleanup()

    Base.metadata.create_all(engine)
    session = sessionmaker(bind=engine)
    with session() as db:
        # Credenciales sintéticas exclusivas de la regresión local de Godot.
        db.add(Estudiante(nombre="Autor de prueba", correo="fixture@example.org",
                          rol="profesor", clave_hash=hasher.hash("solo-fixture-aislado")))
        db.add(Tema(id=10, competencia_id=2, nombre="Prueba", normalizado="prueba"))
        db.flush()
        for dificultad in ("facil", "intermedio", "dificil", "master"):
            for indice in range(10):
                db.add(Pregunta(tema="prueba", dificultad=dificultad,
                    tema_id=10, estado="publicada", clasificacion="clasificada",
                    capacidad="Sumar", explicacion="Añade una unidad.",
                    enunciado=f"¿Cuánto es {indice} + 1?",
                    respuesta_a=str(indice+1), respuesta_b=str(indice+2),
                    respuesta_c=str(indice+3), respuesta_d=str(indice+4), correcta="a"))
        db.commit()
    app = FastAPI()

    def sesion_prueba():
        with session() as db:
            yield db

    app.dependency_overrides[get_db] = sesion_prueba
    app.include_router(router)
    app.include_router(acceso_router)
    app.include_router(perfil_router)
    app.include_router(escritas_router)
    app.include_router(docencia_router)
    app.include_router(reportes_router)
    app.include_router(checkpoint_router)
    app.include_router(tutor_router)
    tutor=generador if generador is not None else TutorSimulado()
    app.dependency_overrides[get_generador]=lambda:tutor
    estado = {"modo": "normal", "intentos": 0}

    @app.middleware("http")
    async def simular_fallo(request, call_next):
        if request.url.path.startswith("/checkpoint/") and request.method == "PUT":
            if estado["modo"] == "checkpoint_interrumpido":
                return JSONResponse({}, status_code=503)
            if estado["modo"] == "checkpoint_sin_acuse":
                await call_next(request)
                return JSONResponse({}, status_code=503)
        if request.url.path == "/perfil/resultados" and estado["modo"] == "offline":
            return JSONResponse({}, status_code=503)
        if request.url.path.startswith("/tutor"):
            if estado["modo"]=="tutor_no_config":
                return JSONResponse({"disponible":False} if request.url.path.endswith("/estado") else {"detail":"Tutor no disponible"},status_code=200 if request.url.path.endswith("/estado") else 503)
            if request.method=="POST" and estado["modo"]=="tutor_offline":
                return JSONResponse({"detail":"Tutor no disponible"},status_code=503)
            if request.method=="POST" and estado["modo"]=="tutor_json":
                return JSONResponse({})
        if request.method == "POST" and request.url.path.endswith("/responder"):
            estado["intentos"] += 1
        if request.url.path.startswith("/preguntas"):
            if estado["modo"] == "sin_alternativa" and "/aleatoria/" in request.url.path:
                return JSONResponse({"detail": "No hay otra pregunta disponible"}, status_code=404)
            if estado["modo"] == "offline":
                return JSONResponse({"detail": "Servidor temporalmente no disponible"}, status_code=503)
            if estado["modo"] == "json_invalido":
                return JSONResponse({})
            if estado["modo"] == "sin_respuesta":
                await asyncio.sleep(10)
                return JSONResponse({}, status_code=503)
            if "/temas/" in request.url.path and estado["modo"] == "vacio":
                return JSONResponse([])
            if "/temas/" in request.url.path and estado["modo"] == "parcial" and not request.url.path.endswith("/facil"):
                return JSONResponse([])
        return await call_next(request)

    @app.get("/_test/estado")
    def ver_estado():
        return {"aislado": True, **estado}

    @app.post("/_test/estado/{modo}")
    def cambiar_estado(modo: str):
        assert modo in ("checkpoint_interrumpido", "checkpoint_sin_acuse", "normal", "offline", "sin_respuesta", "json_invalido", "largo", "vacio", "parcial", "sin_alternativa", "tutor_no_config", "tutor_offline", "tutor_json")
        estado["modo"] = modo
        if modo == "largo":
            with session() as db:
                for pregunta in db.query(Pregunta):
                    for letra in "abcd":
                        setattr(pregunta, f"respuesta_{letra}", (f"Opción {letra.upper()}: " + "Esta es una respuesta extensa para comprobar su lectura completa en el juego. " * 4)[:255])
                db.commit()
        return {"aislado": True, **estado}

    @app.get("/admin")
    def admin():
        return FileResponse(Path(__file__).parents[1] / "app/static/admin.html")

    return app, engine


if __name__ == "__main__":
    import uvicorn
    fixture, engine = crear_fixture()
    try:
        uvicorn.run(fixture, host="127.0.0.1", port=8001, log_level="warning")
    finally:
        engine.dispose()
