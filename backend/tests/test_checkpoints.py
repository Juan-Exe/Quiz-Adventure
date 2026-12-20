"""Aislamiento de cuentas, revisiones y cierre atómico con el perfil."""
import json
import secrets
import unittest
import urllib.error
import urllib.request
from copy import deepcopy

from app.perfil import TIENDA
from tests import test_acceso
from tests.test_perfil import versiones, partida


def ejemplo(ids, correctas=None):
    correctas = correctas or ["a"] * 5
    historia, libro = [], []
    for i in range(5):
        historia.append(dict(orden=i+1, pregunta=dict(version=ids[i]), seleccion=correctas[i],
                             motivo="acierto", tiempo=75, comodines=[], descartadas=[]))
        libro.append(dict(id=f"respuesta:{i+1}", motivo="acierto_facil", puntos_medios=8*(i+1),
                          delta_puntos_medios=8, saldo_monedas=4*(i+1), delta_saldo_monedas=4,
                          cambio_monedas=4))
    libro.append(dict(id="bono_bloque:facil", motivo="bloque_sin_fallos", puntos_medios=50,
                      delta_puntos_medios=10, saldo_monedas=25, delta_saldo_monedas=5,
                      cambio_monedas=5))
    return dict(sesion=secrets.token_hex(16), bloques=["facil"], dificultad="facil", vida=9,
                aciertos_bloque=5, fallos_bloque=0, fallos=0, lentas=0, respondidas=5,
                resultados=[True]*5, usadas={"facil|prueba": [1.0, 2, 3, 4, 5]},
                economia=libro, historial=historia, efectos_pendientes=dict(escudo=False, doble=False),
                inventario={k: dict(comprados=0, disponibles=0, usados=0) for k in TIENDA})


class PruebasCheckpoint(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.api = test_acceso.PruebasAcceso()
        cls.api.setUpClass()
        cls.ids = versiones(cls.api.engine)
        cls.url = cls.api.url.split("/acceso/")[0]

    @classmethod
    def tearDownClass(cls):
        cls.api.tearDownClass()

    def setUp(self):
        self.a = self.api.cuenta(secrets.token_hex(5))
        self.d = ejemplo(self.ids)
        self.ruta = "/checkpoint/" + self.d["sesion"]

    def http(self, token, ruta="/checkpoint", metodo="GET", cuerpo=None, codigo=200):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = "Bearer " + token
        req = urllib.request.Request(self.url + ruta, json.dumps(cuerpo).encode() if cuerpo else None,
                                     headers, method=metodo)
        try:
            resp = urllib.request.urlopen(req, timeout=8)
        except urllib.error.HTTPError as error:
            resp = error
        with resp:
            datos = json.load(resp)
            self.assertEqual(resp.code, codigo, datos)
            return datos

    def guardar(self, revision=0, codigo=200, token=None):
        return self.http(token or self.a, self.ruta, "PUT", dict(revision=revision, datos=self.d), codigo)

    def test_propietario_y_descarte(self):
        b = self.api.cuenta("otra")
        self.http(None, codigo=401)
        self.http(None, self.ruta, "PUT", dict(revision=0, datos=self.d), 401)
        self.guardar()
        self.assertEqual(self.http(b)["datos"], {})
        self.guardar(token=b, codigo=409)
        self.http(b, self.ruta+"?revision=1", "DELETE", codigo=404)
        cierre = partida(self.ids) | dict(partida=self.d["sesion"])
        self.http(b, "/perfil/resultados", "POST", cierre, 409)
        self.assertEqual(self.http(self.a)["datos"], self.d)
        self.http(self.a, self.ruta+"?revision=1", "DELETE")
        self.guardar(codigo=409)
        self.assertFalse(self.http(self.a)["datos"])

    def test_compra_atomica_y_revision_anterior(self):
        self.assertEqual(self.guardar()["revision"], 1)
        inicial = deepcopy(self.d)
        self.d["inventario"]["mitad"].update(comprados=1, disponibles=1)
        self.guardar(1, 422)
        self.assertEqual(self.http(self.a)["datos"], inicial)
        self.d["economia"].append(dict(id="compra:mitad:1", motivo="compra_mitad", puntos_medios=50,
            delta_puntos_medios=0, saldo_monedas=21, delta_saldo_monedas=-4, cambio_monedas=-4))
        self.assertEqual(self.guardar(1)["revision"], 2)
        self.assertEqual(self.guardar(1)["revision"], 2)
        self.http(self.a, self.ruta+"?revision=1", "DELETE", codigo=409)
        self.http(self.a, self.ruta, "PUT", dict(revision=1, datos=inicial), 409)
        self.assertEqual(self.http(self.a)["datos"], self.d)
        self.assertEqual(self.http(self.a, "/perfil")["puntos"], 0)

    def test_cierre_rechazado_o_confirmado(self):
        self.guardar()
        cierre = partida(self.ids) | dict(partida=self.d["sesion"])
        self.http(self.a, "/perfil/resultados", "POST", cierre | dict(puntos_medios=999), 422)
        self.assertEqual(self.http(self.a)["datos"], self.d)
        for _ in range(2):
            self.http(self.a, "/perfil/resultados", "POST", cierre)
        self.assertEqual(self.http(self.a, "/perfil")["puntos"], 110)
        self.assertFalse(self.http(self.a)["datos"])
        self.guardar(1, 409)

    def test_estado_manipulado(self):
        self.guardar()
        original = deepcopy(self.d)
        for cambios in [dict(vida=0), dict(fallos=3), dict(historial=[]),
                        dict(usadas={"x":[1.5]}), dict(estudiante_id=3)]:
            self.d = original | cambios
            self.guardar(1, 422)
        self.d = deepcopy(original)
        self.d["economia"][0]["puntos_medios"] += 2
        self.guardar(1, 422)
        self.assertEqual(self.http(self.a)["datos"], original)
