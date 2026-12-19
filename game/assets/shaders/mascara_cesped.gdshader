shader_type canvas_item;
render_mode unshaded;

uniform sampler2D terreno : filter_nearest, repeat_disable;
uniform vec2 tamano_textura = vec2(3920.0, 2080.0);
uniform vec2 tamano_lienzo = vec2(1920.0, 1080.0);
varying vec2 posicion_local;

void vertex() {
	posicion_local = VERTEX;
}

void fragment() {
	// La misma escala y recorte centrado que KEEP_ASPECT_COVERED del fondo.
	float escala = max(tamano_lienzo.x / tamano_textura.x, tamano_lienzo.y / tamano_textura.y);
	vec2 recorte = (tamano_textura * escala - tamano_lienzo) * 0.5;
	vec2 uv_terreno = (posicion_local + recorte) / (tamano_textura * escala);
	vec3 suelo = texture(terreno, uv_terreno).rgb;
	float diferencia = distance(suelo, vec3(145.0, 200.0, 130.0) / 255.0);
	float verde = 1.0 - smoothstep(0.025, 0.045, diferencia);
	COLOR = vec4(COLOR.rgb, COLOR.a * verde);
}
