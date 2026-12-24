shader_type canvas_item;
// Field Guide: an unmet Scribble drawn as one flat grey shape.

uniform vec4 tint : source_color = vec4(0.6, 0.6, 0.6, 1.0);

void fragment() {
	COLOR = vec4(tint.rgb, COLOR.a * tint.a);
}
