"""Desde backend: python -m tests.probar_acceso_godot <ejecutable Godot>."""
import os
import secrets
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

from tests.test_acceso import PruebasAcceso


def preparar_ranking():
    from sqlalchemy.orm import Session
    from app.acceso import Estudiante, Sesion, huella
    from app.perfil import Resultado
    from app.ranking import router

    PruebasAcceso.server.config.app.include_router(router)
    token = secrets.token_urlsafe(32)
    with Session(PruebasAcceso.engine) as db:
        for i in range(21):
            alumno = Estudiante(nombre=f"Jugador {i:02}", correo=f"r{i}@example.org",
                                clave_hash="inaccesible")
            db.add(alumno)
            db.flush()
            if i == 20:
                db.add(Sesion(estudiante_id=alumno.id, huella=huella(token), vence=int(time.time())+120))
            else:
                db.add(Resultado(estudiante_id=alumno.id, partida=f"{i:032x}", huella="a"*64,
                                 fecha=datetime.now(timezone.utc), desenlace="derrota",
                                 niveles=1, puntos_medios=200 if i < 2 else 180))
        db.commit()
    return token


if __name__ == "__main__":
    PruebasAcceso.setUpClass()
    try:
        puerto = PruebasAcceso.server.servers[0].sockets[0].getsockname()[1]
        juego = Path(__file__).resolve().parents[2] / "game"
        script = "test_acceso.gd"
        args = [str(puerto)]
        if "--perfil" in sys.argv:
            from tests.test_perfil import versiones
            script = "test_perfil.gd"
            args.extend(versiones(PruebasAcceso.engine))
        etapas = [""]
        entorno = os.environ.copy()
        if "--ranking" in sys.argv:
            script = "test_ranking.gd"
            entorno["QA_RANKING_TOKEN"] = preparar_ranking()
        if "--checkpoint" in sys.argv:
            script = "test_checkpoint_cuenta.gd"
            etapas = ["preparar", "recuperar"]
        for etapa in etapas:
            subprocess.run([sys.argv[1], "--headless", "--path", str(juego),
                            "--script", "res://tests/" + script, "--", *args,
                            *([etapa] if etapa else [])], check=True, timeout=90, env=entorno)
    finally:
        PruebasAcceso.tearDownClass()
