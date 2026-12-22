// Para i dym: kłęby unoszą się, rosną i znikają (liczone na karcie graficznej)
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.96, 0.98, 0.8);
uniform float rise = 1.2;
global uniform float lamps;
global uniform sampler2D cloud_noise;
varying float age;
varying float seed;

void vertex() {
	seed = INSTANCE_CUSTOM.x;
	age = fract(TIME * 0.2 + seed);
	float size = mix(0.14, 0.55, age);
	vec3 base = MODEL_MATRIX[3].xyz;
	base.y += age * rise;
	base.x += age * age * 0.55 + sin(TIME * 0.9 + seed * 20.0) * 0.04 * age;
	base.z -= age * age * 0.25;
	// kwadrat zawsze zwrócony do kamery
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(base, 1.0));
	VERTEX *= size;
}

void fragment() {
	vec2 p = UV - 0.5;
	float n = texture(cloud_noise, UV * 0.45 + vec2(seed, TIME * 0.05)).r;
	float a = smoothstep(0.5, 0.12, length(p) + (n - 0.5) * 0.35);
	ALBEDO = color.rgb * (0.82 + n * 0.3) * (1.0 - lamps * 0.45);
	ALPHA = a * color.a * smoothstep(0.0, 0.12, age) * (1.0 - age);
}
