from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

Dificultad = Literal["facil", "intermedio", "dificil", "master"]
Opcion = Literal["a", "b", "c", "d"]


class PreguntaBase(BaseModel):
    tema: str = Field(min_length=1, max_length=100)
    enunciado: str = Field(min_length=1)
    respuesta_a: str = Field(min_length=1, max_length=255)
    respuesta_b: str = Field(min_length=1, max_length=255)
    respuesta_c: str = Field(min_length=1, max_length=255)
    respuesta_d: str = Field(min_length=1, max_length=255)
    correcta: Opcion
    dificultad: Dificultad


class PreguntaEscritura(PreguntaBase):
    @field_validator("tema", "enunciado", "respuesta_a", "respuesta_b", "respuesta_c", "respuesta_d", mode="before")
    @classmethod
    def limpiar_texto(cls, valor):
        return valor.strip() if isinstance(valor, str) else valor

    @model_validator(mode="after")
    def opciones_distintas(self):
        opciones = [getattr(self, f"respuesta_{letra}") for letra in "abcd"]
        normalizadas = [" ".join(texto.casefold().split()) for texto in opciones]
        if len(set(normalizadas)) != 4:
            raise ValueError("Las cuatro opciones de respuesta deben ser distintas")
        return self


class PreguntaCreate(PreguntaEscritura):
    pass


class PreguntaUpdate(PreguntaEscritura):
    pass


class Pregunta(PreguntaBase):
    model_config = ConfigDict(from_attributes=True)

    id: int
    created_at: datetime


class PreguntaParaJugar(BaseModel):
    """Vista de la pregunta sin revelar la respuesta correcta."""

    id: int
    tema: str
    dificultad: Dificultad
    enunciado: str
    respuestas: dict[Opcion, str]
    version: str


class RespuestaIntento(BaseModel):
    opcion: Opcion
    version: str | None = Field(default=None,pattern=r"^[a-f0-9]{32}$")


class ResultadoIntento(BaseModel):
    correcta: bool
    opcion_correcta: Opcion


class AyudaMitad(BaseModel):
    id: int
    opciones_eliminadas: list[Opcion] = Field(min_length=2, max_length=2)
