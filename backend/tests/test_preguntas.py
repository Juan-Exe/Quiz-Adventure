import json
import threading
import time
import unittest
import urllib.error
import urllib.request

import uvicorn

from tests.fixture_server import crear_fixture


class PruebasPreguntas(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        app, cls.engine = crear_fixture()
        cls.servidor = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=0, log_level="warning", ws="none"))
        cls.hilo = threading.Thread(target=cls.servidor.run, daemon=True)
        cls.hilo.start()
        limite = time.monotonic() + 10
        while not cls.servidor.started and time.monotonic() < limite:
            time.sleep(0.02)
        assert cls.servidor.started, "No arrancó el servidor temporal"
        puerto = cls.servidor.servers[0].sockets[0].getsockname()[1]
        cls.base = f"http://127.0.0.1:{puerto}"

    @classmethod
    def tearDownClass(cls):
        cls.servidor.should_exit = True
        cls.hilo.join(timeout=10)
        cls.engine.dispose()

    def solicitar(self, ruta, metodo="GET", datos=None):
        cuerpo = None if datos is None else json.dumps(datos).encode()
        solicitud = urllib.request.Request(self.base + ruta, data=cuerpo, method=metodo,
            headers={"Content-Type": "application/json"})
        try:
            respuesta = urllib.request.urlopen(solicitud, timeout=5)
        except urllib.error.HTTPError as error:
            respuesta = error
        with respuesta:
            contenido = respuesta.read()
            return respuesta.code, json.loads(contenido) if contenido else None

    def pregunta(self, **cambios):
        return dict(tema="Auditoría", enunciado="¿Cuánto es 2 + 2?", respuesta_a="4",
            respuesta_b="3", respuesta_c="2", respuesta_d="1", correcta="a", dificultad="facil") | cambios

    def test_crud_y_calificacion(self):
        codigo, creada = self.solicitar("/preguntas", "POST", self.pregunta())
        self.assertEqual(codigo, 201)
        ruta = f"/preguntas/{creada['id']}"
        self.assertEqual(self.solicitar(ruta)[0], 200)
        self.assertTrue(self.solicitar(ruta+"/responder", "POST", {"opcion": "a"})[1]["correcta"])
        self.assertFalse(self.solicitar(ruta+"/responder", "POST", {"opcion": "b"})[1]["correcta"])
        self.assertEqual(self.solicitar(ruta+"/responder", "POST", {"opcion": "e"})[0], 422)
        codigo, editada = self.solicitar(ruta, "PUT", self.pregunta(correcta="b"))
        self.assertEqual(codigo, 200)
        self.assertEqual(editada["correcta"], "b")
        self.assertTrue(self.solicitar(ruta+"/responder", "POST", {"opcion": "b"})[1]["correcta"])
        self.assertEqual(self.solicitar(ruta, "DELETE")[0], 204)
        self.assertEqual(self.solicitar(ruta)[0], 404)

    def test_validacion_al_crear_y_editar(self):
        _, creada = self.solicitar("/preguntas", "POST", self.pregunta())
        ruta = f"/preguntas/{creada['id']}"
        casos = [dict(tema=""), dict(tema="   "), dict(enunciado="\n\t"),
            dict(tema="T"*101), dict(respuesta_a="x"*256),
            dict(respuesta_b=" 4 "), dict(respuesta_a="IGUAL", respuesta_b="igual"),
            dict(respuesta_a="dos palabras", respuesta_b=" DOS   PALABRAS "),
            dict(correcta="z"), dict(dificultad="invalida")]
        casos += [{f"respuesta_{letra}": "  "} for letra in "abcd"]
        for cambios in casos:
            with self.subTest(cambios=cambios):
                self.assertEqual(self.solicitar("/preguntas", "POST", self.pregunta(**cambios))[0], 422)
                self.assertEqual(self.solicitar(ruta, "PUT", self.pregunta(**cambios))[0], 422)
        self.assertEqual(self.solicitar(ruta)[1]["respuesta_a"], "4")
        self.solicitar(ruta, "DELETE")

    def test_normaliza_espacios_y_limites_validos(self):
        codigo, creada = self.solicitar("/preguntas", "POST", self.pregunta(tema=" T ", respuesta_a=" " + "x"*255 + " "))
        self.assertEqual(codigo, 201)
        self.assertEqual(creada["tema"], "T")
        self.assertEqual(len(creada["respuesta_a"]), 255)
        self.solicitar(f"/preguntas/{creada['id']}", "DELETE")

    def test_seleccion_exclusion_y_conteos(self):
        _, pregunta = self.solicitar("/preguntas/aleatoria/facil/prueba")
        self.assertNotIn("correcta", pregunta)
        self.assertEqual(set(pregunta["respuestas"]), set("abcd"))
        _, otra = self.solicitar(f"/preguntas/aleatoria/facil/prueba?ya_usadas={pregunta['id']}")
        self.assertNotEqual(otra["id"], pregunta["id"])
        _, todas = self.solicitar("/preguntas")
        ids = ",".join(str(p["id"]) for p in todas if p["dificultad"] == "facil")
        self.assertEqual(self.solicitar("/preguntas/aleatoria/facil/prueba?ya_usadas="+ids)[0], 404)
        self.assertEqual(self.solicitar("/preguntas/temas/noexiste")[0], 422)
        self.assertEqual(self.solicitar("/preguntas/99999999/responder", "POST", {"opcion":"a"})[0], 404)
        self.assertEqual(self.solicitar("/preguntas/conteo/por-dificultad")[1], dict(facil=10,intermedio=10,dificil=10,master=10))

    def test_mitad_conserva_la_correcta_sin_calificar(self):
        for correcta in "abcd":
            with self.subTest(correcta=correcta):
                codigo, creada = self.solicitar("/preguntas", "POST", self.pregunta(correcta=correcta))
                self.assertEqual(codigo, 201)
                ruta = f"/preguntas/{creada['id']}"
                for _ in range(12):
                    codigo, ayuda = self.solicitar(ruta + "/mitad")
                    self.assertEqual(codigo, 200)
                    self.assertEqual(set(ayuda), {"id", "opciones_eliminadas"})
                    self.assertEqual(ayuda["id"], creada["id"])
                    eliminadas = set(ayuda["opciones_eliminadas"])
                    self.assertEqual(len(eliminadas), 2)
                    self.assertTrue(eliminadas <= set("abcd") - {correcta})
                self.assertEqual(self.solicitar(ruta)[1], creada)
                self.solicitar(ruta, "DELETE")
        self.assertEqual(self.solicitar("/preguntas/99999999/mitad")[0], 404)


if __name__ == "__main__":
    unittest.main(verbosity=2)
