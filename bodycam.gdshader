shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear;

vec3 grab(vec2 uv, vec2 off) {
	return vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
}

void fragment() {
	vec2 p = SCREEN_UV - 0.5;
	float r2 = dot(p, p);
	vec2 uv = 0.5 + p * (1.0 + 0.34 * r2) / 1.17;   // сильный рыбий глаз
	vec2 off = p * r2 * 0.022;                      // аберрация
	vec3 c = grab(uv, off);
	// размытие по краям, как у дешёвого объектива
	vec3 blur = (grab(uv - p * r2 * 0.03, off) + grab(uv + p * r2 * 0.03, off)) * 0.5;
	c = mix(c, blur, smoothstep(0.08, 0.35, r2));
	// перешарп камеры
	vec3 around = (texture(screen, uv + vec2(SCREEN_PIXEL_SIZE.x, 0.0)).rgb + texture(screen, uv - vec2(SCREEN_PIXEL_SIZE.x, 0.0)).rgb
		+ texture(screen, uv + vec2(0.0, SCREEN_PIXEL_SIZE.y)).rgb + texture(screen, uv - vec2(0.0, SCREEN_PIXEL_SIZE.y)).rgb) * 0.25;
	c += (texture(screen, uv).rgb - around) * 0.5;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.32);
	c = (c - 0.5) * 1.14 + 0.48;
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 1.5) + fract(TIME) * 91.7, vec2(12.9898, 78.233))) * 43758.5453);
	c += (n - 0.5) * 0.085;
	c *= 0.985 + 0.015 * sin(SCREEN_UV.y * 500.0 - TIME * 30.0);
	c *= 1.0 - smoothstep(0.17, 0.52, r2);
	COLOR = vec4(c, 1.0);
}
