shader_type canvas_item;
render_mode unshaded;
uniform sampler2D pantalla : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float intensidad : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	vec3 original=textureLod(pantalla,SCREEN_UV,0.0).rgb;
	vec3 suave=textureLod(pantalla,SCREEN_UV,2.6).rgb;
	COLOR=vec4(mix(original,suave,intensidad),1.0);
}
