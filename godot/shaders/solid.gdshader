// Budynki, teren, drogi i auta: cieniowanie przy ziemi, cienie chmur, śnieg i mokre powierzchnie
shader_type spatial;

uniform sampler2D tex : source_color, hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.0;
uniform float window = 0.0;
uniform float rough = 0.9;
uniform float metal = 0.0;
uniform float world_uv = 0.0;

global uniform float snow_amt;
global uniform float wet_amt;
global uniform float cloud_cover;
global uniform float lamps;
global uniform sampler2D cloud_noise;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 uv = mix(UV, wpos.xz * world_uv, step(0.0001, world_uv));
	vec3 t = texture(tex, uv).rgb;
	vec3 base = t * tint.rgb * pow(COLOR.rgb, vec3(2.2));
	float up = smoothstep(0.55, 0.9, wnorm.y);
	// przyciemnienie ścian przy ziemi (udawane ambient occlusion)
	base *= mix(mix(0.5, 1.0, smoothstep(0.0, 0.4, wpos.y)), 1.0, up);
	float grain = texture(cloud_noise, wpos.xz * 0.6).r;
	base = mix(base, vec3(0.8, 0.84, 0.9), clamp(snow_amt * up * (0.55 + grain * 0.8), 0.0, 0.95));
	base *= 1.0 - 0.35 * wet_amt * (1.0 - snow_amt * up);
	// cienie płynących chmur
	float c = texture(cloud_noise, wpos.xz * 0.022 + TIME * vec2(0.009, 0.004)).r;
	base *= 1.0 - 0.4 * smoothstep(0.78 - cloud_cover * 0.6, 0.98 - cloud_cover * 0.6, c);
	ALBEDO = base;
	ROUGHNESS = mix(rough, 0.18, wet_amt * up);
	METALLIC = metal;
	EMISSION = t * glow * (1.0 + window * lamps * 6.0);
}
