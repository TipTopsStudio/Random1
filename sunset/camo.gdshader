shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// A pattern laid over a weapon. The weapon's own texture still gives its seams, engravings and wear.
uniform sampler2D own_albedo : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D own_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D pattern : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glow : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D embers : source_color, filter_linear_mipmap, repeat_enable, hint_default_black;
uniform bool has_own_normal = false;
uniform vec2 repeats = vec2(4.0);
// 0 paint, 1 carbon fiber, 2 diamond, 3 Afterlife, 4 115, 5 Dark Matter
uniform int look = 0;
uniform float metal = 0.05;
uniform float rough = 0.55;
uniform float strength = 1.0;
uniform float contrast = 1.0;

void fragment() {
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	vec2 at = UV * repeats;
	// How this spot differs from what is around it, so black and bright guns both keep their detail.
	float here = dot(texture(own_albedo, UV).rgb, LUMA) + 0.015;
	float around = dot(textureLod(own_albedo, UV, 5.0).rgb, LUMA) + 0.015;
	float detail = clamp(pow(here / around, 0.55), 0.42, 1.45);

	vec3 own = has_own_normal ? texture(own_normal, UV).rgb * 2.0 - 1.0 : vec3(0.0, 0.0, 1.0);
	own.z = sqrt(max(0.0, 1.0 - dot(own.xy, own.xy)));
	vec3 bump = look == 0 || look == 5 ? vec3(0.0, 0.0, 1.0) : texture(relief, at).rgb * 2.0 - 1.0;
	bump.z = sqrt(max(0.0, 1.0 - dot(bump.xy, bump.xy)));
	vec3 tilt = normalize(vec3(own.xy + bump.xy, own.z * bump.z));
	NORMAL_MAP = tilt * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);

	vec3 paint = texture(pattern, at).rgb;
	float shine = rough;
	vec3 light = vec3(0.0);
	METALLIC = metal;
	SPECULAR = 0.5;

	if (look == 0) {
		float level = dot(paint, LUMA);
		paint = max(vec3(0.0), mix(vec3(level), paint, 1.0 + (contrast - 1.0) * 0.6)) * mix(1.0, smoothstep(0.0, 0.35, level) * 0.5 + 0.75, contrast - 1.0);
		shine = clamp(rough - (detail - 1.0) * 0.35, 0.2, 0.9);
	} else if (look == 1) {
		CLEARCOAT = 0.6;
		CLEARCOAT_ROUGHNESS = 0.12;
	} else if (look == 2) {
		// Every stone throws its own colours and some of them flash as the view moves.
		vec3 n = normalize(mat3(TANGENT, BINORMAL, NORMAL) * tilt);
		vec3 away = reflect(-VIEW, n);
		float stone = smoothstep(0.06, 0.4, dot(paint, LUMA));
		vec3 fire = 0.5 + 0.5 * cos(6.2832 * (dot(away, vec3(1.9, 2.6, 1.3)) + vec3(0.0, 0.33, 0.67)));
		vec3 spark = textureLod(glow, at * 1.7 + away.xy * 0.4, 0.0).rgb;
		float flash = pow(max(spark.r, max(spark.g, spark.b)), 18.0) * stone;
		paint = mix(vec3(0.05), mix(vec3(0.92, 0.96, 1.0), fire, 0.28) * (0.45 + paint * 0.75), stone);
		light = (mix(vec3(1.0), fire, 0.45) * flash * 0.9 + paint * 0.10 * stone) * strength;
		shine = mix(0.5, rough, stone);
		METALLIC = mix(0.4, metal, stone);
	} else if (look == 3) {
		// Spirit light wanders through the cracks and uncovers the signs.
		float heat = texture(glow, at * 0.45 + vec2(TIME * 0.035, TIME * -0.022)).g;
		float wave = smoothstep(0.3, 0.85, heat) * (0.8 + 0.2 * sin(TIME * 1.7 + at.x * 2.0));
		float signs = texture(glow, at).r;
		vec3 dust = texture(embers, at * 1.3 + vec2(TIME * -0.02, TIME * 0.045)).rgb;
		light = (paint * (1.6 + 9.0 * wave) + vec3(0.12, 0.62, 0.95) * signs * wave * 3.5 + dust * dust * wave * 0.35) * strength;
		paint = paint * 1.5 + vec3(0.012, 0.016, 0.02);
	} else if (look == 4) {
		// Glowing cells rise and fade below the surface.
		float cells = 0.0;
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			float life = fract(TIME * (0.16 + 0.05 * k) + k * 0.37);
			vec2 spot = at * (0.8 + 0.45 * k) + vec2(0.37 * k + floor(TIME * (0.16 + 0.05 * k) + k * 0.37) * 0.41, TIME * 0.03);
			cells += texture(embers, spot).g * sin(life * 3.1416);
		}
		float veins = smoothstep(0.16, 0.5, paint.g);
		light = (paint * vec3(0.55, 1.0, 0.45) * (0.22 + veins * 0.8) + vec3(0.25, 1.0, 0.08) * cells * 0.55) * detail * strength;
		paint *= vec3(0.6, 1.0, 0.75);
		CLEARCOAT = 0.7;
		CLEARCOAT_ROUGHNESS = 0.1;
	} else {
		// Two layers drift through each other.
		float t = TIME * 0.028;
		vec3 slow = texture(pattern, at * 0.6 + vec2(t * 0.5, -t * 0.35)).rgb;
		vec2 bend = (slow.gg - 0.25) * 0.22;
		vec3 first = texture(pattern, at + bend + vec2(t, t * 0.6)).rgb;
		vec3 second = texture(pattern, at * 1.35 - bend + vec2(-t * 0.8, t) + 0.37).rgb;
		float veins = first.r + second.r * 0.7;
		float clouds = first.g * 0.6 + slow.g * 0.6;
		float stars = textureLod(pattern, at * 1.6 + vec2(t * 0.3), 0.0).b * (0.5 + 0.5 * sin(TIME * 2.3 + at.x * 9.0 + at.y * 7.0));
		float rim = pow(1.0 - facing, 2.0);
		vec3 haze = mix(vec3(0.16, 0.015, 0.42), vec3(0.04, 0.10, 0.62), clamp(slow.g * 1.6 + rim * 0.5, 0.0, 1.0));
		vec3 edge = mix(vec3(0.95, 0.16, 1.0), vec3(0.25, 0.55, 1.0), clamp(second.g * 1.4 + rim * 0.6, 0.0, 1.0));
		light = (haze * clouds * 0.9 + edge * veins * 1.5 + vec3(stars) * 0.8 + haze * rim * 0.5) * mix(0.75, 1.15, detail - 0.4) * strength;
		paint = vec3(0.012, 0.006, 0.022);
		CLEARCOAT = 0.5;
		CLEARCOAT_ROUGHNESS = 0.1;
	}
	ALBEDO = clamp(paint * detail * (look == 0 ? strength : 1.0), vec3(0.0), vec3(1.0));
	EMISSION = light;
	ROUGHNESS = shine;
}
