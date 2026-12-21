"""Cuentas de estudiantes y sesiones opacas revocables."""
import hashlib
import secrets
import time
from typing import Annotated

from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError
from fastapi import APIRouter, Depends, HTTPException, Request, Response
from fastapi.exceptions import RequestValidationError
from fastapi.routing import APIRoute
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, ConfigDict, EmailStr, SecretStr, field_validator
from sqlalchemy import CheckConstraint, Column, ForeignKey, Integer, String
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import Base, get_db


class Estudiante(Base):
    __tablename__ = "estudiantes"
    id = Column(Integer, primary_key=True)
    nombre = Column(String(60), nullable=False)
    correo = Column(String(254), unique=True, nullable=False)
    clave_hash = Column(String(255), nullable=False)
    rol = Column(String(12), CheckConstraint("rol IN ('estudiante','profesor','admin')"),
                 nullable=False, server_default="estudiante")


class Sesion(Base):
    __tablename__ = "sesiones_estudiante"
    huella = Column(String(64), primary_key=True)
    estudiante_id = Column(ForeignKey("estudiantes.id"), nullable=False)
    vence = Column(Integer, nullable=False, index=True)


class Credenciales(BaseModel):
    model_config = ConfigDict(extra="forbid")
    correo: EmailStr
    clave: SecretStr

    @field_validator("correo")
    @classmethod
    def normalizar(cls, valor):
        return valor.lower()

    @field_validator("clave")
    @classmethod
    def validar_clave(cls, valor):
        texto = valor.get_secret_value()
        if not texto.strip() or not 8 <= len(texto) <= 128:
            raise ValueError("Contraseña inválida")
        return valor


class Registro(Credenciales):
    nombre: str

    @field_validator("nombre")
    @classmethod
    def validar_nombre(cls, valor):
        valor = valor.strip()
        if not 1 <= len(valor) <= 60 or not valor.isprintable():
            raise ValueError("Nombre inválido")
        return valor


class RutaPrivada(APIRoute):
    def get_route_handler(self):
        procesar = super().get_route_handler()

        async def manejar(request: Request):
            try:
                respuesta = await procesar(request)
            except RequestValidationError as error:
                # FastAPI incluye la entrada original en los errores por defecto.
                campo = error.errors()[0]["loc"][-1]
                mensaje = {
                    "correo": "Escribe un correo válido.",
                    "nombre": "Escribe un nombre visible de 1 a 60 caracteres.",
                    "clave": "La contraseña debe tener entre 8 y 128 caracteres.",
                }.get(campo, "El formulario incluye datos no permitidos.")
                raise HTTPException(422, mensaje) from None
            respuesta.headers["Cache-Control"] = "no-store"
            return respuesta

        return manejar


router = APIRouter(prefix="/acceso", route_class=RutaPrivada)
DB = Annotated[Session, Depends(get_db)]
hasher = PasswordHasher()
relleno = hasher.hash(secrets.token_urlsafe(32))
bearer = HTTPBearer(auto_error=False)


def huella(token: str):
    return hashlib.sha256(token.encode()).hexdigest()


def publica(cuenta: Estudiante):
    return {"id": cuenta.id, "nombre": cuenta.nombre, "correo": cuenta.correo}


@router.post("/registro", status_code=201)
def registrar(datos: Registro, db: DB):
    cuenta = Estudiante(nombre=datos.nombre, correo=datos.correo,
                        clave_hash=hasher.hash(datos.clave.get_secret_value()))
    db.add(cuenta)
    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if db.query(Estudiante).filter_by(correo=datos.correo).first():
            raise HTTPException(409, "Ese correo ya está registrado.") from None
        raise
    return publica(cuenta)


@router.post("/inicio")
def iniciar(datos: Credenciales, db: DB, recordar: bool = False):
    cuenta = db.query(Estudiante).filter_by(correo=datos.correo).first()
    try:
        hasher.verify(cuenta.clave_hash if cuenta else relleno, datos.clave.get_secret_value())
    except VerifyMismatchError:
        raise HTTPException(401, "Correo o contraseña incorrectos.") from None
    if not cuenta:
        raise HTTPException(401, "Correo o contraseña incorrectos.")
    ahora = int(time.time())
    db.query(Sesion).filter(Sesion.vence <= ahora).delete()
    token = secrets.token_urlsafe(32)
    duracion = 30 * 86400 if recordar else 12 * 3600
    db.add(Sesion(huella=huella(token), estudiante_id=cuenta.id, vence=ahora + duracion))
    db.commit()
    return {"token": token, "estudiante": publica(cuenta)}


def sesion_actual(db: DB, auth: HTTPAuthorizationCredentials = Depends(bearer)):
    sesion = db.get(Sesion, huella(auth.credentials)) if auth else None
    if not sesion or sesion.vence <= time.time():
        raise HTTPException(401, "Inicia sesión para continuar.", headers={"WWW-Authenticate": "Bearer"})
    return sesion


def requiere_autor(db: DB, sesion: Sesion = Depends(sesion_actual)):
    usuario = db.get(Estudiante, sesion.estudiante_id)
    if not usuario or usuario.rol not in ("profesor", "admin"):
        raise HTTPException(403, "Se requiere una cuenta de autor.")
    return usuario


@router.get("/sesion")
def consultar(db: DB, sesion: Sesion = Depends(sesion_actual)):
    return publica(db.get(Estudiante, sesion.estudiante_id))


@router.post("/cierre", status_code=204)
def cerrar(db: DB, sesion: Sesion = Depends(sesion_actual)):
    db.delete(sesion)
    db.commit()
    return Response(status_code=204)
