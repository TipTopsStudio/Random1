shader_type spatial;
render_mode unshaded, fog_disabled;

// Body heat. Only the thermal camera sees it, the normal view throws every pixel away.
void fragment() {
	if ((CAMERA_VISIBLE_LAYERS & (1u << 19u)) == 0u) {
		discard;
	}
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = vec3(mix(0.72, 1.0, edge));
}
