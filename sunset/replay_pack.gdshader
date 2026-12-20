shader_type canvas_item;
render_mode unshaded, blend_disabled;

// One RGBA texel stores the four luma samples of a 2x2 block.
// A second plane stores two pairs of chroma samples per texel (4:2:0).
uniform vec2 frame_size;
const vec3 weights = vec3(0.2126, 0.7152, 0.0722);

vec2 chroma(vec3 rgb) {
	float y = dot(rgb, weights);
	return (rgb.br - vec2(y)) / vec2(1.8556, 1.5748) + 0.5;
}

void fragment() {
	vec2 p = floor(FRAGCOORD.xy);
	float rows = ceil(frame_size.y * 0.5);
	vec2 step_uv = 1.0 / frame_size;
	if (p.y < rows) {
		vec2 uv = (2.0 * p + 0.5) * step_uv;
		COLOR = vec4(
			dot(textureLod(TEXTURE, uv, 0.0).rgb, weights),
			dot(textureLod(TEXTURE, uv + vec2(step_uv.x, 0.0), 0.0).rgb, weights),
			dot(textureLod(TEXTURE, uv + vec2(0.0, step_uv.y), 0.0).rgb, weights),
			dot(textureLod(TEXTURE, uv + step_uv, 0.0).rgb, weights));
	} else {
		vec2 uv = vec2(2.0 * p.x + 1.0, 4.0 * (p.y - rows) + 1.0) * step_uv;
		COLOR = vec4(chroma(textureLod(TEXTURE, uv, 0.0).rgb),
			chroma(textureLod(TEXTURE, uv + vec2(0.0, 2.0 * step_uv.y), 0.0).rgb));
	}
}
