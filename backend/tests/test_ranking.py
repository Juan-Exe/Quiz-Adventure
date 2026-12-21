from sqlalchemy.orm import Session

from app.acceso import Estudiante, Sesion
from app.ranking import router
from tests.test_perfil import versiones
from tests.test_reportes import DatosReportes


class Ranking(DatosReportes):
    def setUp(self):
        super().setUp()
        self.api.server.config.app.include_router(router)

    def tabla(self, consulta="", actor=None):
        return self.pedir("/ranking" + consulta, actor)

    def sumar(self, alumno, puntos):
        self.partida(alumno, "2026-01-01", puntos, [(1, "acierto", 4000, [])])

    def test_r01_r06_empate_paginas_y_posicion(self):
        for alumno, valor in [(self.ana, 100), (self.luis, 100), (self.eva, 90)]:
            self.sumar(alumno, valor)
        with Session(self.engine) as db:
            for alumno in (self.ana, self.luis):
                db.get(Estudiante, alumno).nombre = "Igual"
            db.commit()
        datos = self.tabla(actor=self.ana)
        self.assertEqual(datos["tamano"], 20)
        self.assertEqual([f["puesto"] for f in datos["items"]], [1, 1, 3])
        self.assertEqual([f["yo"] for f in datos["items"]], [True, False, False])
        for pagina in (1, 2, 3):
            fila = self.tabla(f"?tamano=1&pagina={pagina}", self.ana)
            self.assertEqual(fila["items"], [datos["items"][pagina - 1]])
        self.assertEqual(self.tabla("?tamano=1", self.eva)["mi_posicion"],
                         {"puesto": 3, "puntos": 90})

    def test_r02_r09_r10_r13(self):
        self.sumar(self.ana, 10.5)
        inicial = self.tabla()
        self.assertEqual([(f["puesto"], f["puntos"]) for f in inicial["items"]],
                         [(1, 10.5), (2, 0), (2, 0)])
        self.sumar(self.ana, None)
        for estado in ("pendiente", "revisada"):
            self.escrita(estado)
            self.assertEqual(self.tabla(), inicial)

    def test_r07_r08_cierre(self):
        ids = versiones(self.engine)
        datos = dict(partida="f"*32, desenlace="victoria", compras=[], puntos_medios=440,
                     turnos=[dict(version=v, seleccion="a", tiempo=75, doble=False,
                                  escudo=False) for v in ids])
        self.sumar(self.luis, 10)
        self.assertEqual(self.tabla(actor=self.ana)["mi_posicion"]["puesto"], 2)
        for _ in range(2):
            self.pedir("/perfil/resultados", self.ana, 200, "POST", datos)
            self.assertEqual(self.tabla(actor=self.ana)["mi_posicion"],
                             {"puesto": 1, "puntos": 220})
            self.assertEqual(self.pedir("/perfil", self.ana)["puntos"], 220)

    def test_r11_r12(self):
        self.sumar(self.a, 200)
        self.sumar(self.admin, 300)
        self.assertEqual(self.tabla()["total"], 3)
        with Session(self.engine) as db:
            db.query(Estudiante).filter_by(rol="estudiante").update({"rol": "profesor"})
            db.commit()
        tabla = self.tabla()
        self.assertEqual((tabla["items"], tabla["total"], tabla["mi_posicion"]), ([], 0, None))

    def test_r14_r15(self):
        nombre = "<img src=x onerror=alert(1)>"
        with Session(self.engine) as db:
            db.get(Estudiante, self.ana).nombre = nombre
            db.commit()
        tabla = self.tabla(actor=self.ana)
        self.assertEqual(set(tabla), {"pagina", "tamano", "total", "ambito", "items", "mi_posicion"})
        self.assertEqual(set(tabla["mi_posicion"]), {"puesto", "puntos"})
        for fila in tabla["items"]:
            self.assertEqual(set(fila), {"puesto", "nombre", "puntos", "yo"})
            if fila["yo"]:
                self.assertEqual(fila["nombre"], nombre)

    def test_permisos(self):
        self.pedir("/ranking", 0, 401)
        for actor in (self.admin, self.a, self.ana):
            self.assertEqual(self.tabla(actor=actor)["total"], 3)
        for actor in (self.admin, self.a):
            self.assertEqual(self.tabla("?grupo_id=1", actor)["items"][0]["nombre"], "Ána")
            self.assertEqual(self.tabla("?grupo_id=1", actor)["total"], 1)
        self.pedir("/ranking?grupo_id=1", self.ana, 403)
        self.pedir("/ranking?grupo_id=2", self.a, 404)
        self.pedir("/ranking?grupo_id=999", self.admin, 404)
        for q in ("pagina=0", "tamano=0", "tamano=101", "grupo_id=0", "grupo_id=abc",
                  "periodo=2026-01", "competencia=LC", "id=1"):
            self.pedir("/ranking?" + q, self.a, 422)
        with Session(self.engine) as db:
            db.query(Sesion).update({"vence": 0})
            db.commit()
        self.pedir("/ranking", self.ana, 401)
