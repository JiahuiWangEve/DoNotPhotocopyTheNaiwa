shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/mood.gdshaderinc"
#include "res://scripts/focus.gdshaderinc"

varying vec2 mood;
varying vec2 blink;

void vertex() {
	mood = mood_decode(COLOR.rgb);
	blink=vec2(0.);
	if (abs(COLOR.r-.2)<.002 && COLOR.g<.075) {
		blink=vec2(round(COLOR.g*255.),COLOR.b);
		COLOR.rgb=vec3(1.);
	}
	if (mood.x > .5) COLOR.rgb = vec3(1.);
}

void fragment() {
	if (mood.x > .5) COLOR.rgb = mood_skin(COLOR.rgb, mood);
	if (blink.y > 0.) COLOR.rgb = focus_face(COLOR.rgb,UV/TEXTURE_PIXEL_SIZE,blink);
}
