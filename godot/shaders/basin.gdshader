// Ścieki w basenach: falowanie i (w komorach napowietrzania) pęcherze z pianą
shader_type spatial;
uniform vec4 color : source_color = vec4(0.35, 0.28, 0.16, 1.0);
uniform float foam = 0.0;
global uniform sampler2D cloud_noise;
global uniform float snow_amt;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(cloud_noise, wpos.xz * 0.9 + TIME * vec2(0.03, 0.02)).r;
	float b = texture(cloud_noise, wpos.xz * 2.3 - TIME * vec2(0.05, -0.04)).r;
	float bubbles = smoothstep(0.62, 0.78, texture(cloud_noise, wpos.xz * 4.0 + vec2(sin(TIME * 1.7), TIME * 0.45)).r * 0.6 + b * 0.4);
	vec3 base = color.rgb * (0.7 + a * 0.6);
	base = mix(base, vec3(0.75, 0.72, 0.62), bubbles * foam);
	ALBEDO = mix(base, vec3(0.6, 0.66, 0.72), snow_amt * 0.25);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
