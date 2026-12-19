shader_type canvas_item;
render_mode unshaded;
uniform sampler2D pantalla : hint_screen_texture, repeat_disable, filter_linear;
uniform float fuerza : hint_range(0.0,1.0)=0.0;
uniform float avance=0.0;
void fragment() {
	vec2 p=SCREEN_UV-vec2(0.5);
	vec3 fondo=texture(pantalla,SCREEN_UV).rgb;
	float vineta=smoothstep(0.12,0.68,length(p));
	float haz=pow(max(0.0,cos(atan(p.y,p.x)*12.0-avance*0.12)),12.0);
	float halo=exp(-dot(p,p)*10.0);
	vec3 tono=vec3(0.42,0.57,0.56);
	vec3 acabado=fondo*(0.64-vineta*0.22)+tono*(halo*0.055+haz*halo*0.015);
	COLOR=vec4(mix(fondo,acabado,fuerza),1.0);
}
