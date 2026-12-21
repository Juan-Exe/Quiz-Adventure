from sqlalchemy.orm import Session
from app.desempeno import Registro, Respuesta
from app.docencia import MiembroGrupo
from app.escritas import Entrega
from app.models import PreguntaVersion
from app.perfil import Resultado
from app.reportes import fecha
from tests.test_docencia import CasoDocente


class DatosReportes(CasoDocente):
    def partida(self, alumno, dia, puntos, turnos):
        with Session(self.engine) as db:
            clave = f"{db.query(Registro).count()+1:032x}"
            datos = dict(partida=clave, estudiante_id=alumno, fecha=fecha(dia), huella="a"*64)
            if puntos is not None:
                db.add(Resultado(**datos, puntos_medios=int(puntos*2), niveles=1, desenlace="derrota"))
            reg = Registro(**datos, total=len(turnos) if puntos is not None else len(turnos)+1)
            db.add(reg)
            for i, (c, r, ms, usos) in enumerate(turnos, 1):
                version = f"{c or 0:032x}"
                if not db.get(PreguntaVersion, version):
                    db.add(PreguntaVersion(id=version, huella=version*2, contenido={"id":1}))
                    db.flush()
                reg.respuestas.append(Respuesta(orden=i, pregunta_id=1, version=version, competencia_id=c,
                    dificultad="facil", resultado=r, seleccion="" if r=="tiempo" else "a", tiempo_ms=ms, comodines=usos))
            db.commit()
            return clave

    def escrita(self, estado):
        with Session(self.engine) as db:
            db.add(Entrega(estudiante_id=self.ana, pregunta_id=1, rubrica_id=1, actividad={},
                           texto="Ejemplo", estado=estado))
            db.commit()


class Panel(DatosReportes):
    def test_filtros(self):
        self.partida(self.ana,"2026-01-01",10.5,[(1,"acierto",75000,[]),(2,"error",1000,["mitad"])])
        self.partida(self.ana,"2026-01-31",None,[(1,"tiempo",150000,["tutor"])])
        self.partida(self.ana,"2026-02-01",0,[(None,"error",3000,[])])
        ruta = f"estudiantes/{self.ana}"
        filtros = "?grupo_id=1&periodo=2026-01&competencia=LC"
        fila, = self.pedir("estudiantes"+filtros+"&buscar=ANA")["items"]
        ficha = self.pedir(ruta+filtros)
        self.assertEqual(fila["puntos_acumulados"], ficha["resumen"]["puntos_acumulados"])
        self.assertEqual(fila["puntos_acumulados"]["valor"],10.5)
        self.assertEqual(fila["partidas_finalizadas"],1)
        self.assertEqual(ficha["respuestas"]["porcentaje_aciertos"],50)
        self.assertEqual(ficha["respuestas"]["tiempo_promedio_s"],112.5)
        self.assertEqual(ficha["ayudas"]["por_tipo"]["tutor"],1)
        self.assertEqual([p["parcial"] for p in ficha["historial"]["items"]],[True,False])
        self.assertEqual(self.pedir(ruta+"?desde=2026-01-01&hasta=2026-01-31&competencia=LC")["respuestas"],ficha["respuestas"])
        cero = self.pedir(ruta+"?periodo=2026-02")
        self.assertTrue(cero["resumen"]["puntos_acumulados"]["disponible"])
        self.assertEqual(cero["por_competencia"]["sin_clasificar"]["porcentaje_aciertos"],0)
        self.assertIsNone(cero["por_competencia"]["LC"]["porcentaje_aciertos"])
        for estado in ("pendiente","revisada"):
            self.escrita(estado)
            self.assertEqual(self.pedir(ruta+filtros),ficha)

    def test_ambito_y_vacio(self):
        for ruta in ("estudiantes",f"estudiantes/{self.ana}"):
            self.permisos(ruta)
            self.pedir(ruta+"?grupo_id=2",codigo=404)
            for q in ("periodo=2026-13","desde=2026-01-30&hasta=2026-01-01","competencia=XXX","tamano=0","docente_id=2"):
                self.pedir(ruta+"?"+q,codigo=422)
        self.pedir(f"estudiantes/{self.luis}",codigo=404)
        self.pedir(f"estudiantes/{self.ana}",self.b,404)
        self.pedir("estudiantes/xyz",codigo=422)
        self.assertFalse(self.pedir("estudiantes")["items"][0]["puntos_acumulados"]["disponible"])
        self.assertEqual(self.pedir("estudiantes?pagina=2&tamano=1",self.admin)["total"],3)
        with Session(self.engine) as db:
            db.add(MiembroGrupo(grupo_id=2,estudiante_id=self.ana))
            db.commit()
        self.assertEqual(len(self.pedir("estudiantes")["items"][0]["grupos"]),1)
        self.assertEqual(self.pedir("estudiantes",self.admin)["total"],3)
