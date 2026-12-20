shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D orig_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orig_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D gold_detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_orig_albedo = false;
uniform bool has_orig_normal = false;
uniform bool has_gold_detail = false;
uniform bool mask_dark_grips = false;
uniform float grip_threshold = 0.11;
uniform float normal_strength = 0.75;

// Multi-camo support: 0 = Solid Metallic (Gold/Emerald), 1 = Diamond, 2 = Tiger Stripes, 3 = Carbon Fiber
uniform int camo_mode = 0;
uniform vec3 camo_col_a = vec3(0.96, 0.72, 0.19);
uniform vec3 camo_col_b = vec3(0.68, 0.45, 0.08);
uniform float camo_metallic = 0.94;
uniform float camo_roughness = 0.21;

void fragment() {
	vec3 base_col = has_orig_albedo ? texture(orig_albedo, UV).rgb : vec3(0.5);
	float base_luma = dot(base_col, vec3(0.299, 0.587, 0.114));

	float gold_mask = 1.0;
	if (mask_dark_grips && has_orig_albedo) {
		gold_mask = smoothstep(grip_threshold - 0.03, grip_threshold + 0.05, base_luma);
	}

	float grain = 1.0;
	float micro_rough = camo_roughness;
	if (has_gold_detail) {
		vec4 gtex = texture(gold_detail, UV * 5.0);
		float gluma = dot(gtex.rgb, vec3(0.299, 0.587, 0.114));
		grain = mix(0.94, 1.05, clamp(gluma * 1.35, 0.0, 1.0));
		micro_rough = mix(max(0.08, camo_roughness - 0.04), min(0.55, camo_roughness + 0.05), 1.0 - gtex.a);
	}

	float detail_shade = has_orig_albedo ? mix(0.72, 1.04, clamp(base_luma * 1.9, 0.0, 1.0)) : 1.0;
	vec3 camo_col = camo_col_a * grain * detail_shade;

	if (camo_mode == 1) {
		// Diamond: crisp faceted diamond grid + sparkle highlights
		vec2 cell = fract(UV * 38.0) - 0.5;
		float facet = abs(cell.x) + abs(cell.y);
		float spark = smoothstep(0.42, 0.10, facet);
		float glint = smoothstep(0.18, 0.03, length(cell));
		camo_col = mix(camo_col_b * 0.85, camo_col_a, spark) * detail_shade + vec3(0.32) * glint;
		micro_rough = mix(0.22, 0.06, spark);
	} else if (camo_mode == 2) {
		// Classic CoD Tiger Stripes (diagonal wavy bands)
		float wave = sin(UV.x * 26.0 + UV.y * 14.0 + sin(UV.y * 18.0) * 1.8);
		float stripe = smoothstep(-0.15, 0.25, wave);
		camo_col = mix(camo_col_b, camo_col_a, stripe) * grain * detail_shade;
	} else if (camo_mode == 3) {
		// Carbon Fiber diagonal weave
		vec2 uv_c = UV * 52.0;
		float w1 = step(0.5, fract(uv_c.x + uv_c.y));
		float w2 = step(0.5, fract(uv_c.x - uv_c.y));
		float weave = abs(w1 - w2);
		camo_col = mix(camo_col_b, camo_col_a, weave) * detail_shade;
		micro_rough = mix(0.36, 0.18, weave);
	}

	vec3 black_col = vec3(0.055, 0.058, 0.064) * mix(0.75, 1.15, base_luma * 3.0);

	ALBEDO = mix(black_col, camo_col, gold_mask);
	METALLIC = mix(0.25, camo_metallic, gold_mask);
	SPECULAR = mix(0.45, 0.80, gold_mask);
	ROUGHNESS = mix(0.46, micro_rough, gold_mask);
	CLEARCOAT = mix(0.0, camo_mode <= 1 ? 0.18 : 0.08, gold_mask);
	CLEARCOAT_ROUGHNESS = 0.16;

	if (has_orig_normal) {
		NORMAL_MAP = texture(orig_normal, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength * 1.2;
	}
}
