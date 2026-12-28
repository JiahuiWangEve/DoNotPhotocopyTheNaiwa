// Local eye sockets in source texels. They follow the same UV and body
// transform as the sprite. Only shade existing pixels, so the outline and
// collision mask stay identical. The deity already squints.
vec3 focus_face(vec3 skin,vec2 pos,vec2 blink) {
	int id=int(blink.x);
	if (id==5 || id==18) pos*=0.2;
	if (pos.y>140.) return skin;
	vec4 eye;
	vec3 tone=vec3(.91,.79,.405);
	if (id==0) {
		eye=pos.x<105.?vec4(92.,51.,6.,17.):vec4(141.,46.,25.,24.);
		tone=vec3(.877,.773,.381);
	} else if(id==1) {
		eye=pos.x<81.?vec4(38.5,106.5,23.,27.):vec4(127.5,48.5,25.5,27.);
		tone=vec3(.95,.843,.438);
	} else if(id==2) {
		eye=vec4(pos.x<106.?72.:140.,47.,15.,16.);
		tone=vec3(.931,.805,.48);
	} else if(id==3) {
		eye=pos.x<91.?vec4(68.,64.,10.,10.):vec4(113.,67.,12.5,11.5);
	} else if(id==4) {
		eye=pos.x<128.?vec4(110.,48.,11.,17.):vec4(164.,50.,20.,18.);
		tone=vec3(.86,.544,.59);
	} else if(id==5) {
		eye=vec4(pos.x<145.?123.:168.4,42.,9.6,9.7);
		tone=vec3(.952,.803,.39);
	} else if(id==6) {
		eye=pos.x<95.?vec4(22.,75.,23.,25.):vec4(153.,76.,30.,28.);
		tone=vec3(.95,.887,.453);
	} else if(id==7 || id==17) {
		eye=pos.x<89.?vec4(72.,49.,8.,10.):vec4(110.,49.,12.,11.);
		tone=id==7?vec3(.934,.834,.488):vec3(1.,.754,.249);
	} else if(id==8) {
		eye=pos.x<80.?vec4(55.,78.,15.,11.):vec4(104.,77.,12.,10.);
		tone=vec3(.825,.717,.571);
	} else if(id==9) {
		eye=pos.x<168.?vec4(147.,54.,13.,11.):vec4(185.,54.,5.,8.);
		tone=vec3(.879,.764,.344);
	} else if(id==10) {
		eye=pos.x<184.?vec4(148.,59.,14.,19.):vec4(227.,46.,20.,19.);
		tone=vec3(.924,.739,.273);
	} else if(id==11) {
		eye=pos.x<134.?vec4(100.,74.,14.,15.):vec4(169.,61.,13.,15.);
		tone=vec3(.952,.868,.509);
	} else if(id==12) {
		eye=pos.x<64.?vec4(47.,17.,6.,9.):vec4(79.,18.,10.,9.);
	} else if(id==13) {
		eye=pos.x<192.?vec4(159.,65.,14.,19.):vec4(232.,67.,20.,19.);
		tone=vec3(.884,.823,.81);
	} else if(id==15) {
		eye=pos.x<145.?vec4(133.,36.,8.,8.):vec4(156.,29.,6.,6.);
		tone=vec3(.846,.716,.338);
	} else if(id==16) {
		eye=pos.x<74.?vec4(18.,57.,17.,21.):vec4(110.,81.,29.,28.);
		tone=vec3(.821,.664,.418);
	} else if(id==18) {
		eye=pos.x<32.?vec4(16.,53.,9.6,14.):vec4(57.,55.,16.,15.);
		tone=vec3(.99,.84,.46);
	} else return skin;
	vec2 local=pos-eye.xy;
	if (id==1) {
		// In the tilted portrait the line between the sockets is the
		// horizontal axis of the face. UVs also mirror it on a turn.
		vec2 axis=normalize(vec2(89.,-58.));
		local=vec2(dot(local,axis),dot(local,vec2(-axis.y,axis.x)));
	}
	vec2 q=local/eye.zw;
	float radius=length(q);
	if(radius>1.1) return skin;
	float close=blink.y;
	float cover=1.-smoothstep(id==1?.96:.88,1.09,radius);
	float arc=0.23-0.275*q.x*q.x;
	float gap=abs(q.y-arc);
	float height=mix(1.35,-.17,close);
	float lid=smoothstep(height-.10,height+.1,gap)*cover;
	float crease=(1.-smoothstep(.055,.26,gap))*(1.-smoothstep(.63,.98,abs(q.x)))*smoothstep(.7,.95,close);
	vec3 fold=tone-.112*q.y-.045*radius+.045;
	return mix(mix(skin,fold,lid),vec3(.226,.142,.059),crease);
}
