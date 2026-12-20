shader_type canvas_item;

// Turns the thermal camera's picture into white-hot greys, for scopes that cover the view.
uniform sampler2D view : filter_linear, repeat_disable;

void fragment() {
	float heat = dot(texture(view, UV).rgb, vec3(0.333));
	COLOR = vec4(vec3(0.94, 1.0, 0.96) * mix(0.10, 1.0, pow(heat, 0.8)), 1.0);
	COLOR.rgb *= 0.95 + 0.05 * sin(UV.y * 900.0);
}
