"""Fallos transitorios del proveedor, sin red ni uso de claves reales."""
import io
import json
import unittest
import urllib.error
from unittest.mock import call, patch

from fastapi import HTTPException
from app.tutor import Gemini


class Respuesta:
    def __enter__(self):
        return self

    def __exit__(self, *args):
        pass

    def read(self, limite):
        return json.dumps({"candidates": [{"finishReason": "STOP", "content": {
            "parts": [{"text": '{"pista":"Relaciona los datos del enunciado."}'}]
        }}]}).encode()


def fallo(codigo=503, retry_after=None):
    cabeceras = {"Retry-After": retry_after} if retry_after is not None else {}
    return urllib.error.HTTPError("https://generativelanguage.googleapis.com/", codigo,
                                 "Proveedor no disponible", cabeceras,
                                 io.BytesIO(b'{"error":{"message":"Alta demanda"}}'))


class PruebasReintentosGemini(unittest.TestCase):
    def setUp(self):
        for nombre, reemplazo in [
            ("app.tutor.time.sleep", None),
            ("app.tutor.random.uniform", 0.0),
        ]:
            parche = patch(nombre, return_value=reemplazo)
            valor = parche.start()
            self.addCleanup(parche.stop)
            if nombre.endswith("sleep"):
                self.dormir = valor
        entorno = patch.dict("os.environ", {"GEMINI_API_KEY": "clave-falsa-de-prueba"})
        entorno.start()
        self.addCleanup(entorno.stop)

    def test_recupera_tras_dos_503_con_espera_creciente(self):
        with patch("app.tutor.urllib.request.urlopen", side_effect=[fallo(), fallo(), Respuesta()]) as abrir:
            self.assertIn("pista", Gemini().generar("orientar", {}, {}))
        self.assertEqual(abrir.call_count, 3)
        self.assertEqual(self.dormir.call_args_list, [call(1.0), call(2.0)])

    def test_saturacion_persistente_termina_y_permite_reintentar(self):
        with patch("app.tutor.urllib.request.urlopen", side_effect=[fallo(), fallo(), fallo()]) as abrir:
            with self.assertRaises(HTTPException) as resultado:
                Gemini().generar("orientar", {}, {})
        self.assertEqual(resultado.exception.status_code, 503)
        self.assertIn("Conservas tu resultado", resultado.exception.detail)
        self.assertEqual(abrir.call_count, 3)
        self.assertEqual(self.dormir.call_count, 2)

    def test_no_reintenta_configuracion_invalida_ni_cuota_agotada(self):
        for codigo in (400, 401, 403, 404, 429):
            with self.subTest(codigo=codigo):
                with patch("app.tutor.urllib.request.urlopen", side_effect=fallo(codigo)) as abrir:
                    with self.assertRaises(HTTPException):
                        Gemini().generar("orientar", {}, {})
                self.assertEqual(abrir.call_count, 1)
        self.dormir.assert_not_called()

    def test_retry_after_del_proveedor_se_respeta(self):
        with patch("app.tutor.urllib.request.urlopen", side_effect=[fallo(retry_after="3"), Respuesta()]):
            self.assertIn("pista", Gemini().generar("orientar", {}, {}))
        self.dormir.assert_called_once_with(3.0)

    def test_no_espera_si_retry_after_supera_el_presupuesto(self):
        with patch("app.tutor.urllib.request.urlopen", side_effect=fallo(retry_after="90")) as abrir:
            with self.assertRaises(HTTPException):
                Gemini().generar("orientar", {}, {})
        self.assertEqual(abrir.call_count, 1)
        self.dormir.assert_not_called()

    def test_no_reintenta_cuando_se_agota_el_tiempo(self):
        with patch("app.tutor.time.monotonic", side_effect=[0.0, 0.0, 44.0]), \
             patch("app.tutor.urllib.request.urlopen", side_effect=fallo()) as abrir:
            with self.assertRaises(HTTPException):
                Gemini().generar("orientar", {}, {})
        self.assertEqual(abrir.call_count, 1)
        self.dormir.assert_not_called()

    def test_fallo_de_red_reintenta_con_el_tiempo_restante(self):
        with patch("app.tutor.time.monotonic", side_effect=[0.0, 0.0, 0.0, 2.0]), \
             patch("app.tutor.urllib.request.urlopen", side_effect=[urllib.error.URLError("Temporal"), Respuesta()]) as abrir:
            self.assertIn("pista", Gemini().generar("orientar", {}, {}))
        self.assertEqual([c.kwargs["timeout"] for c in abrir.call_args_list], [45.0, 43.0])


if __name__ == "__main__":
    unittest.main(verbosity=2)
