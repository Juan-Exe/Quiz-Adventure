shader_type canvas_item;
render_mode unshaded;
uniform float intensidad : hint_range(0.0,0.04) = 0.012;
void fragment() {
	float papel = fract(sin(dot(floor(FRAGCOORD.xy),vec2(12.9898,78.233))) * 43758.5453) - 0.5;
	// Grano translúcido: no vuelve a pintar un buffer anterior por encima de
	// las ventanas o de otros postprocesos que leen la pantalla.
	COLOR = vec4(vec3(step(0.0,papel)),abs(papel)*intensidad*2.0);
}
