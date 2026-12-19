# Referencia de la tienda de Figma

Archivo: `tienda-figma.svg`, descargado desde el frame 10:4 del archivo g8R0hzWCq9e79BuR5eCllN el 13 de diciembre de 2026. Se conserva solo para estudio; Godot no lo importa ni lo muestra como una imagen.

Medidas tomadas de la exportación, en coordenadas del frame original de 1547 × 1048:

| Pieza | Posición / medida | Trazos |
|---|---|---|
| Ficha izquierda | x99, y153; 400 × 400 | Exterior 5 px; rectángulo interior y rectángulo redondeado a 11.5 px, ambos de 3 px; radio 28.5 px |
| Previsualización | x99, y564; 400 × 400 | Mismos tres contornos que la ficha |
| Catálogo | x509, y84; 940 × 880 | Mismo sistema de contornos, sin deformar las esquinas |
| Tarjetas | x551/x986; y127 + fila×162; 420 × 140 | Exterior de 3 px recortado por círculos de 23.5 px; interior de 2 px, con círculos de 24 px |
| Separación entre columnas | 15 px | Se conserva al mostrar solo los artículos desbloqueados |
| Comprar | x187, y450; 225 × 50 | Exterior de 3 px; rectángulo interior y cápsula de radio 18 px, ambos de 2 px |
| Icono de ficha | Centro (299,271), radio exterior 65 px | Aro de 3 px |
| Iconos de catálogo | Centro (621,197), radio exterior 42 px | Aro de 3 px |
| Encabezado | Ancho 400 px; líneas y87.5/90.5/141.5/144.5 | Lentes de 3 y 1 px de espesor central; rombos de 13 × 13 px |

El SVG también contiene textura por desplazamiento de 2 px y sombra interior de 10 px al 10 %. Los scripts nativos reproducen la geometría y un leve trazo irregular con antialias. No se pretende equivalencia píxel a píxel entre los filtros SVG de Figma y Godot.

Colores originales: borde #394747, nombres #313C3D, texto #E1F2F5. La base #4B6D79 corresponde a la composición del relleno #394747 al 70 % sobre el cielo #75C3EC. Las tarjetas toman #44616B. Los iconos existentes se neutralizan solo dentro de la tienda para que no introduzcan un azul más intenso.

Adaptaciones de contenido: existen siete artículos reales, no diez comodines ficticios. Se conservan el tamaño de tarjeta y la retícula al ocultar artículos aún bloqueados por nivel. La descripción larga de la ficha necesita varias líneas; el botón mantiene 225 × 50 y contiene el precio con la moneda; la ficha se centra como un bloque de 364 × 311.5, con márgenes superior e inferior de 44.25, y el icono mide 105 × 105 tras los ajustes solicitados el 14 de diciembre. El botón Continuar reutiliza sus mismos contornos. Las vistas previas usan controles nativos y muestran únicamente el HUD relevante para cada efecto.
