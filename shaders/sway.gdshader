shader_type spatial;
uniform vec4 color : source_color = vec4(0.3, 0.6, 0.3, 1.0);
uniform float strength = 0.04;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y + 0.3, 0.0);
	VERTEX.x += sin(TIME * 1.8 + o.x * 2.0 + o.z) * strength * h;
	VERTEX.z += cos(TIME * 1.4 + o.z * 2.0 + o.x) * strength * 0.7 * h;
}
void fragment() {
	ALBEDO = color.rgb;
	ROUGHNESS = 0.85;
}
