from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator

Dificultad = Literal["facil", "intermedio", "dificil", "master"]
Opcion = Literal["a", "b", "c", "d"]


class PreguntaBase(BaseModel):
    competencia: Literal["LC", "RC", "CC", "CE", "ING"] | None
    tema_id: int | None
    enunciado: str = ""
    respuesta_a: str = Field(default="", max_length=255)
    respuesta_b: str = Field(default="", max_length=255)
    respuesta_c: str = Field(default="", max_length=255)
    respuesta_d: str = Field(default="", max_length=255)
    correcta: Opcion | Literal[""] = ""
    explicacion: str | None = None
    capacidad: str | None = None
    tipo: Literal["seleccion_multiple","respuesta_abierta"] = "seleccion_multiple"
    rubrica_id: int | None = Field(default=None, strict=True, gt=0)
    dificultad: Dificultad


class PreguntaEscritura(PreguntaBase):
    model_config = ConfigDict(extra="forbid")
    competencia: Literal["LC", "RC", "CC", "CE", "ING"]
    tema_id: int = Field(strict=True, gt=0)
    explicacion: str = Field(min_length=1, max_length=8000)
    capacidad: str = Field(default="", max_length=500)

    @field_validator("enunciado", "respuesta_a", "respuesta_b", "respuesta_c", "respuesta_d",
                     "explicacion", "capacidad", mode="before")
    @classmethod
    def limpiar_texto(cls, valor):
        return valor.strip() if isinstance(valor, str) else valor

    @model_validator(mode="after")
    def opciones_distintas(self):
        opciones = [getattr(self, f"respuesta_{letra}") for letra in "abcd"]
        normalizadas = [" ".join(texto.casefold().split()) for texto in opciones]
        presentes = [opcion for opcion in normalizadas if opcion]
        if self.tipo == "respuesta_abierta":
            if self.competencia != "CE" or presentes or self.correcta:
                raise ValueError("La producción escrita requiere Comunicación Escrita y no admite opciones.")
        elif self.rubrica_id is not None:
            raise ValueError("La práctica conceptual no utiliza rúbrica.")
        if len(set(presentes)) != len(presentes):
            raise ValueError("Las cuatro opciones de respuesta deben ser distintas")
        return self


class PreguntaCreate(PreguntaEscritura):
    pass


class PreguntaUpdate(PreguntaEscritura):
    pass


class Pregunta(PreguntaBase):
    model_config = ConfigDict(from_attributes=True)
    tema: str
    estado: str
    clasificacion: str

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
