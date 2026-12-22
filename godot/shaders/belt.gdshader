// Skrzynki jadące po taśmociągu
shader_type spatial;
uniform sampler2D tex : source_color, hint_default_white;
uniform float len = 0.4;
uniform float speed = 0.09;

void vertex() {
	float p = fract(TIME * speed / len + INSTANCE_CUSTOM.x);
	VERTEX.x += (p - 0.5) * len;
}

void fragment() {
	ALBEDO = texture(tex, UV).rgb * vec3(1.3, 0.95, 0.55);
	ROUGHNESS = 0.8;
}
