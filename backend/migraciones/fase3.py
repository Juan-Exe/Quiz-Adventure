"""Migración aditiva PostgreSQL 16. Desde backend: python -m migraciones.fase3 --dry-run"""
import argparse
from datetime import datetime, timezone
from pathlib import Path
import subprocess


CONTROL = """
SELECT (SELECT count(*) FROM preguntas) preguntas,
       (SELECT count(*) FROM preguntas_versiones) versiones,
       (SELECT count(*) FROM competencias) competencias,
       (SELECT count(*) FROM temas) temas,
       (SELECT count(*) FROM criterios_rubrica) criterios,
       (SELECT count(*) FROM entregas_texto) entregas,
       (SELECT count(*) FROM preguntas WHERE dificultad='master'
        AND clasificacion='pendiente_revision') master_pendientes;
SELECT rol, count(*) FROM estudiantes GROUP BY rol;
SELECT to_regclass('grupos'), to_regclass('miembros_grupo');
"""
DDL = """
BEGIN;
SET LOCAL lock_timeout = '5s';
CREATE TABLE IF NOT EXISTS grupos (
    id SERIAL PRIMARY KEY,
    nombre VARCHAR(80) NOT NULL CHECK (trim(nombre) <> ''),
    docente_id INTEGER NOT NULL REFERENCES estudiantes(id) ON DELETE RESTRICT,
    creado_en TIMESTAMPTZ NOT NULL DEFAULT now(),
    UNIQUE(docente_id, nombre)
);
CREATE TABLE IF NOT EXISTS miembros_grupo (
    grupo_id INTEGER REFERENCES grupos(id) ON DELETE CASCADE,
    estudiante_id INTEGER REFERENCES estudiantes(id) ON DELETE RESTRICT,
    PRIMARY KEY(grupo_id, estudiante_id)
);
CREATE INDEX IF NOT EXISTS ix_grupos_docente_id ON grupos(docente_id);
CREATE INDEX IF NOT EXISTS ix_miembros_grupo_estudiante_id ON miembros_grupo(estudiante_id);
CREATE INDEX IF NOT EXISTS ix_resultados_partida_fecha ON resultados_partida(fecha);
CREATE INDEX IF NOT EXISTS ix_desempeno_partidas_fecha ON desempeno_partidas(fecha);
SELECT (SELECT count(*) FROM grupos) grupos, (SELECT count(*) FROM miembros_grupo) miembros;
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--contenedor")
    args = parser.parse_args()
    docker = []
    if args.contenedor:
        docker = ["docker", "exec", "-i", args.contenedor]
        puertos = subprocess.check_output(["docker", "port", args.contenedor, "5432/tcp"], text=True)
        if not any(line.endswith(":5433") for line in puertos.splitlines()):
            raise SystemExit("El contenedor no publica PostgreSQL en 5433.")

    def comando(*programa):
        if docker:
            return docker + ["sh", "-c", 'exec "$@" -U "$POSTGRES_USER" -d "$POSTGRES_DB"',
                             "sh", *programa]
        return [*programa, "-h", "127.0.0.1", "-p", "5433"]

    psql = comando("psql", "-X", "-v", "ON_ERROR_STOP=1")
    previo = "SELECT current_setting('server_version_num')::int / 10000, to_regclass('public.preguntas_versiones');"
    if subprocess.check_output(psql + ["-At"], input=previo.encode()).strip() != b"16|preguntas_versiones":
        raise SystemExit("Se requiere PostgreSQL 16 con fase 2.")
    if not args.dry_run:
        fecha = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
        ruta = Path.home() / f"quiz-pre-fase3-{fecha}.dump"
        with ruta.open("xb") as salida:
            subprocess.run(comando("pg_dump", "-Fc"), stdout=salida, check=True)
        with ruta.open("rb") as entrada:
            subprocess.run(docker + ["pg_restore", "-l"], stdin=entrada,
                           stdout=subprocess.DEVNULL, check=True)
        print("Respaldo verificado:", ruta.name, ruta.stat().st_size, flush=True)
    sql = CONTROL + DDL + ("ROLLBACK;" if args.dry_run else "COMMIT;") + CONTROL
    subprocess.run(psql, input=sql.encode(), check=True)


if __name__ == "__main__":
    main()
