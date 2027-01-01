shader_type canvas_item;

uniform sampler2D palette : source_color, filter_linear, repeat_disable;
uniform float span;
uniform float grain_seed;
uniform bool mesa;
varying vec2 world_px;

void vertex() {
	world_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world_px);
	float kind = round(texture(TEXTURE, UV).r * 255.0);
	if (kind < 0.5 || p.x >= span) discard;
	float row = kind;
	if (kind == 1.0) {
		if (p.y >= 5248.0) row = mod(p.y,23.0) > 2.0 ? 27.0 : 28.0;
		else if (p.y >= 4480.0) row = 26.0;
		else if (p.y >= 3840.0) row = mod(p.y+round(4.0*sin(p.x*0.09817477)),32.0) < 27.0 ? 24.0 : 25.0;
		else if (p.y >= 3072.0) row = 23.0;
		else if (p.y >= 2048.0) row = 22.0;
		else if (p.y >= 820.0) row = 21.0;
		if (mesa && p.y < 820.0) row = mod(p.y,32.0) < 23.0 ? 32.0 : 33.0;
	} else if (kind == 3.0 && p.y >= 2048.0) {
		row = p.y < 4480.0 ? 29.0 : (p.y < 5248.0 ? 30.0 : 31.0);
	}
	vec3 base = texture(palette, vec2((p.x+0.5)/span,(row+0.5)/34.0)).rgb;
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973) + grain_seed);
	h += dot(h,h.yzx + 33.33);
	float noise = fract((h.x+h.y)*h.z);
	if (p.y < 820.0 && (kind == 1.0 || kind == 8.0 || kind == 9.0)) {
		vec4 top = texture(palette,vec2((p.x+0.5)/span,2.5/34.0));
		float below = p.y - top.a*1020.0 + 3.0*(noise-0.5);
		if (kind == 1.0) {
			base = mix(top.rgb,base,smoothstep(0.0,16.0,below));
		} else {
			vec3 earth = texture(palette,vec2((p.x+0.5)/span,1.5/34.0)).rgb;
			float layer = kind == 8.0 ? 59.0 : 30.0;
			float fade = smoothstep(2.0,layer,below)*(1.0-smoothstep(90.0,135.0,below));
			base = mix(base,earth,0.82*fade);
		}
	}
	if (kind == 1.0 && p.y > 500.0 && p.y < 820.0) {
		float depth = p.y + 17.0*sin(p.x*0.021) + 7.0*sin(p.x*0.054) + 9.0*(noise-0.5);
		vec3 soil = texture(palette,vec2((p.x+0.5)/span,21.5/34.0)).rgb;
		base = mix(base, soil, smoothstep(535.0,790.0,depth));
	}
	COLOR = vec4(base*(0.85+0.3*noise),1.0);
}
