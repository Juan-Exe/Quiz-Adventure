from sqlalchemy import Column, DateTime, ForeignKey, Integer, String, Text, JSON, func
from sqlalchemy.orm import relationship

from .database import Base


class Competencia(Base):
    __tablename__ = "competencias"
    id = Column(Integer, primary_key=True)
    codigo = Column(String(4), unique=True, nullable=False)
    nombre = Column(String(80), unique=True, nullable=False)


class Tema(Base):
    __tablename__ = "temas"
    id = Column(Integer, primary_key=True)
    competencia_id = Column(ForeignKey("competencias.id"), nullable=False)
    competencia = relationship(Competencia)
    nombre = Column(String(100), nullable=False)
    normalizado = Column(String(100), nullable=False, unique=True)


class Pregunta(Base):
    __tablename__ = "preguntas"

    id = Column(Integer, primary_key=True, index=True)
    tema = Column(String(100), nullable=False, index=True)
    tema_id = Column(ForeignKey("temas.id"), index=True)
    categoria = relationship(Tema)
    estado = Column(String(16), nullable=False, server_default="borrador")
    clasificacion = Column(String(24), nullable=False, server_default="pendiente_revision")
    capacidad = Column(Text)
    explicacion = Column(Text)
    tipo = Column(String(24), nullable=False, server_default="seleccion_multiple")
    rubrica_id = Column(ForeignKey("rubricas.id"))

    @property
    def competencia_id(self):
        return self.categoria.competencia_id if self.categoria else None

    @property
    def competencia(self):
        return self.categoria.competencia.codigo if self.categoria else None

    enunciado = Column(Text, nullable=False)
    respuesta_a = Column("respuestaA", String(255), nullable=False)
    respuesta_b = Column("respuestaB", String(255), nullable=False)
    respuesta_c = Column("respuestaC", String(255), nullable=False)
    respuesta_d = Column("respuestaD", String(255), nullable=False)
    correcta = Column(String(1), nullable=False)
    dificultad = Column(String(20), nullable=False, index=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class PreguntaVersion(Base):
    __tablename__ = "preguntas_versiones"
    id = Column(String(32), primary_key=True)
    huella = Column(String(64), unique=True, nullable=False)
    contenido = Column(JSON, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())


class RespuestaTutor(Base):
    __tablename__ = "respuestas_tutor"
    id = Column(String(100), primary_key=True)
    huella = Column(String(64), nullable=False)
    contenido = Column(JSON, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
