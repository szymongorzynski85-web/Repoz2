shader_type sky;

uniform vec3 top_color : source_color = vec3(0.3, 0.55, 0.85);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.86, 0.95);
global uniform float cloud_cover;
global uniform sampler2D cloud_noise;

void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 col = mix(horizon_color, top_color, pow(y, 0.5));
	vec2 uv = EYEDIR.xz / (y + 0.18) * 0.22 + TIME * vec2(0.004, 0.002);
	float c = texture(cloud_noise, uv).r * 0.75 + texture(cloud_noise, uv * 2.7).r * 0.25;
	float a = smoothstep(0.82 - cloud_cover * 0.65, 1.05 - cloud_cover * 0.65, c) * smoothstep(0.0, 0.12, y);
	COLOR = mix(col, mix(vec3(1.0), horizon_color * 0.75, cloud_cover), a);
}
