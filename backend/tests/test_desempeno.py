"""HU-04: solo evidencia observada, sin tocar el banco de desarrollo."""
import json
import secrets
import unittest
import urllib.error
import urllib.request
from datetime import datetime, timezone

from sqlalchemy.orm import Session
from app.models import Pregunta, PreguntaVersion
from app.perfil import Resultado
from app.versiones import versionar
from tests import test_acceso
from tests.test_perfil import versiones, partida


class PruebasDesempeno(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.api = test_acceso.PruebasAcceso()
        cls.api.setUpClass()
        cls.ids = versiones(cls.api.engine)
        cls.url = cls.api.url.split("/acceso/")[0] + "/perfil"

    @classmethod
    def tearDownClass(cls):
        cls.api.tearDownClass()

    def setUp(self):
        self.token = self.api.cuenta(secrets.token_hex(5))

    def pedir(self, ruta="/desempeno", datos=None, codigo=200, token=None):
        headers = {"Content-Type": "application/json"}
        if token != "":
            headers["Authorization"] = "Bearer " + (token or self.token)
        req = urllib.request.Request(self.url + ruta, json.dumps(datos).encode() if datos else None, headers)
        try:
            respuesta = urllib.request.urlopen(req, timeout=8)
        except urllib.error.HTTPError as error:
            respuesta = error
        with respuesta:
            body = json.load(respuesta)
            self.assertEqual(respuesta.code, codigo, body)
            return body

    def test_parcial_con_huecos_y_reingreso(self):
        original = partida(self.ids)
        parcial = dict(partida=original["partida"], total_turnos=5,
                       turnos=[dict(original["turnos"][i], orden=i+1, comodines=[]) for i in (1, 4)])
        parcial["turnos"][1].update(seleccion="", tiempo=150)
        for _ in range(2):
            self.assertTrue(self.pedir("/parciales", parcial)["parcial"])
        correo = self.api.pedir("sesion", 200, token=self.token)["correo"]
        self.api.pedir("cierre", 204, token=self.token)
        self.pedir(codigo=401)
        self.token = self.api.pedir("inicio", 200, dict(correo=correo, clave="clave-prueba"))["token"]
        registro, = self.pedir()["partidas"]
        self.assertTrue(registro["parcial"])
        self.assertEqual(registro["total"], 5)
        self.assertEqual([(t["orden"], t["resultado"]) for t in registro["turnos"]],
                         [(2, "acierto"), (5, "tiempo")])
        self.assertEqual(self.pedir("")["puntos"], 0)
        self.assertEqual(self.pedir("")["finalizadas"], 0)
        self.pedir("/resultados", original, 409)
        self.assertEqual(self.pedir("")["puntos"], 0)

    def test_version_inmutable_y_sin_clasificacion_inventada(self):
        cierre = partida(self.ids)
        for _ in range(2):
            self.pedir("/resultados", cierre)
        with Session(self.api.engine) as db:
            original = db.get(PreguntaVersion, self.ids[0]).contenido
            p = db.get(Pregunta, original["id"])
            p.correcta = "d"
            db.commit()
            self.assertNotEqual(versionar(db, p), self.ids[0])
        registro, = self.pedir()["partidas"]
        self.assertFalse(registro["parcial"])
        self.assertEqual(len(registro["turnos"]), 15)
        primero = registro["turnos"][0]
        self.assertEqual((primero["version"], primero["pregunta_id"], primero["resultado"]),
                         (self.ids[0], original["id"], "acierto"))
        self.assertTrue(primero["pendiente"])
        self.assertIsNone(primero["competencia_id"])
        self.assertTrue(all(t["competencia_nombre"] == "Razonamiento Cuantitativo"
                            for t in registro["turnos"][1:]))
        self.assertNotIn("correcta", primero)

    def test_rechaza_competencia_suplantada_y_descartes_invalidos(self):
        for cambios in [dict(competencia_id=1), dict(resultado="acierto"), dict(comodines=["tutor"]),
                        dict(descartada=self.ids[1]), dict(comodines=["cambiar"], descartada=self.ids[0])]:
            cierre = partida(self.ids)
            cierre["turnos"][0].update(cambios)
            self.pedir("/resultados", cierre, 422)
        self.assertEqual(self.pedir()["partidas"], [])
        self.assertEqual(self.pedir("")["puntos"], 0)

    def test_aislamiento_y_orden(self):
        cierre = partida(self.ids)
        otro = self.api.cuenta("segunda")
        self.pedir(token="", codigo=401)
        t = cierre["turnos"][0] | dict(orden=1)
        parcial = dict(partida=cierre["partida"], total_turnos=5, turnos=[t, t])
        self.pedir("/parciales", parcial, 422)
        parcial.update(turnos=[t])
        self.pedir("/parciales", parcial)
        self.pedir("/parciales", parcial, 409, token=otro)
        self.assertEqual(self.pedir(token=otro)["partidas"], [])

    def test_resultado_anterior_sin_respuestas(self):
        estudiante = self.api.pedir("sesion", 200, token=self.token)["id"]
        with Session(self.api.engine) as db:
            db.add(Resultado(partida=secrets.token_hex(16), estudiante_id=estudiante,
                             fecha=datetime.now(timezone.utc), desenlace="derrota",
                             niveles=2, puntos_medios=17, huella="0"*64))
            db.commit()
        registro, = self.pedir()["partidas"]
        self.assertTrue(registro["parcial"])
        self.assertEqual(registro["turnos"], [])
        self.assertIsNone(registro["total"])
        self.assertEqual(self.pedir("")["puntos"], 8.5)
