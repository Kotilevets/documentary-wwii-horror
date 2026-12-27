// Hair alpha is stored in UNORM8. The rest shell never leaves its bone.
float lock_weight85(float mask85) {
	return clamp((mask85*255.-226.)/11.,0.,1.);
}

// Piecewise cubic between constrained particles. Both braids start on
// the same skull and move independently all the way to the bow.
vec3 plait85(float along85, vec3 middle85, vec3 end85) {
	float t85=clamp(along85/.32,0.,1.);
	float u85=min(1.,t85*2.);
	float v85=max(0.,t85*2.-1.);
	float c85=u85*u85*(u85-1.)+v85*(1.-v85)*(1.-v85);
	return middle85*smoothstep(0.,.5,t85)+(end85-middle85)*smoothstep(.5,1.,t85)+.5*end85*c85;
}
