import json
import threading
import time
import unittest
import urllib.error
import urllib.request

import uvicorn
from sqlalchemy.orm import Session

from app.acceso import Estudiante, Sesion, huella
from tests.fixture_server import crear_fixture


class PruebasAcceso(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        app, cls.engine = crear_fixture()
        cls.server = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=0, log_level="warning", ws="none"))
        cls.hilo = threading.Thread(target=cls.server.run, daemon=True)
        cls.hilo.start()
        limite = time.monotonic() + 10
        while not cls.server.started and time.monotonic() < limite:
            time.sleep(0.02)
        assert cls.server.started
        cls.url = "http://127.0.0.1:%d/acceso/" % cls.server.servers[0].sockets[0].getsockname()[1]

    @classmethod
    def tearDownClass(cls):
        cls.server.should_exit = True
        cls.hilo.join(10)
        cls.engine.dispose()

    def pedir(self, ruta, esperado, datos=None, token=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        cuerpo = json.dumps(datos).encode() if datos is not None else None
        req = urllib.request.Request(self.url + ruta, cuerpo, headers,
                                     method="GET" if ruta == "sesion" else "POST")
        try:
            respuesta = urllib.request.urlopen(req, timeout=10)
        except urllib.error.HTTPError as error:
            respuesta = error
        with respuesta:
            self.assertEqual(respuesta.code, esperado)
            raw = respuesta.read()
            self.assertNotIn(b"clave-prueba", raw)
            self.assertNotIn(b"clave_hash", raw)
            return json.loads(raw) if raw else None

    def cuenta(self, usuario):
        datos = dict(correo=usuario+"@example.org", clave="clave-prueba")
        registrada = self.pedir("registro", 201, dict(datos, nombre=" "+usuario+" "))
        self.assertEqual(registrada["nombre"], usuario)
        self.assertEqual(set(registrada), {"nombre", "correo", "id"})
        inicio = self.pedir("inicio", 200, datos)
        self.assertEqual(inicio["estudiante"], registrada)
        return inicio["token"]

    def test_registro_duplicado_y_proteccion(self):
        token = self.cuenta("uno")
        self.pedir("registro", 409, dict(nombre="Otra", correo=" UNO@example.org ", clave="clave-prueba"))
        with Session(self.engine) as db:
            cuenta = db.query(Estudiante).filter_by(correo="uno@example.org").one()
            self.assertTrue(cuenta.clave_hash.startswith("$argon2id$"))
            self.assertIsNone(db.get(Sesion, token))
            self.assertEqual(db.get(Sesion, huella(token)).estudiante_id, cuenta.id)

    def test_campos_y_permisos(self):
        datos = dict(nombre="Prueba", correo="prueba@example.org", clave="clave-prueba")
        for campo in datos:
            self.pedir("registro", 422, {k:v for k,v in datos.items() if k != campo})
        for cambio in [dict(nombre=" "), dict(correo="mal"), dict(clave=" "),
                       dict(rol="profesor"), dict(rol="admin"), dict(is_admin=True)]:
            self.pedir("registro", 422, datos | cambio)
        self.pedir("inicio", 422, {})

    def test_recordar_en_dispositivo(self):
        import time
        ahora = int(time.time())
        normal = self.cuenta("dispositivo")
        larga = self.pedir("inicio?recordar=true", 200, dict(correo="dispositivo@example.org",
                           clave="clave-prueba"))["token"]
        with Session(self.engine) as db:
            for token, segundos in [(normal, 43200), (larga, 2592000)]:
                vence = db.get(Sesion, huella(token)).vence
                self.assertTrue(ahora + segundos <= vence <= time.time() + segundos)
        self.pedir("cierre", 204, token=larga)
        self.pedir("sesion", 401, token=larga)
        self.pedir("sesion", 200, token=normal)

    def test_clave_incorrecta(self):
        self.cuenta("dos")
        a = self.pedir("inicio", 401, dict(correo="dos@example.org", clave="equivocada"))
        b = self.pedir("inicio", 401, dict(correo="nadie@example.org", clave="equivocada"))
        self.assertEqual(a, b)

    def test_cierre_aislado(self):
        a, b = self.cuenta("ana"), self.cuenta("bea")
        self.assertEqual(self.pedir("sesion", 200, token=a)["nombre"], "ana")
        self.pedir("cierre", 204, token=a)
        self.pedir("sesion", 401, token=a)
        self.pedir("cierre", 401, token=a)
        self.assertEqual(self.pedir("sesion", 200, token=b)["nombre"], "bea")

    def test_sin_acceso_y_caducidad(self):
        token = self.cuenta("vence")
        with Session(self.engine) as db:
            db.get(Sesion, huella(token)).vence = 1
            db.commit()
        for valor in [None, "inventado", token]:
            for ruta in ["sesion", "cierre"]:
                self.pedir(ruta, 401, token=valor)
