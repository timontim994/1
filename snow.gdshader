shader_type spatial;

uniform sampler2D trail : filter_linear, repeat_disable;
uniform sampler2D land : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float depth = 0.24;
uniform float size = 48.0;
uniform float yard = 0.0; // > 0: снег только во дворе и за зданием, < 0: везде

varying vec2 wpos;

// прямоугольник здания: под крышей снега нет
bool under_roof(vec2 p) {
	if (yard < 0.0) {
		return false;
	}
	if (yard > 0.0) {
		float r = max(abs(p.x), abs(p.y));
		return r > yard - 0.14 && r < 22.14;
	}
	return p.x > -4.62 && p.x < 4.62 && p.y > -4.12 && p.y < 3.12;
}

float height(vec2 p) {
	if (under_roof(p)) {
		return -0.05;
	}
	vec2 t = texture(trail, p / size + 0.5).rg;
	float n = texture(noise_tex, p * 0.07).r;
	float fine = texture(noise_tex, p * 0.9).r;
	float h = depth * (0.75 + 0.5 * n) + fine * 0.025;
	h *= 1.0 - t.r * 0.82;
	h += t.g * (1.0 - t.r) * (0.05 + fine * 0.09);
	return h + texture(land, p / size + 0.5).r;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y += height(wpos);
}

void fragment() {
	if (under_roof(wpos)) {
		discard;
	}
	float e = size / 512.0;
	float hx = height(wpos + vec2(e, 0.0)) - height(wpos - vec2(e, 0.0));
	float hz = height(wpos + vec2(0.0, e)) - height(wpos - vec2(0.0, e));
	vec3 n = normalize(vec3(-hx, 2.0 * e, -hz));
	float g1 = texture(noise_tex, wpos * 3.1).r - 0.5;
	float g2 = texture(noise_tex, wpos.yx * 3.7).r - 0.5;
	n = normalize(n + vec3(g1, 0.0, g2) * 0.25);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float pressed = texture(trail, wpos / size + 0.5).r;
	vec3 fresh = vec3(0.68, 0.71, 0.76);
	vec3 packed = vec3(0.34, 0.4, 0.52);
	ALBEDO = mix(fresh, packed, pressed);
	// склоны темнее, чтобы рельеф читался
	float sx = texture(land, (wpos + vec2(0.3, 0.0)) / size + 0.5).r - texture(land, (wpos - vec2(0.3, 0.0)) / size + 0.5).r;
	float sz = texture(land, (wpos + vec2(0.0, 0.3)) / size + 0.5).r - texture(land, (wpos - vec2(0.0, 0.3)) / size + 0.5).r;
	ALBEDO *= 1.0 - clamp((sx * 0.7 + sz * 0.45) + length(vec2(sx, sz)) * 0.35, -0.12, 0.35);
	ROUGHNESS = mix(0.75, 0.45, pressed);
	SPECULAR = 0.35;
	// искры на солнце
	float s = fract(sin(dot(floor(wpos * 90.0), vec2(12.9898, 78.233))) * 43758.5453);
	EMISSION = vec3(step(0.996, s) * 0.35 * (1.0 - pressed) * pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0));
}
