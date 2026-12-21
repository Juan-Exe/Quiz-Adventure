from unittest.mock import patch

from sqlalchemy.orm import Session
from app.models import RespuestaTutor
from tests.test_reportes import DatosReportes


class Seguimiento(DatosReportes):
    ruta = "seguimiento?desde=2025-12&hasta=2026-02"

    def test_meses(self):
        self.partida(self.ana,"2025-12-31",0,[(1,"error",2000,[])]*5)
        self.partida(self.ana,"2026-01-01",10,[(1,"acierto",3000,["mitad","tutor"])]*4+
                     [(1,"error",2000,[]),(2,"acierto",2000,[])])
        self.partida(self.ana,"2026-02-01",None,[(1,"acierto",1000,[])])
        d = self.pedir(self.ruta)
        dic, ene, feb = d["por_competencia"]["LC"]
        self.assertEqual(ene["delta_porcentaje_aciertos"],80)
        self.assertEqual(ene["tendencia"],"mejora")
        self.assertEqual(ene["con_ayuda"]["porcentaje_aciertos"],100)
        self.assertEqual(ene["sin_ayuda"]["porcentaje_aciertos"],0)
        self.assertFalse(dic["con_ayuda"]["disponible"])
        self.assertEqual(ene["por_comodin"]["tutor"],4)
        self.assertEqual((ene["n_preguntas"],ene["n_respuestas"],ene["n_partidas"]),(1,5,1))
        self.assertEqual(feb["n_parciales"],1)
        self.assertIsNone(feb["tendencia"])
        self.assertIsNone(d["por_competencia"]["RC"][1]["tendencia"])
        with patch.dict("os.environ",DOCENCIA_MINIMO_OBSERVACIONES="6"):
            self.assertIsNone(self.pedir(self.ruta)["por_competencia"]["LC"][1]["tendencia"])
        self.escrita("pendiente")
        self.assertEqual(self.pedir(self.ruta),d)

    def test_tutor(self):
        propia = self.partida(self.ana,"2026-01-02",10,[(None,"acierto",2000,[])])
        ajena = self.partida(self.luis,"2026-01-03",20,[])
        antigua = self.partida(self.ana,"2025-11-30",10,[])
        with Session(self.engine) as db:
            for clave, tipo in [(propia,"resumen"),(ajena,"resumen"),(antigua,"resumen"),(propia,"pista:1")]:
                db.add(RespuestaTutor(id=f"{clave}:{tipo}",huella="a"*64,
                    contenido=dict(sesion=clave, texto="Consejo",origen="simulado")))
            db.commit()
        d = self.pedir(self.ruta)
        t, = d["orientacion_tutor"]
        self.assertEqual(t["partida"],propia)
        self.assertEqual(d["por_competencia"]["sin_clasificar"][1]["total"],1)
        self.assertIn("no es calificación",d["etiqueta_tutor"])

    def test_alcance(self):
        self.permisos(self.ruta)
        for extra in ("&grupo_id=2",f"&estudiante_id={self.luis}",f"&grupo_id=1&estudiante_id={self.luis}"):
            self.pedir(self.ruta+extra,codigo=404)
        self.pedir(self.ruta+f"&grupo_id=1&estudiante_id={self.luis}",self.admin,404)
        for desde in ("2024-02","2026-03","2026-13","mes"):
            self.pedir(f"seguimiento?desde={desde}&hasta=2026-02",codigo=422)
        self.pedir(self.ruta+"&minimo=1",codigo=422)


def validar_edge():
    """Prueba opcional con Node, Playwright y Edge locales sobre SQLite desechable."""
    import os
    import subprocess
    from app.acceso import Estudiante, hasher
    caso = DatosReportes()
    caso.setUp()
    try:
        clave = caso.partida(caso.ana, "2026-12-15", 10, [(1, "acierto", 75000, ["mitad"])])
        with Session(caso.engine) as db:
            for i in [caso.a, caso.admin]:
                db.get(Estudiante, i).clave_hash = hasher.hash("prueba-local")
            db.get(Estudiante, caso.ana).nombre = "<img src=x onerror=alert(1)> Ana"
            db.add(RespuestaTutor(id=clave+":resumen", huella="a"*64, contenido=dict(
                sesion=clave, texto="<img src=x onerror=alert(2)> Tutor", origen="simulado")))
            db.commit()
        subprocess.run(["node", "-"], input=EDGE.encode(), check=True, env=dict(os.environ, URL_FIX=caso.url))
    finally:
        caso.doCleanups()


