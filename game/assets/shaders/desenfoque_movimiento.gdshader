shader_type canvas_item;

// Desenfoque de movimiento direccional.
//
// Promedia varias muestras de la textura desplazadas a lo largo de un
// eje, de modo que el sprite se difumina en la direccion en que se
// mueve, como el arrastre que deja un objeto rapido ante la camara.
// La escena corre en GL Compatibility, asi que el muestreo se hace con
// un numero fijo de pasos y sin funciones de derivadas, que ese
// backend no garantiza.

// Direccion y fuerza del arrastre, en fraccion del tamano del sprite.
// Su longitud define cuanto se difumina: 0 deja la imagen nitida.
uniform vec2 desplazamiento = vec2(0.0, 0.0);

// Muestras del barrido. Mas muestras suavizan el rastro a cambio de
// coste; 12 basta para un sprite de pantalla completa.
uniform int muestras : hint_range(2, 24) = 12;

void fragment() {
	// Sin desplazamiento no hay nada que difuminar: se evita el bucle
	// para no pagar el muestreo en los fotogramas en reposo.
	if (dot(desplazamiento, desplazamiento) < 0.0000001) {
		COLOR = texture(TEXTURE, UV);
	} else {
		vec4 suma = vec4(0.0);
		float total = 0.0;
		for (int i = 0; i < muestras; i++) {
			// El barrido va de la posicion actual hacia atras, en
			// contra del movimiento: el frente queda nitido y la cola
			// se desvanece.
			float t = float(i) / float(muestras - 1);
			// Peso decreciente: las muestras mas rezagadas aportan
			// menos, lo que evita el aspecto de copias superpuestas.
			float peso = 1.0 - t * 0.85;
			suma += texture(TEXTURE, UV - desplazamiento * t) * peso;
			total += peso;
		}
		COLOR = suma / total;
	}
}
