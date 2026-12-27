// Skin coverage in the bind-space portrait. Decouple the wet eyelids,
// cornea, vermilion and facial hair from the dry skin response.
float epidermis95(vec2 mm,float zone) {
	float mask95=smoothstep(.235,.245,zone)*(1.-smoothstep(.26,.32,zone));
	if(mask95<.001) return 0.;
	vec2 q95=vec2(abs(mm.x),mm.y);
	float line95=mm.y+42.+.034*mm.x+.0026*mm.x*mm.x;
	float mouth95=(1.-smoothstep(8.7,14.,abs(line95)))*(1.-smoothstep(28.,38.,q95.x));
	float lid95=(1.-smoothstep(16.,25.,abs(q95.x-41.)))*(1.-smoothstep(7.,15.,abs(q95.y-26.)));
	return mask95*(1.-max(mouth95,lid95));
}

// Perceptual roughness and dielectric response. The tip and ridge of
// the nose retain a narrow highlight. Keep a softer, wider response on
// the cheek pads. Unresolved relief is folded into roughness.
vec2 finish95(vec2 p95,float age95,float texture_rough95,float px95){
	float x95=abs(p95.x);
	float t95=(1.-smoothstep(7.,23.,x95))*(1.-smoothstep(15.,35.,abs(p95.y-1.)));
	float brow95=(1.-smoothstep(17.,56.,x95))*smoothstep(32.,61.,p95.y);
	float chin95=(1.-smoothstep(9.,31.,x95))*(1.-smoothstep(6.,21.,abs(p95.y+69.)));
	float film95=max(t95,max(.62*brow95,.35*chin95));
	float local95=clamp(texture_rough95-.60,-.18,.18);
	float matte95=.653+.049*age95-.164*film95+.83*local95+.022*smoothstep(.18,.92,px95);
	float glint95=.192+.085*film95-.018*age95-.148*local95;
	return vec2(clamp(matte95,.435,.813),clamp(glint95,.143,.301));
}

// In the street rigs the unshadowed sky fill used on the whole costume
// also lifted skin in the shadows. Keep some alongside real lighting.
float sky_fill95(vec4 ink95,vec2 mm95) {
	if(ink95.a>=.65) return 1.;
	return 1.-.59*epidermis95(mm95,ink95.g);
}
