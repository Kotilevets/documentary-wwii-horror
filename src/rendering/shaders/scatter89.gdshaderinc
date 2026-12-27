// Native diffusion radius, transmitted fraction, optical depth in metres.
// The support is measured in undeformed head coordinates (millimetres).
// Thin parts transmit more light from behind. Nothing here emits light.
float footprint89(vec3 view_position) {
	vec3 pixel = fwidth(view_position) * 1000.;
	return 1. - smoothstep(.72, 3.65, max(max(pixel.x,pixel.y),pixel.z));
}

vec3 face_transport89(vec2 mm, float zone, float front, float age, float close_up) {
	// The oral cavity, lashes, cornea, brow hairs and scalp are separate
	// materials on one mesh. Narrow transitions keep their edges sharp.
	float skin = smoothstep(.201,.244,zone) * (1.-smoothstep(.26,.36,zone));
	if (skin*close_up < .001) return vec3(0.,0.,.012);
	float x = abs(mm.x);
	float y = mm.y;
	float ear = smoothstep(88.,99.,x)*(1.-smoothstep(18.,39.,abs(y-3.)));
	float cheek = 1.-smoothstep(.29,1.,length(vec2((x-48.)*.032,(y+5.)*.039)));
	float wing = 1.-smoothstep(.23,1.,length(vec2((x-12.)*.121,(y+12.)*.159)));
	float orbit = 1.-smoothstep(.56,1.18,length(vec2((x-41.)*.05,(y-26.)*.098)));
	float lip = 1.-smoothstep(2.1,6.9,abs(y+42.+.035*mm.x+.0025*x*x));
	lip *= 1.-smoothstep(15.,34.,x);
	float thin = max(ear,front*(.72*wing+.43*lip));
	float tissue = skin*close_up*max(ear,.51+.49*front);
	tissue *= (1.-.84*orbit*front)*(1.-.19*age);
	// Keep the mouth border and the eyelids as sharp as the tooth and
	// iris edges. Only the diffuse lighting is filtered by Forward+.
	float spread = (.056+.048*cheek*front+.052*ear+.017*wing*front)*(1.-.62*lip*front);
	// Reduce diffuse blur in the broad, thicker parts of the face.
	// Keep the narrow backlit margins, mouth and orbital transitions.
	float lip95=(1.-smoothstep(8.7,14.,abs(y+42.+.034*mm.x+.0026*x*x)))*(1.-smoothstep(28.,38.,x));
	float thick95=front*(1.-max(max(orbit,lip95),max(wing,ear)));
	spread*=1.-(.32+.14*cheek)*thick95;
	// Follow the oblique underside of the jaw. Keep the shadow from
	// the mandible, but widen the warm transition onto the neck.
	float jaw101=smoothstep(56.,84.,-y+.23*x)*(1.-smoothstep(66.,89.,x));
	spread+=.024*jaw101*(1.-lip);
	return vec3(tissue*spread, tissue*(.042*(1.-.37*thick95)+.72*thin), mix(.011,.038,thin));
}

vec3 hand_transport89(float fingertip, float nail, float pressure, float close_up) {
	float skin = (1.-clamp(nail,0.,1.))*close_up;
	float thin = clamp(fingertip,0.,1.);
	float load = clamp(pressure,0.,1.);
	// Preserve the shadowed edge of an impression and the hard nail.
	return vec3(skin*mix(.059,.112,thin)*(1.-.74*load),
			skin*mix(.084,.58,thin)*(1.-.89*load), mix(.015,.041,thin));
}

vec3 street_transport89(vec4 ink, vec2 chart, float age, float close_up) {
	if(ink.a<.65) return face_transport89(chart,ink.g,1.-smoothstep(.2,.6,ink.a),age,close_up);
	// The two adjacent UNORM8 codes 169/170 are skin/nail. For paper
	// and bread the vertex stage has already restored finger coordinates.
	if(ink.a>.659 && ink.a<.6664) {
		float pad = smoothstep(.033,.065,chart.y);
		float nail = smoothstep(.6632,.6664,ink.a);
		return hand_transport89(pad,nail,.16,close_up);
	}
	return vec3(0.,0.,.012);
}
