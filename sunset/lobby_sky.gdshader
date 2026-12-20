shader_type canvas_item;
render_mode unshaded;
uniform sampler2D haze : repeat_enable, filter_linear;
void fragment() {
	vec2 p = SCREEN_UV;
	vec2 q = p * vec2(1.6, 1.0);
	float drift = TIME * 0.006;
	float fog = texture(haze, q * 0.65 + vec2(drift, -drift)).r * 0.68
		+ texture(haze, q * 1.4 - vec2(drift, drift * 0.4)).r * 0.32;
	// A low-frequency backdrop lets the labels sit directly on the scene.
	float level = 4.7 + fog * 1.2;
	vec2 d = TEXTURE_PIXEL_SIZE * exp2(level) * 0.63;
	vec3 src = textureLod(TEXTURE,UV,level).rgb * 0.4;
	src += (textureLod(TEXTURE,UV+d,level).rgb + textureLod(TEXTURE,UV-d,level).rgb
		+ textureLod(TEXTURE,UV+d*vec2(1,-1),level).rgb + textureLod(TEXTURE,UV-d*vec2(1,-1),level).rgb) * 0.15;
	float luma = dot(src,vec3(0.299,0.587,0.114));
	vec3 scene = mix(vec3(luma),src,0.26);
	scene = scene*0.34 + vec3(0.176,0.176,0.178) + (fog-0.46)*0.15;
	scene += vec3(0.125,0.123,0.121)*smoothstep(0.35,0.92,p.x)*(1.0-p.y);
	scene *= 1.0 - 0.18*smoothstep(0.28,0.74,length(p-0.5));
	float glow = max(0.0,1.0-length((p-vec2(0.03,1.12))*vec2(1.27,1.54)));
	scene += vec3(0.91,0.71,0.16)*glow*glow*(0.57+fog);
	COLOR = vec4(scene,1.0);
}
