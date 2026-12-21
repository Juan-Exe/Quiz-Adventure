import hashlib
import json
import uuid
from sqlalchemy.exc import IntegrityError
from .models import PreguntaVersion


def versionar(db, pregunta):
    contenido = dict(id=pregunta.id, tema=pregunta.tema, dificultad=pregunta.dificultad,
        tema_id=pregunta.tema_id, competencia_id=pregunta.competencia_id,
        competencia_nombre=pregunta.categoria.competencia.nombre if pregunta.categoria else None,
        capacidad=pregunta.capacidad, tipo=pregunta.tipo, explicacion=pregunta.explicacion,
        enunciado=pregunta.enunciado, correcta=pregunta.correcta,
        respuestas={letra: getattr(pregunta, f"respuesta_{letra}") for letra in "abcd"})
    huella = hashlib.sha256(json.dumps(contenido, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
    existente = db.query(PreguntaVersion).filter_by(huella=huella).first()
    if existente:
        return existente.id
    nueva = PreguntaVersion(id=uuid.uuid4().hex, huella=huella, contenido=contenido)
    db.add(nueva)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        return db.query(PreguntaVersion).filter_by(huella=huella).one().id
    return nueva.id
