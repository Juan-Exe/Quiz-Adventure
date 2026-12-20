"""Desde backend: python -m tests.probar_acceso_godot <ejecutable Godot>."""
import subprocess
import sys
from pathlib import Path

from tests.test_acceso import PruebasAcceso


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
        if "--checkpoint" in sys.argv:
            script = "test_checkpoint_cuenta.gd"
            etapas = ["preparar", "recuperar"]
        for etapa in etapas:
            subprocess.run([sys.argv[1], "--headless", "--path", str(juego),
                            "--script", "res://tests/" + script, "--", *args,
                            *([etapa] if etapa else [])], check=True, timeout=90)
    finally:
        PruebasAcceso.tearDownClass()
