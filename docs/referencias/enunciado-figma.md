# Enunciado de Figma: referencia de geometría

Fuente: frame «Enunciado» del archivo `g8R0hzWCq9e79BuR5eCllN`, exportado el 14 de diciembre de 2026. `enunciado-figma.svg` se conserva para estudio; el juego no lo carga como imagen.

El frame de 1627 × 378 contiene un panel en (91, 70), de 1445 × 235. Su relleno es #394747 al 70 %. El rectángulo exterior tiene trazo de 5 px hacia dentro; el interior está a 11 px y tiene trazo de 2 px.

Las caras triangulares de las cuatro esquinas miden 44 px por lado recto, con relleno #4B6C7B. Se dibujan después de los rectángulos para tapar sus cruces. El borde exterior triangular equivale a un trazo de 5 px hacia fuera, con unión a inglete; no es un trazo centrado en el triángulo de relleno. El contorno pequeño tiene trazo exterior de 2 px efectivos. La adaptación nativa normaliza sus pequeñas diferencias de un píxel a un margen de 6 px y lado de 34 px, reflejados en las cuatro esquinas.

La sombra del panel es interior, de 10 px y negro al 10 %. Las esquinas tienen sombra interior desplazada 9 px hacia el centro (el original inferior usa 10 px); la adaptación refleja 9 px en las cuatro para mantener simetría. En la previsualización las medidas se reducen con sus parámetros de esquina y grosor.

Implementación compartida por combate y previsualización: `game/scripts/hud/marco_decorado.gd`. El centro del marco se adapta al espacio disponible; las esquinas conservan su tamaño propio. Los trazos mantienen el acabado texturizado nativo y antialias. No se pretende equivalencia píxel a píxel con los filtros de desplazamiento del SVG.
