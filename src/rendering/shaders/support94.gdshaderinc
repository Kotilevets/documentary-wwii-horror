// Rest displacement in millimetres. Each row contains (value, dx, dy)
// in the positive half of the head. All first derivatives vanish at the
// boundary of a pad, so lighting stays continuous when the head turns.
uniform vec4 support94 = vec4(0.);

vec3 soft_pad94(vec2 p, vec2 centre, vec2 span) {
	vec2 v=(p-centre)/span;
	float k=max(0.,1.-dot(v,v));
	return vec3(k*k, -4.*k*v/span);
}

#include "res://src/rendering/shaders/cheek98.gdshaderinc"

void support_field94(vec2 p, out vec3 sx, out vec3 sy, out vec3 sz) {
	float side=sign(p.x);
	vec2 q=vec2(abs(p.x),p.y);
	// Contact-free domains. Stop below the wet eyelid and on the
	// cheek side of the oral commissure, even at full jaw excursion.
	vec3 cheek=soft_pad94(q,vec2(53.,-20.),vec2(20.,33.));
	vec3 pouch=soft_pad94(q,vec2(51.,-55.),vec2(18.,26.));
	vec3 under=soft_pad94(q,vec2(39.,5.),vec2(22.,8.));
	vec3 chin=soft_pad94(q,vec2(0.,-84.),vec2(46.,17.));
	// A fixed upper furrow and the softer bank immediately outside it.
	// Propagate the shear to dy for the corresponding lighting normal.
	vec2 folded=vec2(q.x+.52*(p.y+15.),p.y);
	vec3 fold=soft_pad94(folded,vec2(17.,-19.),vec2(5.,9.));
	vec3 bank=soft_pad94(folded,vec2(24.,-19.),vec2(9.,9.));
	fold.z+=.52*fold.y;
	bank.z+=.52*bank.y;
	float full=side*support94.w;
	float raised=clamp(action84.x+response89.x+.15*side*action84.w,-.36,1.);
	float open=clamp(follow88.z,0.,1.);
	float firm=clamp(.65*follow88.x+.35*mouth84.x,0.,1.);
	float squint=clamp(response89.y,0.,1.);
	// The masseter supports the jaw on compression. The softer pad
	// stretches and flattens after the jaw starts opening.
	float drop=support94.x*(1.+.115*full)*(1.-.39*raised-.12*firm+.11*open);
	float jowl=support94.y*(1.+.178*full)*(1.-.29*open+.12*firm);
	float relief=support94.z*(1.+.13*full)*(1.+.29*raised);
	float bag=relief*(1.-.36*squint);
	sx=side*(.56*jowl*pouch-.195*drop*cheek-.28*relief*bank);
	sy=-drop*(cheek+.27*bank)-.83*jowl*pouch-.94*bag*under-.38*support94.y*chin;
	sz=.31*drop*cheek-jowl*pouch-1.25*bag*under+relief*(.75*fold-1.08*bank)-.31*support94.y*chin;
	speech_pads98(q,side,sx,sy,sz);
}

vec3 soft_offset94(vec2 p) {
	if(p.y>=13. || p.y<=-101. || abs(p.x)>=75.) return vec3(0.);
	vec3 sx,sy,sz;
	support_field94(p,sx,sy,sz);
	return vec3(sx.x,sy.x,sz.x);
}

void soft_normal94(inout vec3 n,vec2 p,float front) {
	if(p.y>=13. || p.y<=-101. || abs(p.x)>=75.) return;
	vec3 sx,sy,sz;
	support_field94(p,sx,sy,sz);
	vec2 gradient=n.x*sx.yz+n.y*sy.yz+n.z*sz.yz;
	n=normalize(n-vec3(sign(p.x)*gradient.x,gradient.y,0.)*front);
}
