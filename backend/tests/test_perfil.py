import json
import hashlib
import secrets
import unittest
import urllib.request
import urllib.error

from sqlalchemy.orm import Session
from app.models import Pregunta, PreguntaVersion
from app.versiones import versionar
from app.perfil import NIVELES
from tests import test_acceso


def versiones(engine):
    with Session(engine) as db:
        ids = [versionar(db, p) for nivel in NIVELES for p in
                db.query(Pregunta).filter_by(dificultad=nivel).order_by(Pregunta.id).limit(5)]
        # Un turno legado entre versiones nuevas comprueba ambas vistas del perfil.
        actual = db.get(PreguntaVersion, ids[0]).contenido
        viejo = {k: actual[k] for k in ("id","tema","dificultad","enunciado","correcta","respuestas")}
        firma = hashlib.sha256(json.dumps(viejo, sort_keys=True, ensure_ascii=False).encode()).hexdigest()
        anterior = db.query(PreguntaVersion).filter_by(huella=firma).first()
        if not anterior:
            anterior = PreguntaVersion(id=secrets.token_hex(16), huella=firma, contenido=viejo)
            db.add(anterior)
            db.commit()
        return [anterior.id, *ids[1:]]


def partida(ids, n=15):
    return dict(partida=secrets.token_hex(16), desenlace="finalizar" if n == 15 else "victoria",
                compras=[], puntos_medios=220 if n == 15 else 440,
                turnos=[dict(version=v, seleccion="a", tiempo=75, doble=False, escudo=False)
                        for v in ids[:n]])


class PruebasPerfil(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.api = test_acceso.PruebasAcceso()
        cls.api.setUpClass()
        cls.ids = versiones(cls.api.engine)
        cls.base = cls.api.url.split("/acceso/")[0] + "/perfil"

    @classmethod
    def tearDownClass(cls):
        cls.api.tearDownClass()

    def pedir(self, token, datos=None, esperado=200):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        ruta = self.base + ("/resultados" if datos else "")
        req = urllib.request.Request(ruta, json.dumps(datos).encode() if datos else None, headers)
        try:
            respuesta = urllib.request.urlopen(req, timeout=8)
        except urllib.error.HTTPError as error:
            respuesta = error
        with respuesta:
            body = json.load(respuesta)
            self.assertEqual(respuesta.code, esperado, body)
            return body

    def test_historial_reingreso_y_duplicados(self):
        a, b = self.api.cuenta("alba"), self.api.cuenta("bruno")
        self.assertEqual(self.pedir(a), dict(puntos=0, finalizadas=0, historial=[]))
        cierre = partida(self.ids)
        cierre["compras"] = [dict(bloque=1, articulo="mitad")]
        resultado = self.pedir(a, cierre)
        self.assertEqual(resultado["puntaje"], 110)
        self.assertTrue(resultado["fecha"])
        self.assertEqual(resultado["dificultades"], list(NIVELES[:3]))
        self.assertEqual(self.pedir(a, cierre), resultado)
        self.pedir(a, cierre | dict(puntos_medios=300), 409)
        self.pedir(b, cierre, 409)
        self.assertEqual(self.pedir(b)["finalizadas"], 0)
        self.api.pedir("cierre", 204, token=a)
        self.pedir(a, esperado=401)
        nuevo = self.api.pedir("inicio", 200, dict(correo="alba@example.org", clave="clave-prueba"))["token"]
        self.assertEqual(self.pedir(nuevo)["historial"], [resultado])
        segundo = partida(self.ids, 20)
        self.pedir(nuevo, segundo)
        perfil = self.pedir(nuevo)
        self.assertEqual((perfil["puntos"], perfil["finalizadas"]), (330, 2))
        self.assertEqual(perfil["historial"][0]["desenlace"], "victoria")

    def test_rechazo_sin_sesion_parcial_o_manipulado(self):
        a = self.api.cuenta("valida")
        cierre = partida(self.ids)
        self.pedir(None, esperado=401)
        self.pedir(None, cierre, 401)
        for cambio in [dict(estudiante_id=1), dict(turnos=cierre["turnos"][:10]),
                       dict(puntos_medios=900), dict(desenlace="derrota"),
                       dict(compras=[dict(bloque=1, articulo="doble")])]:
            self.pedir(a, cierre | cambio, 422)
        cierre["turnos"][0]["doble"] = True
        self.pedir(a, cierre, 422)
        cierre["turnos"][0]["version"] = "0" * 32
        self.pedir(a, cierre, 422)
        self.assertEqual(self.pedir(a)["finalizadas"], 0)

    def test_umbral_moneda_y_doble(self):
        a = self.api.cuenta("saldo")
        cierre = partida(self.ids)
        cierre["turnos"][0]["tiempo"] = 75.001
        cierre["turnos"][10]["doble"] = True
        cierre["compras"] = [dict(bloque=2, articulo="doble")]
        cierre["puntos_medios"] = 231
        self.assertEqual(self.pedir(a, cierre)["puntaje"], 115.5)
        self.assertEqual(self.pedir(a)["puntos"], 115.5)

    def test_derrota_y_tiempo_agotado(self):
        a = self.api.cuenta("derrota")
        cierre = partida(self.ids, 10)
        cierre.update(desenlace="derrota", puntos_medios=30)
        for turno in cierre["turnos"][5:]:
            turno.update(seleccion="", tiempo=150)
        resultado = self.pedir(a, cierre)
        self.assertEqual(resultado["puntaje"], 15)
        self.assertEqual(resultado["dificultades"], ["facil", "intermedio"])
