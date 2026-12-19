shader_type canvas_item;
render_mode unshaded;

// Solo la textura de la partida: tutor y viñeta se dibujan después, nítidos.
uniform float enfoque : hint_range(0.0, 1.0) = 1.0;
uniform float radio : hint_range(0.0, 4.0) = 1.6;

void fragment() {
	vec4 original = texture(TEXTURE, UV);
	vec4 difuso = vec4(0.0);
	float pesos[9] = float[9](0.02763055, 0.06628225, 0.12383154, 0.18017382, 0.20416369, 0.18017382, 0.12383154, 0.06628225, 0.02763055);
	for (int y = -4; y <= 4; y++) {
		for (int x = -4; x <= 4; x++) {
			vec2 desplazamiento = vec2(float(x), float(y)) * TEXTURE_PIXEL_SIZE * radio;
			difuso += texture(TEXTURE, clamp(UV + desplazamiento, vec2(0.0), vec2(1.0))) * pesos[x + 4] * pesos[y + 4];
		}
	}
	COLOR = mix(original, difuso, enfoque);
}
