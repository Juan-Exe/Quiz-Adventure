import unittest
from unittest.mock import patch

from app.estadistica import resumen, z
from tests.test_reportes import DatosReportes


class Descriptivos(unittest.TestCase):
    def test_conocidos(self):
        d = resumen([10,20,20,30])
        self.assertEqual([d[k] for k in ("media","mediana","moda","minimo","maximo","n")],[20,20,20,10,30,4])
        self.assertAlmostEqual(d["desviacion_estandar"],50**0.5)
        self.assertAlmostEqual(z(30,d,4),2**0.5)
        self.assertIsNone(z(30,d,5))

    def test_extremos(self):
        for xs in ([],[4],[4]*6):
            self.assertIsNone(z(4,resumen(xs),5))
        self.assertIsNone(resumen([])["media"])
        self.assertEqual(resumen([1,2,3])["modas"],[])
        self.assertEqual(resumen([2,1,1,2,3])["modas"],[1,2])
        self.assertEqual(resumen([2,2])["desviacion_estandar"],0)


class Estadisticas(DatosReportes):
    def test_seguridad(self):
        ruta = "estadisticas?variable=puntaje"
        self.permisos(ruta)
        self.pedir(ruta+"&grupo_id=2",codigo=404)
        for q in ("","?variable=total","?variable=puntaje&minimo=1","?variable=puntaje&competencia=RC"):
            self.pedir("estadisticas"+q,codigo=422)
        self.assertEqual(self.pedir(ruta)["motivo"],"sin_observaciones")

    def test_variables(self):
        self.partida(self.ana,"2026-01-01",10,[(1,"error",2000,[])])
        self.partida(self.ana,"2026-01-02",20,[(1,"acierto",1000,[])])
        self.partida(self.ana,"2026-01-03",None,[(2,"tiempo",150000,[])])
        self.partida(self.luis,"2026-01-01",25,[(1,"acierto",1000,[])])
        ruta = "estadisticas?periodo=2026-01&variable="
        self.assertEqual(self.pedir(ruta+"puntaje")["media"],15)
        self.assertEqual(self.pedir(ruta+"tiempo")["media"],51)
        self.assertEqual(self.pedir(ruta+"aciertos&competencia=LC")["media"],50)
        antes = self.pedir(ruta+"aciertos")
        self.escrita("pendiente")
        self.assertEqual(self.pedir(ruta+"aciertos"),antes)
        with patch.dict("os.environ",DOCENCIA_MINIMO_OBSERVACIONES="2"):
            d = self.pedir(ruta+"puntaje",self.admin)
            self.assertEqual((d["n"],d["media"]),(2,20))
            self.assertEqual({a["z"] for a in d["estudiantes"]},{None,1,-1})
            self.assertIn("ICFES",d["advertencia"])
            self.partida(self.ana,"2026-01-04",45,[])
            self.assertEqual(self.pedir(ruta+"puntaje",self.admin)["motivo"],"desviacion_cero")
