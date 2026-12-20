shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// The screen inside a thermal scope. The view comes from its own camera, see sunset/attachment_play.gd.
uniform sampler2D view : source_color, filter_linear, repeat_disable;
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform int layer = 0; // 0 the screen, 1 its scan lines, 2 the screen seen through printed marks
uniform bool crosshair = false;
uniform float on : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 art = texture(picture, UV).rgb;
	vec3 seen = texture(view, SCREEN_UV).rgb;
	float heat = mix(0.01, 1.0, pow(dot(seen, vec3(0.333)), 0.85));
	vec3 off = vec3(0.012, 0.016, 0.015);
	if (layer == 1) {
		ALBEDO = vec3(0.0);
		ALPHA = 0.16 * art.g * on;
	} else {
		ALBEDO = mix(off, vec3(0.94, 1.0, 0.96) * heat * (layer == 2 ? art * 1.1 : vec3(1.35)), on);
		if (crosshair) {
			vec2 from = abs(SCREEN_UV - 0.5) * VIEWPORT_SIZE;
			float unit = VIEWPORT_SIZE.y / 1080.0;
			float thin = max(unit, 0.6);
			bool line = min(from.x, from.y) < thin && max(from.x, from.y) > 14.0 * unit;
			bool dot = max(from.x, from.y) < 2.0 * thin;
			if (line || dot) {
				ALBEDO = mix(ALBEDO, vec3(1.0, 0.12, 0.06), on * 0.85);
			}
		}
		ALPHA = 1.0;
	}
}
