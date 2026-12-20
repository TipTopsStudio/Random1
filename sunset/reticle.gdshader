shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// A lit aiming mark. Mixed instead of added, so it stays readable against a bright sky.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// The games' marks are too big for this view. They shrink toward the point of aim, the middle of the picture.
uniform float size = 0.62;
uniform vec2 middle = vec2(0.5);

vec3 mark(vec2 at) {
	vec2 off = abs(at - middle);
	return texture(picture, at, -1.0).rgb * step(max(off.x, off.y), 0.5);
}

void fragment() {
	// Keep thin lines at least a pixel wide at any distance and resolution.
	vec2 at = middle + (UV - middle) / size;
	vec2 x = dFdx(at) * 0.6;
	vec2 y = dFdy(at) * 0.6;
	vec3 lit = mark(at);
	lit = max(lit, max(mark(at + x), mark(at - x)));
	lit = max(lit, max(mark(at + y), mark(at - y)));
	float strength = max(lit.r, max(lit.g, lit.b));
	ALBEDO = lit / max(strength, 0.001) * 1.6;
	ALPHA = clamp(strength * 1.7, 0.0, 1.0);
}
