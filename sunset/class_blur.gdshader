shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
void fragment() {
	vec3 source = textureLod(scene, SCREEN_UV, 3.0).rgb;
	float luma = dot(source, vec3(0.299,0.587,0.114));
	vec3 muted = mix(vec3(luma),source,0.35);
	float edge = smoothstep(0.15,0.78,length(SCREEN_UV-0.5));
	vec3 soft = muted*(0.43-0.15*edge)+vec3(0.178,0.176,0.174);
	float bloom = max(0.0,1.0-length((SCREEN_UV-vec2(0.04,1.12))*vec2(1.55,2.1)));
	COLOR = vec4(soft+vec3(0.39,0.27,0.08)*bloom*bloom,1.0);
}
