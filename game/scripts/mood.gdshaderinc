// This stage draws portraits, props and text in one canvas. A reserved tint
// (red=0, green=mode/8, blue=amount) marks only the character artwork.
vec2 mood_decode(vec3 ink) {
	if (ink.r < .002 && ink.g > .11 && (ink.g < .39 || abs(ink.g-.50)<.002)) {
		return vec2(round(ink.g * 8.), ink.b);
	}
	return vec2(0.);
}

vec3 mood_skin(vec3 original, vec2 tag) {
	// Recover the local light falling on warm skin. Keep the green eyes,
	// dark feet, white reflections, mouth and the rooster's red crest.
	float light = dot(original, vec3(.49,.44,.07));
	if (tag.x>3.5) {
		// This source has a cream belly, olive eyes and brown hands.
		float warm=smoothstep(-.045,.025,original.r-original.g);
		float yellow=smoothstep(.2,.48,original.r-original.b);
		float weight=warm*yellow*smoothstep(.33,.57,light);
		vec3 crimson=mix(vec3(.49,.012,.053),vec3(.96,.049,.079),smoothstep(.34,.76,light));
		crimson=mix(crimson,vec3(1.,.46,.43),smoothstep(.69,.985,light));
		return mix(original,crimson,weight*tag.y);
	}
	float body = smoothstep(.28,.54,light);
	body *= smoothstep(-.052,.032, original.r-original.g);
	body *= smoothstep(.12,.34,original.g);
	body *= 1.-smoothstep(.36,.53,original.r-original.g);
	body *= 1.-smoothstep(.86,1.,min(original.r,min(original.g,original.b)));
	float level = clamp((light-.29)/.71,0.,1.);
	vec3 shade, middle, highlight;
	if (tag.x < 1.5) {
		shade=vec3(.48,.19,.045);
		middle=vec3(1.,.555,.092);
		highlight=vec3(1.,.946,.62);
	} else if (tag.x < 2.5) {
		shade=vec3(.39,.047,.083);
		middle=vec3(.971,.215,.137);
		highlight=vec3(1.,.677,.45);
	} else {
		shade=vec3(.16,.165,.376);
		middle=vec3(.405,.661,.887);
		highlight=vec3(.878,.956,1.);
	}
	// Local occlusion is retained in the ramp. Mix some of the original
	// chroma back in for surface detail, especially under the hands.
	vec3 skin = mix(shade,middle,min(level*1.50,1.));
	skin += (highlight-middle)*smoothstep(.61,1.,level);
	float belly = (1.-smoothstep(.23,.48,original.r-original.b))
		*smoothstep(.58,.74,light);
	skin = mix(skin, vec3(light*1.04,light,.96*light),belly*.51);
	return mix(original,skin,body*tag.y*.92);
}
