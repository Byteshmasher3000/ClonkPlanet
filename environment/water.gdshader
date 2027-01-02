shader_type canvas_item;

varying vec2 world_px;
// Orb x, inverse radius, visibility, twilight contribution.
uniform vec4 sky_light;
uniform int quality = 1;
varying float reflection_x;
uniform vec4 reflection : source_color;

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	reflection_x = (world_px.x - sky_light.x) * sky_light.y;
}

void fragment() {
	if (texture(TEXTURE, UV).a < 0.5) {
		discard;
	}
	vec2 p = floor(world_px);
	vec2 up = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
	float a = texture(TEXTURE, UV - up).a;
	if (quality == 0) {
		COLOR = mix(vec4(0.25, 0.86, 0.89, 0.82), vec4(0.05, 0.37, 0.61, 0.82), a);
	} else {
	float b = texture(TEXTURE, UV - up * 2.0).a;
	float c = texture(TEXTURE, UV - up * 4.0).a;
	float d = texture(TEXTURE, UV - up * 8.0).a;
	float e = texture(TEXTURE, UV - up * 16.0).a;
	float depth = a * (0.12 + b * (0.16 + c * (0.22 + d * (0.24 + e * 0.26))));
	float t = TIME;
	float swell = sin(p.x * 0.17 + t * 2.1) + sin(p.x * 0.32 - t * 1.6);
	float ripple = sin(p.y * 0.81 - p.x * 0.12 - 1.3 * t);
	float light = sin(p.x * 0.27 + p.y * 0.43 + t + swell) + ripple;
	vec3 col = mix(vec3(0.16, 0.80, 0.82), vec3(0.035, 0.24, 0.50), depth);
	col += vec3(0.10, 0.17, 0.14) * smoothstep(1.15, 1.94, light);
	float glint = smoothstep(0.75, 1.85, swell);
	float trough = 1.0 - smoothstep(-1.05, -0.5, swell);
	float crest = max((1.0 - a) * (1.0 - trough), (a - a * b) * max(trough, glint));
	if (quality == 2) {
		float caustic = abs(sin(0.17 * p.x + 0.08 * p.y + t) + ripple);
		col += vec3(0.08, 0.14, 0.14) * (1.0 - smoothstep(0.0, 0.19, caustic)) * (1.0 - 0.75 * depth);
	}
	col = mix(col, vec3(0.80, 1.0, 0.99), crest * (0.56 + glint * 0.44));
	if (sky_light.z > 0.0 && p.y < 780.0 && depth < 0.99) {
		float shine = 0.0;
		// Twilight tint covers the whole surface, only the glint is local.
		if (abs(reflection_x) < 9.0) {
			float spread = 1.3 + depth * 2.8;
			float stripe = 1.0 - smoothstep(0.05, 1.0, abs(reflection_x / spread + ripple * (0.25 + depth)));
			shine = stripe * (0.37 + glint * 0.63) * (1.0 - depth * 0.87);
		}
		col = mix(col, reflection.rgb, (shine + sky_light.w) * sky_light.z);
	}
	float alpha = 0.78 + 0.17 * crest + 0.07 * depth;
	COLOR = vec4(col, alpha * (1.0 - 0.88 * trough * (1.0 - a)));
	}
}
