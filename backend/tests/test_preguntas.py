import json
import secrets
import threading
import time
import unittest
import urllib.error
import urllib.request

import uvicorn
from sqlalchemy.orm import Session
from app.acceso import Estudiante
from app.models import Pregunta

from tests.fixture_server import crear_fixture
from tests.test_perfil import partida, versiones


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
        api = cls()
        datos = dict(correo="autor@example.com", clave="AutorTemporal123!")
        assert api.solicitar("/acceso/registro", "POST", dict(datos, nombre="Autor"))[0] == 201
        with Session(cls.engine) as db:
            db.query(Estudiante).filter_by(correo=datos["correo"]).one().rol = "admin"
            db.commit()
        cls.token = api.solicitar("/acceso/inicio", "POST", datos)[1]["token"]

    @classmethod
    def tearDownClass(cls):
        cls.servidor.should_exit = True
        cls.hilo.join(timeout=10)
        cls.engine.dispose()

    def solicitar(self, ruta, metodo="GET", datos=None):
        cuerpo = None if datos is None else json.dumps(datos).encode()
        solicitud = urllib.request.Request(self.base + ruta, data=cuerpo, method=metodo,
            headers={"Content-Type": "application/json", **(
                {"Authorization": "Bearer " + self.token} if getattr(self, "token", None) else {})})
        try:
            respuesta = urllib.request.urlopen(solicitud, timeout=5)
        except urllib.error.HTTPError as error:
            respuesta = error
        with respuesta:
            contenido = respuesta.read()
            return respuesta.code, json.loads(contenido) if contenido else None

    def pregunta(self, **cambios):
        return dict(competencia="RC", tema_id=1, explicacion="Dos pares suman cuatro.",
            capacidad="Sumar", enunciado="¿Cuánto es 2 + 2?", respuesta_a="4",
            respuesta_b="3", respuesta_c="2", respuesta_d="1", correcta="a", dificultad="facil") | cambios

    def test_catalogo(self):
        catalogo = self.solicitar("/preguntas/catalogo")[1]
        self.assertEqual([c["codigo"] for c in catalogo], ["LC", "RC", "CC", "CE", "ING"])
        for c in catalogo:
            datos = self.pregunta(competencia=c["codigo"], tema_id=c["temas"][0]["id"])
            codigo, p = self.solicitar("/preguntas", "POST", datos)
            self.assertEqual(codigo, 201, p)
            self.assertEqual(p["competencia"], c["codigo"])
            self.assertEqual(self.solicitar(f"/preguntas/{p['id']}", "DELETE")[0], 204)
        for cambios in [dict(competencia=c) for c in ("rc", "RÇ", "OTRA", "LC")] + [
                dict(tema_id=999), dict(competencia_id=2), dict(estado="publicada"), dict(rol="admin")]:
            self.assertEqual(self.solicitar("/preguntas", "POST", self.pregunta(**cambios))[0], 422)

    def test_permisos(self):
        self.token = None
        datos = dict(correo="alumno@example.com", clave="Estudiante123!")
        self.assertIn(self.solicitar("/acceso/registro", "POST", dict(datos, nombre="Alumno", rol="admin"))[0], (400,422))
        self.assertEqual(self.solicitar("/acceso/registro", "POST", dict(datos, nombre="Alumno"))[0], 201)
        for esperado in (401, 403):
            for ruta, metodo, cuerpo in [("", "GET", None), ("/1","GET",None), ("","POST",self.pregunta()),
                    ("/1","PUT",self.pregunta()),("/1/publicar","POST",None),
                    ("/1/desactivar","POST",None),("/1","DELETE",None)]:
                self.assertEqual(self.solicitar("/preguntas"+ruta,metodo,cuerpo)[0], esperado)
            self.token = self.solicitar("/acceso/inicio","POST",datos)[1]["token"]

    def test_crud_y_calificacion(self):
        codigo, creada = self.solicitar("/preguntas", "POST", self.pregunta())
        self.assertEqual(codigo, 201)
        ruta = f"/preguntas/{creada['id']}"
        self.assertEqual(self.solicitar(ruta)[0], 200)
        juego = "/preguntas/aleatoria/facil/aritmetica"
        self.assertEqual(self.solicitar(juego)[0], 404)
        self.assertEqual(self.solicitar(ruta+"/publicar","POST")[0], 200)
        self.assertEqual(self.solicitar(juego)[0], 200)
        self.assertTrue(self.solicitar(ruta+"/responder", "POST", {"opcion": "a"})[1]["correcta"])
        self.assertFalse(self.solicitar(ruta+"/responder", "POST", {"opcion": "b"})[1]["correcta"])
        self.assertEqual(self.solicitar(ruta+"/responder", "POST", {"opcion": "e"})[0], 422)
        codigo, editada = self.solicitar(ruta, "PUT", self.pregunta(correcta="b"))
        self.assertEqual(codigo, 200)
        self.assertEqual(editada["correcta"], "b")
        self.assertTrue(self.solicitar(ruta+"/responder", "POST", {"opcion": "b"})[1]["correcta"])
        self.assertEqual(self.solicitar(ruta, "DELETE")[0], 409)
        self.assertEqual(self.solicitar(ruta+"/desactivar","POST")[0], 200)
        self.assertEqual(self.solicitar(juego)[0], 404)
        self.assertEqual(self.solicitar(ruta, "DELETE")[0], 409)

    def test_master_pendiente(self):
        with Session(self.engine) as db:
            master = db.query(Pregunta).filter_by(dificultad="master")
            self.assertEqual(master.update(dict(clasificacion="pendiente_revision",tema_id=None)),10)
            db.commit()
            try:
                self.assertEqual(self.solicitar("/preguntas/conteo/por-dificultad")[1]["master"],0)
                self.assertEqual(self.solicitar("/preguntas/temas/master")[1],[])
                self.assertEqual(self.solicitar("/preguntas/aleatoria/master/prueba")[0],404)
            finally:
                master.update(dict(clasificacion="clasificada",tema_id=10))
                db.commit()

    def test_reclasificar_y_republicar_legado(self):
        with Session(self.engine) as db:
            p = Pregunta(**{k:v for k,v in self.pregunta().items() if k != "competencia"},
                         tema="aritmetica", estado="publicada", clasificacion="clasificada")
            p.explicacion = None
            db.add(p)
            db.commit()
            ruta = f"/preguntas/{p.id}"
        self.assertEqual(self.solicitar(ruta+"/desactivar","POST")[0],200)
        self.assertEqual(self.solicitar(ruta+"/publicar","POST")[0],422)
        self.assertEqual(self.solicitar(ruta,"PUT",self.pregunta(explicacion=" "))[0],422)
        self.assertEqual(self.solicitar(ruta,"PUT",self.pregunta(tema_id=2))[0],200)
        self.assertEqual(self.solicitar(ruta+"/publicar","POST")[0],200)
        self.assertEqual(self.solicitar("/preguntas/aleatoria/facil/algebra")[1]["id"],p.id)
        self.assertEqual(self.solicitar(ruta+"/desactivar","POST")[0],200)

    def test_escritas(self):
        pedir = self.solicitar
        datos = dict(competencia="CE", tema_id=8, dificultad="facil", tipo="respuesta_abierta",
                     capacidad="Argumentar", enunciado="Defiende una postura.", explicacion="Usa evidencia.")
        self.assertEqual(pedir("/preguntas","POST",dict(datos,rubrica_id=99))[0],422)
        self.assertEqual(pedir("/preguntas","POST",dict(datos,competencia="RC",tema_id=1))[0],422)
        _, p = pedir("/preguntas","POST",datos)
        url = f"/preguntas/{p['id']}"
        self.assertEqual(pedir(url+"/publicar","POST")[0],422)
        self.assertEqual(pedir(url,"PUT",dict(datos,rubrica_id=1))[0],200)
        self.assertEqual(pedir(url+"/publicar","POST")[0],200)
        self.assertEqual(pedir("/preguntas/aleatoria/facil/argumentacion")[0],404)
        autor = self.token
        self.token = None
        self.assertEqual(pedir("/escritas")[0],401)
        cuenta = dict(correo="texto@example.com",clave="Estudiante123!")
        self.assertEqual(pedir("/acceso/registro","POST",dict(cuenta,nombre="Texto"))[0],201)
        alumno = self.token = pedir("/acceso/inicio","POST",cuenta)[1]["token"]
        self.assertEqual(pedir("/perfil/resultados","POST",partida(versiones(self.engine)))[0],200)
        actividad, = pedir("/escritas")[1]
        rubrica = actividad["rubrica"]
        self.assertEqual(len(rubrica["criterios"]),3)
        def estadisticas():
            return [pedir(ruta) for ruta in ("/perfil","/perfil/desempeno")]
        antes = estadisticas()
        self.assertGreater(antes[0][1]["puntos"],0)
        self.assertEqual(len(antes[1][1]["partidas"][0]["turnos"]),15)
        enviar = f"/escritas/{p['id']}/entregas"
        self.assertEqual(pedir(enviar,"POST",dict(texto="Mi tesis",estado="revisada"))[0],422)
        codigo, entrega = pedir(enviar,"POST",dict(texto="Mi tesis y mis razones."))
        self.assertEqual((codigo,entrega["estado"]),(201,"pendiente"))
        self.assertEqual(estadisticas(),antes)
        self.assertEqual(pedir("/perfil/escritas")[1][0]["revision"],None)
        self.assertEqual(pedir("/entregas-texto")[0],403)
        rubrica.pop("id")
        rubrica["criterios"] = ["Otro criterio"]
        self.assertEqual(pedir("/rubricas/1","PUT",rubrica)[0],403)
        self.token = autor
        self.assertEqual(pedir("/perfil/escritas")[1],[])
        self.assertEqual(pedir("/rubricas/1","PUT",rubrica)[0],200)
        self.assertEqual(len(pedir("/entregas-texto")[1]),1)
        ruta = f"/entregas-texto/{entrega['id']}/revisar"
        revision = dict(valoraciones=[2,3,1],comentarios="Amplía la conclusión.")
        self.assertEqual(pedir(ruta,"POST",revision)[0],200)
        self.assertEqual(pedir(ruta,"POST",revision)[0],409)
        self.token = alumno
        self.assertEqual(pedir("/perfil/escritas")[1][0]["revision"],revision)
        self.assertEqual(estadisticas(),antes)

    def test_historial_y_tutor_tras_editar(self):
        _, nueva = self.solicitar("/preguntas","POST",self.pregunta())
        url = f"/preguntas/{nueva['id']}"
        self.assertEqual(self.solicitar(url+"/publicar","POST")[0],200)
        _, p = self.solicitar("/preguntas/aleatoria/facil/ARITM%C3%89TICA")
        turno = dict(orden=1,version=p["version"],seleccion="a",tiempo=20,comodines=[])
        self.assertTrue(self.solicitar(url+"/responder","POST",dict(version=p["version"],opcion="a"))[1]["correcta"])
        parcial = dict(partida=secrets.token_hex(16),total_turnos=2,
                       turnos=[dict(turno,doble=False,escudo=False)])
        self.assertEqual(self.solicitar("/perfil/parciales","POST",parcial)[0],200)
        cambios = self.pregunta(competencia="LC",tema_id=6,enunciado="Otro texto",correcta="b")
        self.assertEqual(self.solicitar(url,"PUT",cambios)[0],200)
        self.assertEqual(self.solicitar(url+"/desactivar","POST")[0],200)
        t = self.solicitar("/perfil/desempeno")[1]["partidas"][0]["turnos"][0]
        self.assertEqual((t["enunciado"],t["competencia_id"],t["resultado"]),(p["enunciado"],2,"acierto"))
        datos = dict(sesion=secrets.token_hex(16),desenlace="derrota",total_turnos=1,
                     turnos=[dict(turno,motivo="acierto",descartadas=[])])
        self.assertIn(p["enunciado"],self.solicitar("/tutor/resumen","POST",datos)[1]["texto"])

    def test_validacion_al_crear_y_editar(self):
        _, creada = self.solicitar("/preguntas", "POST", self.pregunta())
        ruta = f"/preguntas/{creada['id']}"
        casos = [dict(tema=""), dict(tema="   "), dict(explicacion="\n\t"),
            dict(tema="T"*101), dict(respuesta_a="x"*256),
            dict(respuesta_b=" 4 "), dict(respuesta_a="IGUAL", respuesta_b="igual"),
            dict(respuesta_a="dos palabras", respuesta_b=" DOS   PALABRAS "),
            dict(correcta="z"), dict(dificultad="invalida")]
        for campo in ["enunciado","correcta","capacidad", *[f"respuesta_{l}" for l in "abcd"]]:
            datos = self.pregunta()
            del datos[campo]
            codigo, p = self.solicitar("/preguntas","POST",datos)
            self.assertEqual(codigo,201)
            url = f"/preguntas/{p['id']}"
            self.assertEqual(self.solicitar(url+"/publicar","POST")[0],422)
            self.assertEqual(self.solicitar(url,"DELETE")[0],204)
        for cambios in casos:
            with self.subTest(cambios=cambios):
                self.assertEqual(self.solicitar("/preguntas", "POST", self.pregunta(**cambios))[0], 422)
                self.assertEqual(self.solicitar(ruta, "PUT", self.pregunta(**cambios))[0], 422)
        self.assertEqual(self.solicitar(ruta)[1]["respuesta_a"], "4")
        self.solicitar(ruta, "DELETE")

    def test_normaliza_espacios_y_limites_validos(self):
        codigo, creada = self.solicitar("/preguntas", "POST", self.pregunta(respuesta_a=" " + "x"*255 + " "))
        self.assertEqual(codigo, 201)
        self.assertEqual(creada["tema"], "aritmetica")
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
                _, creada = self.solicitar(ruta+"/publicar","POST")
                for _ in range(12):
                    codigo, ayuda = self.solicitar(ruta + "/mitad")
                    self.assertEqual(codigo, 200)
                    self.assertEqual(set(ayuda), {"id", "opciones_eliminadas"})
                    self.assertEqual(ayuda["id"], creada["id"])
                    eliminadas = set(ayuda["opciones_eliminadas"])
                    self.assertEqual(len(eliminadas), 2)
                    self.assertTrue(eliminadas <= set("abcd") - {correcta})
                self.assertEqual(self.solicitar(ruta)[1], creada)
                self.solicitar(ruta+"/desactivar", "POST")
        self.assertEqual(self.solicitar("/preguntas/99999999/mitad")[0], 404)


if __name__ == "__main__":
    unittest.main(verbosity=2)