EDGE = r"""
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
(async()=>{
  const b=await chromium.launch({channel:'msedge'});
  console.log('Edge',b.version());
  try {
    for(const width of [1280,375]) {
      const p=await b.newPage({viewport:{width,height:width===375?812:720}});
      p.setDefaultTimeout(5000);
      const errors=[];
      p.on('console',m=>{if(m.type()==='error') errors.push(m.text())});
      p.on('pageerror',e=>errors.push(e.message));
      p.on('dialog',async d=>{errors.push(d.message());await d.dismiss()});
      const btn=name=>p.getByRole('button',{name,exact:true});
      const check=async()=>{
        const info=await p.evaluate(()=>[document.documentElement.scrollWidth,
          document.documentElement.clientWidth,document.querySelectorAll('#panel img').length]);
        console.log(width,await p.locator('h1').innerText(),info,errors);
        assert.equal(info[0],info[1]);
        assert.equal(info[2],0);
        if(await p.locator('#panel').isVisible()){
          const color=await p.locator('#panel').evaluate(e=>getComputedStyle(e).color);
          assert.equal(color,'rgb(236, 246, 234)');
        }
        assert.deepEqual(errors,[]);
      };
      await p.goto(process.env.URL_FIX+'/admin');
      try {
        for(const user of ['a','admin']) {
          await p.locator('[name=correo]').fill(user+'@example.org');
          await p.locator('[name=clave]').fill('prueba-local');
          await btn('Entrar').click();
          await btn('Estudiantes').waitFor();
          await check();
          if(user==='admin') {
            await btn('Cuentas y grupos').click();
            await p.locator('#panel summary').first().waitFor();
            await check();
          } else {
            assert.equal(await btn('Cuentas y grupos').count(),0);
            await btn('Estudiantes').hover();
            const colores=await btn('Estudiantes').evaluate(e=>{
              const s=getComputedStyle(e);
              return [s.backgroundColor,s.borderTopColor,s.boxShadow];
            });
            assert.deepEqual(colores,['rgb(36, 116, 121)','rgb(130, 198, 179)','none']);
            await btn('Estudiantes').click();
            await p.locator('#panel [name=buscar]').fill('ana');
            await btn('Buscar').click();
            const ana=p.getByRole('button',{name:/<img/});
            await ana.waitFor();
            await check();
            await ana.click();
            await p.getByText('Historial (UTC)').waitFor();
            await check();
            await btn('Estadísticas').click();
            await p.getByText('Puntuación interna',{exact:true}).waitFor();
            await p.locator('#panel [name=variable]').selectOption('puntaje');
            await btn('Comparar').click();
            await p.getByText('Puntaje de partida · puntos',{exact:true}).waitFor();
            await check();
            await btn('Seguimiento').click();
            await p.locator('#panel [name=desde]').fill('2026-11');
            await p.locator('#panel [name=hasta]').fill('2026-12');
            await btn('Ver evolución').click();
            await p.locator('#panel summary').filter({hasText:'simulado'}).click();
            await p.locator('#panel p').filter({hasText:/<img.*Tutor/}).waitFor();
            await check();
          }
          await btn('Cerrar sesión').click();
          await btn('Entrar').waitFor();
          assert.equal(await p.locator('#panel').textContent(),'');
        }
      } catch(e) {
        console.error(errors,await p.locator('#aviso').textContent(),await p.locator('#panel').innerText());
        throw e;
      }
      await p.close();
    }
  } finally {await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
"""


if __name__ == "__main__":
    validar_edge()
