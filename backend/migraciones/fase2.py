"""Desde backend: python -m migraciones.fase2 [--dry-run]. Usa psql local o Docker."""
import argparse
import subprocess


SQL = """
BEGIN;
SET LOCAL lock_timeout = '5s';
LOCK TABLE preguntas IN SHARE ROW EXCLUSIVE MODE;
ALTER TABLE estudiantes ADD COLUMN IF NOT EXISTS rol VARCHAR(12)
    NOT NULL DEFAULT 'estudiante' CHECK (rol IN ('estudiante','profesor','admin'));

CREATE TABLE IF NOT EXISTS competencias (
    id INTEGER PRIMARY KEY,
    codigo VARCHAR(4) UNIQUE NOT NULL CHECK (codigo IN ('LC','RC','CC','CE','ING')),
    nombre VARCHAR(80) UNIQUE NOT NULL
);
INSERT INTO competencias (id,codigo,nombre) VALUES
    (1,'LC','Lectura Crítica'), (2,'RC','Razonamiento Cuantitativo'),
    (3,'CC','Competencias Ciudadanas'), (4,'CE','Comunicación Escrita'), (5,'ING','Inglés')
ON CONFLICT (id) DO NOTHING;
CREATE TABLE IF NOT EXISTS temas (
    id INTEGER PRIMARY KEY,
    competencia_id INTEGER NOT NULL REFERENCES competencias(id),
    nombre VARCHAR(100) NOT NULL,
    normalizado VARCHAR(100) UNIQUE NOT NULL
);
INSERT INTO temas (id,competencia_id,nombre,normalizado) VALUES
    (1,2,'Aritmética','aritmetica'), (2,2,'Álgebra','algebra'),
    (3,2,'Estadística','estadistica'), (4,2,'Geometría','geometria'),
    (5,2,'Proporcionalidad','proporcionalidad'), (6,1,'Comprensión lectora','comprension lectora'),
    (7,3,'Convivencia','convivencia'), (8,4,'Argumentación','argumentacion'),
    (9,5,'Comprensión en inglés','comprension en ingles')
ON CONFLICT (id) DO NOTHING;
ALTER TABLE preguntas
    ADD COLUMN IF NOT EXISTS tema_id INTEGER REFERENCES temas(id),
    ADD COLUMN IF NOT EXISTS explicacion TEXT,
    ADD COLUMN IF NOT EXISTS capacidad TEXT,
    ADD COLUMN IF NOT EXISTS tipo VARCHAR(24) NOT NULL DEFAULT 'seleccion_multiple'
        CHECK (tipo IN ('seleccion_multiple','respuesta_abierta')),
    ADD COLUMN IF NOT EXISTS estado VARCHAR(16)
        CHECK (estado IN ('borrador','publicada','inactiva')),
    ADD COLUMN IF NOT EXISTS clasificacion VARCHAR(24) NOT NULL DEFAULT 'pendiente_revision'
        CHECK (clasificacion IN ('clasificada','pendiente_revision'));
-- Solo las filas previas a la primera migración tienen estado nulo.
UPDATE preguntas AS p SET tema_id=t.id, clasificacion='clasificada',
    capacidad='Resolver problemas de ' || t.nombre
FROM temas AS t
WHERE p.estado IS NULL AND t.competencia_id=2
    AND translate(lower(trim(p.tema)), 'áéíóúüñ', 'aeiouun')=t.normalizado;
UPDATE preguntas SET estado='publicada' WHERE estado IS NULL;
ALTER TABLE preguntas ALTER COLUMN estado SET NOT NULL,
    ALTER COLUMN estado SET DEFAULT 'borrador';
CREATE INDEX IF NOT EXISTS ix_preguntas_tema_id ON preguntas(tema_id);
CREATE TABLE IF NOT EXISTS rubricas (
    id INTEGER PRIMARY KEY, formato TEXT NOT NULL, procedimiento TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS criterios_rubrica (
    rubrica_id INTEGER REFERENCES rubricas(id), orden INTEGER,
    descripcion TEXT NOT NULL, PRIMARY KEY (rubrica_id, orden)
);
WITH nueva AS (
    INSERT INTO rubricas VALUES (1,'Texto argumentativo',
        'Un autor lee el texto, valora cada criterio de 0 (ausente) a 3 (logrado) y entrega comentarios.')
    ON CONFLICT DO NOTHING RETURNING id
)
INSERT INTO criterios_rubrica
SELECT nueva.id, c.orden, c.descripcion FROM nueva CROSS JOIN (VALUES
    (1,'Formula una tesis clara.'),(2,'Sustenta la tesis con razones y ejemplos.'),
    (3,'Organiza las ideas con coherencia y usa el lenguaje con precisión.')
) AS c(orden,descripcion);
ALTER TABLE preguntas ADD COLUMN IF NOT EXISTS rubrica_id INTEGER REFERENCES rubricas(id);
CREATE TABLE IF NOT EXISTS entregas_texto (
    id SERIAL PRIMARY KEY, estudiante_id INTEGER NOT NULL REFERENCES estudiantes(id),
    pregunta_id INTEGER NOT NULL REFERENCES preguntas(id), rubrica_id INTEGER NOT NULL REFERENCES rubricas(id),
    actividad JSON NOT NULL, texto TEXT NOT NULL, estado VARCHAR(12) NOT NULL DEFAULT 'pendiente'
        CHECK (estado IN ('pendiente','revisada')),
    revisor_id INTEGER REFERENCES estudiantes(id), revision JSON,
    fecha TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_entregas_texto_estudiante_id ON entregas_texto(estudiante_id);
CREATE INDEX IF NOT EXISTS ix_entregas_texto_pregunta_id ON entregas_texto(pregunta_id);
SELECT estado, clasificacion, dificultad, count(*) FROM preguntas GROUP BY 1,2,3 ORDER BY 1,2,3;
SELECT id AS sin_explicacion FROM preguntas WHERE nullif(trim(explicacion),'') IS NULL ORDER BY id;
SELECT id, enunciado FROM preguntas WHERE clasificacion='pendiente_revision' ORDER BY id;
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--contenedor", help="Contenedor PostgreSQL del proyecto")
    args = parser.parse_args()
    cmd = ["psql", "-X", "-v", "ON_ERROR_STOP=1", "-P", "pager=off"]
    if args.contenedor:
        cmd = ["docker", "exec", "-i", "-e", "PGCLIENTENCODING=UTF8", args.contenedor,
               "sh", "-c", 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"']
    sql = SQL + ("ROLLBACK;" if args.dry_run else "COMMIT;")
    subprocess.run(cmd, input=sql.encode("utf-8"), check=True)


if __name__ == "__main__":
    main()
