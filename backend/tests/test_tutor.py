import hashlib
import json
import uuid
from unittest.mock import patch
from fastapi import HTTPException
from sqlalchemy.orm import Session
from app.models import RespuestaTutor
from app.tutor import get_generador, Gemini
from tests import test_preguntas as soporte
from tests.fixture_server import TutorSimulado

class GeneradorControlado(TutorSimulado):
    def __init__(self):
        self.llamadas=0
        self.datos=None
        self.fallo=None
    def generar(self,instrucciones,datos,esquema):
        self.llamadas+=1
        self.datos=datos
        if self.fallo=="offline":
            raise HTTPException(503,"Tutor no disponible")
        salida=super().generar(instrucciones,datos,esquema)
        if self.fallo=="solucion":
            return {"pista":"La opción A es la respuesta correcta a esta pregunta."}
        if self.fallo=="faltante":
            salida["observaciones"]=salida["observaciones"][:1]
        if self.fallo=="inventado":
            salida["observaciones"][0]["explicacion"]="Te equivocaste al identificar los datos de la pregunta."
        return salida

class PruebasTutor(soporte.PruebasPreguntas):
    def setUp(self):
        self.generador=GeneradorControlado()
        self.servidor.config.app.dependency_overrides[get_generador]=lambda:self.generador

    def contexto(self):
        codigo,p=self.solicitar("/preguntas/aleatoria/facil/prueba")
        self.assertEqual(codigo,200)
        self.assertEqual(len(p["version"]),32)
        return p

    def sesion(self):
        return uuid.uuid4().hex

    def solicitud_resumen(self,p,selecciones=("a","b","")):
        return {"sesion":self.sesion(),"desenlace":"derrota","total_turnos":len(selecciones),"turnos":[
            {"orden":i+1,"version":p["version"],"seleccion":s,"motivo":"tiempo" if not s else ("acierto" if s=="a" else "error"),
             "tiempo":150 if not s else 20,"comodines":[],"descartadas":[]} for i,s in enumerate(selecciones)]}

    def test_pista_version_original_y_reutilizacion(self):
        p=self.contexto()
        body={"sesion":self.sesion(),"turno":1,"version":p["version"]}
        codigo,primera=self.solicitar("/tutor/pista","POST",body)
        self.assertEqual(codigo,200)
        self.assertEqual(primera["origen"],"simulado")
        self.assertNotIn("correcta",self.generador.datos)
        self.assertNotIn("respuestas",self.generador.datos)
        self.assertEqual(self.solicitar("/tutor/pista","POST",body),(200,primera))
        self.assertEqual(self.generador.llamadas,1)
        self.solicitar(f"/preguntas/{p['id']}","PUT",self.pregunta(enunciado="Contenido editado",correcta="b"))
        body["sesion"]=self.sesion()
        self.assertEqual(self.solicitar("/tutor/pista","POST",body)[0],200)
        self.assertEqual(self.generador.datos["enunciado"],p["enunciado"])
        self.assertTrue(self.solicitar(f"/preguntas/{p['id']}/responder","POST",{"opcion":"a","version":p["version"]})[1]["correcta"])
        self.assertNotIn("a",self.solicitar(f"/preguntas/{p['id']}/mitad?version={p['version']}")[1]["opciones_eliminadas"])
        otra=self.contexto()
        body["version"]=otra["version"]
        self.assertEqual(self.solicitar("/tutor/pista","POST",body)[0],200)
        self.assertEqual(self.generador.datos["enunciado"],otra["enunciado"])

    def test_pista_rechaza_solucion_y_permite_reintentar(self):
        p=self.contexto()
        body={"sesion":self.sesion(),"turno":1,"version":p["version"]}
        self.generador.fallo="solucion"
        self.assertEqual(self.solicitar("/tutor/pista","POST",body)[0],502)
        self.generador.fallo=None
        self.assertEqual(self.solicitar("/tutor/pista","POST",body)[0],200)
        self.assertEqual(self.generador.llamadas,2)

    def test_pista_recuperar_mismo_turno_otra_version(self):
        p=self.contexto()
        codigo,otra=self.solicitar(f"/preguntas/aleatoria/facil/prueba?ya_usadas={p['id']}")
        self.assertEqual(codigo,200)
        self.assertNotEqual(p["version"],otra["version"])
        body={"sesion":self.sesion(),"turno":11,"version":p["version"]}
        codigo,primera=self.solicitar("/tutor/pista","POST",body)
        self.assertEqual(codigo,200)
        body["version"]=otra["version"]
        codigo,recuperada=self.solicitar("/tutor/pista","POST",body)
        self.assertEqual(codigo,200)
        self.assertEqual(recuperada["version"],otra["version"])
        self.assertEqual(self.generador.datos["enunciado"],otra["enunciado"])
        self.assertEqual(self.generador.llamadas,2)
        self.assertEqual(self.solicitar("/tutor/pista","POST",body),(200,recuperada))
        body["version"]=p["version"]
        self.assertEqual(self.solicitar("/tutor/pista","POST",body),(200,primera))
        self.assertEqual(self.generador.llamadas,2)

    def test_pista_compatibilidad_con_cache_anterior(self):
        p=self.contexto()
        _,otra=self.solicitar(f"/preguntas/aleatoria/facil/prueba?ya_usadas={p['id']}")
        for misma_version in (True,False):
            with self.subTest(misma_version=misma_version):
                anterior={"sesion":self.sesion(),"turno":11,"version":p["version"]}
                clave=f"{anterior['sesion']}:pista:11"
                texto={**anterior,"texto":"Pista anterior que relaciona los datos del enunciado.","origen":"simulado"}
                with Session(self.engine) as db:
                    db.add(RespuestaTutor(id=clave,huella=hashlib.sha256(json.dumps(anterior,sort_keys=True).encode()).hexdigest(),contenido=texto))
                    db.commit()
                solicitud={**anterior,"version":p["version"] if misma_version else otra["version"]}
                llamadas=self.generador.llamadas
                codigo,recibida=self.solicitar("/tutor/pista","POST",solicitud)
                self.assertEqual(codigo,200)
                self.assertEqual(recibida["version"],solicitud["version"])
                self.assertEqual(self.generador.llamadas,llamadas+(0 if misma_version else 1))
                if misma_version:
                    self.assertEqual(recibida,texto)
                self.assertEqual(self.solicitar("/tutor/pista","POST",solicitud),(200,recibida))
                with Session(self.engine) as db:
                    self.assertEqual(db.get(RespuestaTutor,clave).contenido,texto)

    def test_resumen_completo_sin_requerir_compra(self):
        p=self.contexto()
        body=self.solicitud_resumen(p)
        codigo,resumen=self.solicitar("/tutor/resumen","POST",body)
        self.assertEqual(codigo,200)
        self.assertEqual((resumen["aciertos"],resumen["errores"],resumen["tiempos"]),(1,1,1))
        self.assertFalse(resumen["parcial"])
        self.assertIn("Pregunta 3 · Tiempo agotado",resumen["texto"])
        self.assertEqual(len(self.generador.datos["turnos"]),3)
        self.assertEqual(self.solicitar("/tutor/resumen","POST",body),(200,resumen))
        self.assertEqual(self.generador.llamadas,1)
        body["turnos"][0]["tiempo"]=21
        self.assertEqual(self.solicitar("/tutor/resumen","POST",body)[0],409)
        self.assertEqual(self.generador.llamadas,1)
        body["turnos"][0]["motivo"]="error"
        self.assertEqual(self.solicitar("/tutor/resumen","POST",body)[0],422)

    def test_resumen_no_admite_errores_inventados_ni_turnos_omitidos(self):
        p=self.contexto()
        body=self.solicitud_resumen(p,("a","a"))
        for fallo in ("inventado","faltante"):
            self.generador.fallo=fallo
            self.assertEqual(self.solicitar("/tutor/resumen","POST",body)[0],502)
        self.generador.fallo=None
        self.assertEqual(self.solicitar("/tutor/resumen","POST",body)[0],200)

    def test_historial_parcial_validacion_y_fallo(self):
        p=self.contexto()
        body=self.solicitud_resumen(p,("a",))
        body["total_turnos"]=10
        self.assertTrue(self.solicitar("/tutor/resumen","POST",body)[1]["parcial"])
        body["sesion"]=self.sesion()
        body["turnos"]*=2
        self.assertEqual(self.solicitar("/tutor/resumen","POST",body)[0],422)
        body["turnos"]=body["turnos"][:1]
        body["turnos"][0]["version"]="0"*32
        self.assertEqual(self.solicitar("/tutor/resumen","POST",body)[0],409)
        self.generador.fallo="offline"
        self.assertEqual(self.solicitar("/tutor/pista","POST",dict(sesion=self.sesion(),turno=1,version=p["version"]))[0],503)

    def test_clave_no_se_incluye_en_url_o_contenido(self):
        class Respuesta:
            def __enter__(self):return self
            def __exit__(self,*args):pass
            def read(self,n):return json.dumps({"candidates":[{"finishReason":"STOP","content":{"parts":[{"text":'{"pista":"Piensa en la relación entre los datos."}'}]}}]}).encode()
        with patch.dict("os.environ",{"GEMINI_API_KEY":"clave-falsa-de-prueba"}),patch("urllib.request.urlopen",return_value=Respuesta()) as abrir:
            self.assertIn("pista",Gemini().generar("orientar",{},{}))
            r=abrir.call_args.args[0]
            self.assertNotIn("clave-falsa-de-prueba",r.full_url)
            self.assertNotIn(b"clave-falsa-de-prueba",r.data)
            self.assertEqual(r.get_header("X-goog-api-key"),"clave-falsa-de-prueba")

if __name__=="__main__":
    import unittest
    unittest.main(verbosity=2)
