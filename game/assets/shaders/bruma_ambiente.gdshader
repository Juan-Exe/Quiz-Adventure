shader_type canvas_item;
render_mode unshaded;

uniform float tiempo = 0.0;
uniform float intensidad : hint_range(0.0, 0.4) = 0.28;
uniform vec4 tono : source_color = vec4(0.75, 0.89, 0.90, 1.0);

float azar(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 celda = floor(p);
	vec2 fraccion = fract(p);
	vec2 curva = fraccion * fraccion * (3.0 - 2.0 * fraccion);
	return mix(mix(azar(celda), azar(celda + vec2(1.0, 0.0)), curva.x),
		mix(azar(celda + vec2(0.0, 1.0)), azar(celda + vec2(1.0)), curva.x), curva.y);
}

void fragment() {
	vec2 deriva = vec2(tiempo * 0.028, tiempo * 0.004);
	float vapor = ruido(UV * vec2(5.0, 17.0) - deriva) * 0.65;
	vapor += ruido(UV * vec2(11.0, 29.0) - deriva * 1.3) * 0.35;
	float montanas = smoothstep(0.30, 0.43, UV.y) * (1.0 - smoothstep(0.52, 0.59, UV.y));
	float nubes = smoothstep(0.11, 0.18, UV.y) * (1.0 - smoothstep(0.28, 0.34, UV.y));
	float mascara = montanas + nubes * 0.28;
	float transparencia = smoothstep(0.24, 0.70, vapor) * mascara * intensidad;
	COLOR = vec4(tono.rgb, transparencia * tono.a);
}
