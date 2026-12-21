import json
import secrets
import time
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from sqlalchemy.orm import Session
from app.acceso import Estudiante, Sesion, huella
from app.docencia import Grupo, MiembroGrupo
from tests import test_acceso


class CasoDocente(unittest.TestCase):
    def setUp(self):
        self.api = test_acceso.PruebasAcceso()
        self.api.setUpClass()
        self.addCleanup(self.api.tearDownClass)
        self.url = self.api.url.split("/acceso/")[0]
        self.engine = self.api.engine
        self.tokens = {}
        with Session(self.engine) as db:
            for nombre, rol in (("Admin", "admin"), ("A", "profesor"), ("B", "profesor"),
                                ("Ána", "estudiante"), ("Luis", "estudiante"), ("Eva", "estudiante")):
                usuario = Estudiante(nombre=nombre, correo=f"{nombre.lower()}@example.org", rol=rol,
                                     clave_hash="inaccesible")
                db.add(usuario)
                db.flush()
                token = secrets.token_hex(32)
                db.add(Sesion(huella=huella(token), estudiante_id=usuario.id, vence=int(time.time())+300))
                self.tokens[usuario.id] = token
            self.admin, self.a, self.b, self.ana, self.luis, self.eva = self.tokens
            for docente, alumno in [(self.a, self.ana), (self.b, self.luis)]:
                grupo = Grupo(nombre="Curso", docente_id=docente)
                db.add(grupo)
                db.flush()
                db.add(MiembroGrupo(grupo_id=grupo.id, estudiante_id=alumno))
            db.commit()

    def pedir(self, ruta, actor=None, codigo=200, metodo="GET", datos=None):
        token = self.tokens.get(self.a if actor is None else actor, "")
        req = Request(self.url + (ruta if ruta.startswith("/") else "/docencia/"+ruta),
                      json.dumps(datos).encode() if datos is not None else None,
                      {"Content-Type": "application/json", "Authorization": "Bearer "+token}, method=metodo)
        try:
            resp = urlopen(req, timeout=10)
        except HTTPError as e:
            resp = e
        with resp:
            contenido = resp.read()
            self.assertEqual(resp.code, codigo, contenido)
            return json.loads(contenido) if contenido else None

    def permisos(self, ruta):
        self.pedir(ruta, 0, 401)
        self.pedir(ruta, self.ana, 403)


class AccesoDocente(CasoDocente):
    def test_ambito(self):
        for ruta in ("contexto", "grupos", "cuentas"):
            self.permisos(ruta)
        self.pedir("cuentas", self.a, 403)
        for docente, alumno in [(self.a, self.ana), (self.b, self.luis)]:
            grupo, = self.pedir("contexto", docente)["grupos"]
            miembro, = grupo["miembros"]
            self.assertEqual(miembro["id"], alumno)
            self.assertEqual(set(miembro), {"id", "nombre"})
        self.assertEqual(len(self.pedir("grupos", self.admin)), 2)
        self.assertIn("correo", self.pedir("cuentas?buscar=ana", self.admin)[0])
        self.assertEqual(self.pedir("/perfil", self.ana)["puntos"], 0)
        self.pedir("/perfil/desempeno", self.ana)

    def test_roles(self):
        ruta = f"cuentas/{self.a}/rol"
        for actor in (self.a, self.b, self.ana):
            self.pedir(ruta, actor, 403, "PUT", {"rol":"estudiante"})
        self.pedir(ruta, self.admin, 422, "PUT", {"rol":"admin"})
        self.pedir(f"cuentas/{self.admin}/rol", self.admin, 409, "PUT", {"rol":"profesor"})
        self.pedir(ruta, self.admin, 200, "PUT", {"rol":"estudiante"})
        self.pedir("grupos", self.a, 403)
        self.pedir(ruta, self.admin, 200, "PUT", {"rol":"profesor"})
        self.pedir("grupos", self.a)

    def test_gestion(self):
        datos = dict(nombre="Nuevo", docente_id=self.a)
        for metodo, ruta, cuerpo in [("POST","grupos",datos), ("PUT","grupos/2",datos),
                                     ("DELETE","grupos/2",None), ("POST","grupos/2/miembros",dict(estudiante_id=self.eva)),
                                     ("DELETE",f"grupos/2/miembros/{self.luis}",None)]:
            self.pedir(ruta, self.a, 403, metodo, cuerpo)
        for cambio in (dict(rol="admin"), dict(docente_id=self.eva), dict(nombre=" ")):
            self.pedir("grupos", self.admin, 422, "POST", datos | cambio)
        self.pedir("grupos", self.admin, 201, "POST", datos)
        self.pedir("grupos", self.admin, 409, "POST", datos)
        self.pedir("grupos/3", self.admin, 200, "PUT", datos | dict(docente_id=self.b))
        for alumno, estado in [(self.b,422), (self.eva,201), (self.eva,409)]:
            self.pedir("grupos/3/miembros", self.admin, estado, "POST", dict(estudiante_id=alumno))
        self.pedir(f"grupos/3/miembros/{self.eva}", self.admin, 204, "DELETE")
        self.pedir("grupos/3", self.admin, 204, "DELETE")
        self.pedir("grupos/3", self.admin, 404, "DELETE")
