// x: vermilion coverage, y: raised pale border, z: inner moisture.
// Millimetres in rest space. This field is shared by the rolls and the
// underlying face so the material has no contour at their intersection.
vec3 vermilion93(vec2 p93,float line93,float footprint93){
	float width93=abs(p93.x);
	if(width93>=35. || abs(line93)>=14.) return vec3(0.);
	float t93=min(1.,width93/32.7);
	float upper93=smoothstep(-1.,1.,line93);
	// Follow the paired lower lobes and the ridges around the philtrum.
	// Preserve a soft colour boundary between samples of the mesh.
	float dip99=exp(-p93.x*p93.x*.0473);
	float bow93=1.-.213*dip99+.141*exp(-pow(abs(width93-6.7)*.263,2.));
	float lobes99=exp(-pow(abs(width93-8.37)*.159,2.));
	float lower99=1.+.065*lobes99-.028*dip99;
	float height93=mix(7.85*lower99,6.53*bow93,upper93)*(.99-.76*t93*t93);
	float d93=abs(line93)-height93;
	float feather93=1.52+min(2.35,.61*footprint93);
	float ends93=1.-smoothstep(24.,33.,width93);
	float body93=(1.-smoothstep(-feather93,feather93,d93))*ends93;
	float rim93=(1.-smoothstep(.0,1.22+.35*footprint93,abs(d93-.19)))*ends93;
	float moist93=(1.-smoothstep(1.05,4.7,abs(line93)))*body93;
	moist93*=.71+.27*lobes99;
	return vec3(body93,rim93,moist93);
}

// Break the vertical furrows into short fans towards the corners. The
// slope and colour use the same phase. Subpixel ridges fade with distance.
float fold93(vec2 p93,float line93,float footprint93){
	float seed99=complexion87.y;
	float branch99=sin(.77*p93.x+.28*line93+seed99);
	float phase93=p93.x*(1.+.009*abs(line93))+.19*branch99;
	float arc93=sin(3.76*phase93+.57*sin(.75*line93+.21*p93.x));
	float vein93=sin(6.31*phase93-.16*line93+seed99);
	float fade99=.64+.25*branch99+.11*sin(1.18*p93.x-.65*line93);
	float broad99=arc93*(1.-smoothstep(.29,.92,footprint93));
	float fine99=vein93*(1.-smoothstep(.18,.53,footprint93));
	return (.74*broad99+.26*fine99)*fade99;
}

vec3 lip_tone93(vec3 colour93,vec3 blurred93,vec2 p93,float line93,float footprint93,float zone93){
	if(abs(p93.x)>=35. || abs(line93)>=14.) return colour93;
	vec3 field93=vermilion93(p93,line93,footprint93);
	float inner93=smoothstep(.193,.24,zone93);
	float low93=1.-smoothstep(-1.6,.6,line93);
	// A low frequency sample of the same portrait softens the transition
	// at the white roll without painting a second outline over its edge.
	vec3 soft93=mix(colour93,blurred93,.38*field93.y*inner93);
	soft93*=1.+field93.y*inner93*(.043+.042*(1.-low93));
	float flush93=(.18+.34*low93)*field93.x;
	soft93*=1.+vec3(.081,-.057,-.083)*flush93;
	float micro93=fold93(p93,line93,footprint93);
	soft93*=1.-.038*micro93*field93.x*inner93;
	// Thin lining towards the moist inner lip. Keep the deeper mouth dark.
	float edge93=(1.-smoothstep(.192,.236,zone93))*field93.z;
	return mix(soft93,vec3(.083,.022,.021),.58*edge93);
}
