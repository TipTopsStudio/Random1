shader_type canvas_item;
render_mode unshaded;

uniform vec2 frame_size;
uniform vec2 output_size;

void fragment() {
	// Fit older replays if the player changed the window shape during the match.
	vec2 fit = output_size / frame_size;
	vec2 uv = (UV - 0.5) * fit / min(fit.x, fit.y) + 0.5;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThanEqual(uv, vec2(1.0)))) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		ivec2 p = ivec2(uv * frame_size);
		ivec2 block = p / 2;
		vec4 luma = texelFetch(TEXTURE, block, 0);
		int rows = int(ceil(frame_size.y * 0.5));
		vec4 packed = texelFetch(TEXTURE, ivec2(block.x, rows + block.y / 2), 0);
		vec2 cbcr = ((block.y % 2 == 0) ? packed.rg : packed.ba) - vec2(0.5);
		float y = luma[(p.x % 2) + (p.y % 2) * 2];
		COLOR = vec4(y + 1.5748 * cbcr.y, y - dot(cbcr, vec2(0.187324, 0.468124)), y + 1.8556 * cbcr.x, 1.0);
	}
}
