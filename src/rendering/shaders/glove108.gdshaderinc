// Four stitched strips on the palm. A shared, inclined divider keeps
// the seams apart, including the triangles between successive rings.
// In the closed pose the metacarpals rotate into the handle's XY frame.
float lanes108(inout vec3 p, float digit, vec3 rest, float spread, float clenched) {
	if(digit<.5 || digit>4.5)return .0;
	float order=digit-1.;
	float drift=.213*(rest.y+.314);
	float centre=-.163+.0217*order+drift+(.134-.014*spread)*clenched;
	float half108=.01085;
	float old=p.z-centre;
	float lo=digit<1.5?-.024:-half108+.0002;
	float hi=digit>3.5?.024:half108-.0002;
	p.z=centre+clamp(old,lo,hi);
	// The occlusion dies off on the dorsal surface and beyond the
	// shorter neighbour. There is no fictitious fifth lane outside.
	float pair108=old<.0?digit-1.:digit;
	float reach=pair108>2.5?.066:.081;
	float end=1.-smoothstep(reach-.012,reach+.002,-rest.y-.314);
	float gap=min(old-lo,hi-old);
	return (1.-smoothstep(.0,.0065,gap))*end;
}
