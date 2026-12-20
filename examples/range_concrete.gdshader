shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.51, 0.46, 0.39, 1.0);
uniform float slab_size = 2.6;
uniform float slab_joint = 0.0;
varying vec3 world_point;

float grain(vec3 point) {
	vec3 p = fract(point * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 point) {
	vec3 cell = floor(point);
	vec3 f = fract(point);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(grain(cell), grain(cell + vec3(1,0,0)), f.x),
			mix(grain(cell + vec3(0,1,0)), grain(cell + vec3(1,1,0)), f.x), f.y),
		mix(mix(grain(cell + vec3(0,0,1)), grain(cell + vec3(1,0,1)), f.x),
			mix(grain(cell + vec3(0,1,1)), grain(cell + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float mottling = noise(world_point * 1.25);
	float wear = noise(world_point * 10.0);
	float grit = grain(floor(world_point * 137.0));
	float damp = smoothstep(0.48, 0.85, noise(world_point * vec3(0.8, 0.24, 0.8)));
	vec2 grid = abs(fract(world_point.xz / slab_size - 0.5) - 0.5) * slab_size;
	float edge = min(grid.x, grid.y);
	float seam = 1.0 - smoothstep(0.007, 0.021 + fwidth(edge), edge);
	float pitting = smoothstep(0.70, 0.92, wear) * 0.13;
	ALBEDO = base_color.rgb * (0.83 + mottling * 0.17 + grit * 0.07 - pitting - damp * 0.18);
	ALBEDO *= 1.0 - slab_joint * seam * 0.43;
	ROUGHNESS = 0.87 + grit * 0.11;
}
