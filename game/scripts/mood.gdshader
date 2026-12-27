shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/mood.gdshaderinc"
#include "res://scripts/focus.gdshaderinc"

varying vec2 mood;
varying vec2 blink;
// Preserve the original quad coordinates, before the renderer clamps
// atlas UVs to texel centres. Z distinguishes characters from other art.
varying vec4 sprite;

void vertex() {
	mood = mood_decode(COLOR.rgb);
	blink=vec2(0.);
	if (abs(COLOR.r-.2)<.002 && COLOR.g<.075) {
		blink=vec2(round(COLOR.g*255.),COLOR.b);
		COLOR.rgb=vec3(1.);
	}
	bool normal = COLOR.r>.998 && COLOR.g<.002 && COLOR.b>.998;
	bool reflection = COLOR.r<.002 && COLOR.g>.998 && COLOR.b>.998;
	bool actor = normal || reflection || mood.x>.5 || blink.y>0.;
	sprite=vec4(UV,actor ? 1. : 0.,COLOR.a);
	if (actor) COLOR.rgb = reflection ? vec3(.8,1.,.95) : vec3(1.);
}

void fragment() {
	if (sprite.z>.5) {
		vec2 start=REGION_RECT.xy;
		vec2 end=start+REGION_RECT.zw;
		// One screen pixel projected onto the texture axes, including
		// rotation, mirroring, subpixel motion and the current zoom.
		vec2 texels=sprite.xy/TEXTURE_PIXEL_SIZE;
		vec2 dx=dFdx(texels), dy=dFdy(texels);
		vec2 pixel=abs(dx)+abs(dy);
		float footprint=max(1.,max(length(dx),length(dy)));
		vec2 ramp=clamp(vec2(footprint),1.16*pixel,1.5*pixel);
		ramp=min(ramp,.08*REGION_RECT.zw/TEXTURE_PIXEL_SIZE);
		vec2 dist=min(sprite.xy-start,end-sprite.xy)/TEXTURE_PIXEL_SIZE;
		vec2 edge=smoothstep(vec2(0.),max(ramp,vec2(.001)),dist);
		// Laugh animations use atlas cells. Read the selected frame only,
		// even when an adjacent frame has completely different colours.
		if (REGION_RECT.z<.999 && REGION_RECT.w<.999) {
			vec2 inset=.5*TEXTURE_PIXEL_SIZE;
			COLOR=textureLod(TEXTURE,clamp(sprite.xy,start+inset,end-inset),0.);
			COLOR.a*=sprite.w;
		}
		COLOR.a*=edge.x*edge.y;
	}
	if (mood.x > .5) COLOR.rgb = mood_skin(COLOR.rgb, mood);
	if (blink.y > 0.) COLOR.rgb = focus_face(COLOR.rgb,UV/TEXTURE_PIXEL_SIZE,blink);
}
