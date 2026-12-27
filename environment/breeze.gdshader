shader_type canvas_item;
render_mode unshaded;

uniform float phase = 0.0;

float wisp(vec2 p, float length_px) {
	float taper = 1.0 - smoothstep(0.0, length_px, abs(p.x));
	return taper * (1.0 - smoothstep(0.15, 0.85, abs(p.y)));
}

void fragment() {
	vec2 p = UV * vec2(152.0, 36.0);
	float wave = sin(p.x * 0.062 - phase * 3.0);
	p.x -= mix(-22.0, 178.0, phase);
	p.y -= 15.0 + 4.0 * wave;
	float mist = wisp(p, 26.0) + 0.65 * wisp(p + vec2(15.0, -6.0), 13.0);
	COLOR = vec4(1.0, 1.0, 0.88, 0.29 * mist * sin(PI * phase));
}
