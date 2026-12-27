shader_type canvas_item;
render_mode unshaded;

void fragment() {
	// Hard-edged, two-tone fragments with a brief bright impact.
	float light = UV.y < 0.4 ? 1.35 : 0.8;
	COLOR.rgb = floor(COLOR.rgb * light * 12.0) / 12.0;
	COLOR.a = step(0.22, COLOR.a);
}
