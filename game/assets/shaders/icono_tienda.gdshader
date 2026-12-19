shader_type canvas_item;
varying vec4 modulacion;
void vertex() { modulacion = COLOR; }
void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float valor = dot(pixel.rgb, vec3(0.299, 0.587, 0.114));
	vec3 tinta = vec3(0.192, 0.235, 0.239);
	vec3 base = vec3(0.275, 0.384, 0.420);
	COLOR = vec4(mix(tinta, base, smoothstep(0.10, 0.38, valor)), pixel.a) * modulacion;
}
