// Obracający się wentylator
shader_type spatial;
uniform vec4 color : source_color = vec4(0.82, 0.85, 0.87, 1.0);
uniform float speed = 7.0;

void vertex() {
	float a = TIME * speed;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xz = r * VERTEX.xz;
	NORMAL.xz = r * NORMAL.xz;
}

void fragment() {
	ALBEDO = color.rgb;
	METALLIC = 0.5;
	ROUGHNESS = 0.4;
}
