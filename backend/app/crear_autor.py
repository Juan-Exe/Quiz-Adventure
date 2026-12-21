"""Alta local. Desde backend: python -m app.crear_autor."""
import argparse
from getpass import getpass

from pydantic import ValidationError
from sqlalchemy.exc import IntegrityError

from .acceso import Estudiante, Registro, hasher
from .database import SessionLocal


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--rol", choices=("profesor", "admin"), default="admin")
    args = parser.parse_args()
    try:
        datos = Registro(nombre=input("Nombre: "), correo=input("Correo: "),
                         clave=getpass("Contraseña: "))
    except ValidationError:
        raise SystemExit("Datos inválidos. Comprueba nombre, correo y contraseña.") from None
    if getpass("Repite la contraseña: ") != datos.clave.get_secret_value():
        raise SystemExit("Las contraseñas no coinciden.")
    try:
        with SessionLocal.begin() as db:
            db.add(Estudiante(nombre=datos.nombre, correo=datos.correo, rol=args.rol,
                              clave_hash=hasher.hash(datos.clave.get_secret_value())))
    except IntegrityError:
        raise SystemExit("No se creó la cuenta. Comprueba si el correo ya existe.") from None
    print("Autor creado.")


if __name__ == "__main__":
    main()
