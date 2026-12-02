shader_type spatial;
render_mode specular_disabled;
uniform vec4 color : source_color = vec4(0.97, 0.98, 1.0, 1.0);
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 0.7 + w.x * 0.9 + w.z * 0.7) * 0.06;
	VERTEX.x += cos(TIME * 0.5 + w.z * 0.8) * 0.04;
}
void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = color.rgb - vec3(0.06, 0.05, 0.02) * (1.0 - rim);
	ROUGHNESS = 1.0;
}
