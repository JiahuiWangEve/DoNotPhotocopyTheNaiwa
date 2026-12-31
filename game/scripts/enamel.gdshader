shader_type canvas_item;
render_mode unshaded;
#include "res://scripts/mood.gdshaderinc"

// A single canvas holds the artwork, labels and tactile controls. Only custom
// quads carry negative UVs. Radius and finish occupy the integer bands, and
// the four signed coordinates interpolate to a local point in logical pixels.
varying vec2 point;
varying vec2 half_size;
varying float finish;
varying float radius;
varying vec4 tint;
varying vec2 mood;

// Reserved UI modulation for the two break timer icons.
bool break_icon(vec3 ink) {
	return ink.r < .002 && ink.g > .995 && abs(ink.b - .75) < .01;
}

void vertex() {
	finish = 0.0;
	radius = 0.;
	point = vec2(0.);
	half_size = vec2(0.);
	tint = COLOR;
	mood = mood_decode(tint.rgb);
	if (mood.x > .5 || break_icon(tint.rgb)) COLOR.rgb = vec3(1.);
	if (UV.x < -1024.) {
		finish = floor(-UV.x / 2048.);
		radius = floor(-UV.y / 2048.);
		point = vec2(1024.) + UV + 2048.*vec2(finish,radius);
		half_size = abs(point)-vec2(8.);
	}
}

float dist_box(vec2 p,vec2 h,float r) {
	vec2 w=abs(p)-h+r;
	return min(max(w.x,w.y),0.) + length(max(w,vec2(0.)))-r;
}
float bell(float distance,float width) {
	float x=distance/width;
	return exp(-x*x);
}

void fragment() {
	if (finish < .5 && break_icon(tint.rgb)) {
		vec3 c = COLOR.rgb;
		float skin = smoothstep(.015, .12, c.r - max(c.g, c.b));
		COLOR.rgb = mix(c, vec3(mix(c.g,c.r,.16), mix(c.r,c.g,.12), mix(c.b,c.g,.15)), skin);
	}
	if (mood.x > .5 && finish < .5) COLOR.rgb = mood_skin(COLOR.rgb, mood);
	if (finish > .5) {
		vec2 p=point;
		vec2 h=half_size;
		vec2 st=p/h;
		float r=min(radius,min(h.x,h.y));
		float d=dist_box(p,h,r);
		float aa=clamp(.65*fwidth(d),.18,1.05);
		float mask=1.-smoothstep(-aa,aa,d);
		vec3 base=tint.rgb;
		vec3 c=base;
		float a=mask;
		if (finish < 2.5) {
			// Cast shell or keycap. The thickness at the lower edge is visible
			// even on light backgrounds. Light comes from the same side as the props.
			bool shell=finish<1.5;
			float b=shell ? min(16.,r*.62) : min(6.,r*.65);
			float depth=shell?5.:2.;
			float side=dist_box(p-vec2(0.,depth),h,r);
			float cover=1.-smoothstep(-aa,aa,min(d,side));
			vec2 q=abs(p)-h+r;
			vec2 g=sign(p)*max(q,vec2(0.));
			g=length(g)<.0001 ? vec2(0.) : normalize(g);
			float ramp=smoothstep(-b,.0,d);
			vec3 n=normalize(vec3(g*ramp,1.12-ramp));
			vec3 sun=normalize(vec3(-.44,-.86,1.3));
			float lit=dot(n,sun);
			vec3 material=base-vec3(.017,.027,.039)*st.y-.012*st.x;
			vec3 face=material*(.77+.29*lit);
			face+=.102*bell(d+b*.20,max(.6,b*.16));
			face+=.11*pow(max(0.,dot(n,normalize(vec3(-.24,-.41,.94)))),24.);
			face+=vec3(.07,.058,.044)*max(0.,g.y)*ramp;
			vec3 wall=base*vec3(.74,.705,.64)+.056*bell(side+2.,2.);
			c=mix(wall,face,mask);
			float ao=dist_box(p-vec2(.55,depth+.75),h,r);
			float shade=(shell?.23:.34)*bell(max(0.,ao),shell?2.3:2.)+.105*bell(max(0.,ao),3.7);
			c=mix(vec3(.33,.191,.049),c,cover);
			a=max(cover,shade);
		} else if(finish<4.5) {
			// Recessed display glass or illuminated copy bed.
			bool glass=finish<3.5;
			float band=glass?5.:10.;
			c+= (glass ? -.055 : .034)*st.y;
			c*=1.-(glass?.38:.16)*exp(min(0.,d)/band)*(1.-.49*st.y);
			c+= (glass?.125:.025)*bell(st.x+.68,.36)*bell(st.y+.62,.26);
			c+= (glass?.048:.015)*bell(st.y+.65,.28);
			c+=.043*bell(d+2.,1.1)*max(st.y,0.);
			float rim=bell(d-.8,.95);
			c=mix(st.y<0.?vec3(.38,.263,.093):vec3(1.,.98,.91),c,mask);
			a=max(mask,rim*(st.y<0.?.32:.87)*abs(st.y));
		} else if(finish<5.5) {
			// Diffused contact shadow. Its width follows the sprite's feet.
			c=base;
			a=exp(-dot(st,st)*3.3)*mask;
		} else if(finish<6.5) {
			// Small moulded pilot lamp.
			float len=length(st);
			c=base*(1.-.28*len)+.36*bell(st.x+.29,.37)*bell(st.y+.36,.36);
			c+=.12*bell(len-.63,.19)*max(st.y,0.);
			c=mix(vec3(.38,.25,.07),c,mask);
			a=max(mask,.49*bell(d-.2,1.2));
		} else {
			// A single analytic annulus keeps both sides and the rounded tips
			// concentric even at fractional widget zoom. Start at twelve o'clock.
			float rad=h.x-5.;
			float dist=length(p);
			float band=abs(dist-rad);
			float edge=max(.12,.65*length(vec2(dFdx(dist),dFdy(dist))));
			a=1.-smoothstep(2.25-edge,2.25+edge,band);
			vec3 track=finish<7.5 ? vec3(.816,.769,.639) : vec3(.467,.506,.380);
			float turn=radius*.001*TAU;
			float angle=atan(p.x,-p.y);
			if (angle<0.) angle+=TAU;
			vec2 end_pt=vec2(sin(turn),-cos(turn))*rad;
			float cap=min(distance(p,vec2(0.,-rad)),distance(p,end_pt));
			float fill=angle<=turn ? 1. : 1.-smoothstep(2.25-edge,2.25+edge,cap);
			c=mix(track,base,turn>0. ? fill : 0.);
		}
		COLOR=vec4(c,a*tint.a);
	}
}
