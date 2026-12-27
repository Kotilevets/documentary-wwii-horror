// Rest coordinates follow the lid itself. Code 69 is the crease, 86
// the waterline and 93 the contact edge. Neither iris motion nor a
// change of camera can drag an eyelid crease across the skin.
float bell_lid97(float q97) {
	return exp(-q97*q97);
}

vec3 lid_colour97(vec3 tint97, vec2 mm97, float zone97, float age97,
		float salt97, float blink97, float span97) {
	float code97=255.*zone97;
	if(code97<64.25 || code97>94. || span97>2.42) return tint97;
	float axis97=abs(mm97.x)-42.;
	float field97=(1.-smoothstep(11.,19.4,abs(axis97)))*(1.-smoothstep(10.,17.,abs(mm97.y-26.)));
	if(field97<.001) return tint97;
	float top97=smoothstep(24.6,28.2,mm97.y);
	float seed97=sign(mm97.x)*.83+salt97*4.83;
	float shut97=clamp(blink97,0.,1.);
	float near97=field97*(1.-smoothstep(.41,2.42,span97))*smoothstep(64.25,66.,code97);
	// Compression at the upper fold gives way to a lower and shallower
	// crease when the tarsal plate rolls down. The lower fold gathers.
	float taper97=.22*sin(axis97*.29+seed97)+.091*sin(axis97*.88+seed97);
	float peak97=mix(68.32,69.14,top97)+taper97;
	float d97=(code97-peak97)/(.62+.23*age97+.54*span97);
	float press97=mix(.43+.22*shut97,1.-.84*shut97,top97);
	float furrow97=bell_lid97(d97)+.29*bell_lid97(1.38*d97+2.67)*age97;
	float lip97=bell_lid97(.77*d97-1.42);
	float ao97=press97*((.258+.123*age97)*furrow97-.047*lip97);
	// Very shallow arcing lines remain below the fold. Do not retain
	// high frequencies when the camera recedes.
	float pleat97=bell_lid97((code97-71.31+.47*taper97)/.37);
	ao97+=pleat97*(.031+.069*age97)*(1.-smoothstep(.12,.55,span97))*(1.-.63*shut97);
	float edge97=bell_lid97((code97-84.7)/3.45);
	float film97=edge97*(1.-.74*top97)*(1.-.76*shut97);
	float lash97=top97*bell_lid97((code97-82.3)/4.3);
	tint97*=1.-near97*(ao97+.117*lash97);
	return tint97*(1.+near97*film97*vec3(.11,-.065,-.047));
}
