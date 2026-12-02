shader_type spatial;
render_mode cull_back;
uniform vec4 color : source_color = vec4(0.3, 0.75, 0.8, 1.0);
uniform float amp = 0.02;
uniform float only_top = 1.0;
varying float wave;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wave = sin(TIME * 1.6 + w.x * 1.3 + w.z * 0.9) * 0.5 + sin(TIME * 1.1 - w.x * 0.7 + w.z * 1.7) * 0.5;
	if (only_top < 0.5 || VERTEX.y > 0.0) {
		VERTEX.y += wave * amp;
	}
}
void fragment() {
	vec3 c = color.rgb + vec3(0.05, 0.08, 0.08) * wave;
	ALBEDO = c;
	ROUGHNESS = 0.3;
	SPECULAR = 0.6;
}
