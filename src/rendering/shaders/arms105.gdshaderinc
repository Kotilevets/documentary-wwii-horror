#ifndef ARMS_105_INCLUDED
#define ARMS_105_INCLUDED
// The axial map is identity at both tendons. Its derivative J is
// positive. Stretch the transverse ellipse by 1/sqrt(J) on both axes,
// then redistribute its area between the flexor and extensor sides.
// The differential also includes the change of twist along the limb.
void section105(inout vec3 p,inout vec3 n,vec3 anchor,vec3 axis,vec3 toward,
		float span,float drive,float twist,bool lower){
	vec3 diff=p-anchor;
	float along=dot(diff,axis);
	float t=along/span;
	if(t<=.0 || (!lower && t>=1.))return;
	float half105=lower?.33:.387;
	float u=(t-(lower?.382:.526))/half105;
	float bell=max(0.,1.-u*u);
	if(bell<=0. && (!lower || abs(twist)<.0001))return;
	float h=span*half105;
	float load105=clamp(drive,0.,1.);
	float shorten=(lower?.115:.171)*load105;
	float j=1.-shorten*bell*bell*(1.-7.*u*u);
	float dj=shorten*bell*(18.*u-42.*u*u*u)/h;
	float radius=inversesqrt(j);
	float dr=-.5*radius*dj/j;
	float contour=load105*bell*bell;
	float slope=-4.*load105*bell*u/h;
	float shape=1.+.045*contour;
	float a=radius*shape;
	float b=radius/shape;
	float da=dr*shape+radius*.045*slope;
	float db=(dr-b*.045*slope)/shape;
	vec3 plane=toward-axis*dot(axis,toward);
	if(dot(plane,plane)<.0001) plane=cross(axis,abs(axis.x)<.8?vec3(1.,0.,0.):vec3(0.,0.,1.));
	vec3 x=normalize(plane);
	vec3 y=cross(axis,x);
	float s=clamp((t-.072)/.662,0.,1.);
	float angle=twist*s*s*(3.-2.*s);
	float ds=twist*6.*s*(1.-s)/(.662*span);
	vec3 right=cos(angle)*x+sin(angle)*y;
	vec3 up=cross(axis,right);
	float px=dot(diff,x);
	float py=dot(diff,y);
	float lateral=lower?.0029:.0043;
	float rx=px*a+lateral*contour;
	float ry=py*b;
	float nx=dot(n,x)/a;
	float ny=dot(n,y)/b;
	float nz=(dot(n,axis)-nx*(px*da+lateral*slope-ry*ds)-ny*(py*db+rx*ds))/j;
	p=anchor+axis*(along-shorten*h*u*bell*bell*bell)+right*rx+up*ry;
	n=normalize(right*nx+up*ny+axis*nz);
}

// One smooth local displacement. Apply the inverse transpose of
// I + push * grad^T before evaluating the next anatomical landmark.
// Both displacement and slope vanish at the edge of each ellipsoid.
void ridge106(inout vec3 q,inout vec3 n,vec3 centre,vec3 scale106,vec3 push){
	vec3 u=(q-centre)*scale106;
	float f=max(0.,1.-dot(u,u));
	vec3 grad=-6.*f*f*u*scale106;
	q+=push*(f*f*f);
	n-=grad*(dot(n,push)/(1.+dot(grad,push)));
}

void elbow106(inout vec3 p,inout vec3 n,vec3 pivot,vec3 upper,vec3 lower,
		float flex,float radius,float effort,float side){
	vec3 ray=p-pivot;
	if(dot(ray,ray)>5.*radius*radius)return;
	vec3 line=cross(upper,lower);
	float sin2=dot(line,line);
	if(sin2<.00001)return;
	// Fade the frame near extension, where the hinge axis is ambiguous.
	float w=smoothstep(.0,.08,sin2);
	vec3 across=normalize(line)*(side<0.?-1.:1.);
	vec3 inside=normalize(lower-upper);
	mat3 frame106=mat3(across,inside,normalize(upper+lower));
	vec3 q=transpose(frame106)*ray/radius;
	vec3 local106=transpose(frame106)*n;
	float load106=clamp(abs(effort),.0,1.);
	// The olecranon rides slightly towards the ulna as the arm folds.
	ridge106(q,local106,vec3(-.06,-.95,.05+.18*flex),vec3(1.09,1.19,.94),
			w*vec3(.0,-.064-.105*flex,.027*flex));
	// The medial epicondyle is broader and slightly more proximal.
	ridge106(q,local106,vec3(-.97,.04,-.16),vec3(1.38,1.07,.91),
			w*vec3(-.071-.037*flex,.0,.0));
	ridge106(q,local106,vec3(.98,-.09,-.07),vec3(1.47,1.23,1.06),
			w*vec3(.049+.023*flex,.0,.0));
	// Draw the antecubital fold in and recruit the proximal flexors.
	ridge106(q,local106,vec3(.0,.86,.0),vec3(.94,1.05,1.41),
			w*vec3(.0,-.019-.105*flex,-.024*flex));
	ridge106(q,local106,vec3(-.61,.64,.65),vec3(1.37,1.13,1.21),
			w*(.016+.039*load106+.017*flex)*vec3(-.82,.57,-.32));
	p=pivot+frame106*q*radius;
	n=normalize(frame106*local106);
}

// The outside edge of the cuff stays near the wrist. Retreat only the
// inside of the fold when the heel of a bent hand presses into it.
void cuff105(inout vec3 p,inout vec3 n,vec3 elbow,vec3 axis,float span,vec3 hand,float load){
	vec3 ray=p-elbow;
	float t=dot(axis,ray)/span;
	if(t<.59)return;
	vec3 tilt=hand-axis*dot(axis,hand);
	float contact=dot(ray,tilt);
	float s=clamp((t-.59)/.198,0.,1.);
	float w=s*s*(3.-2.*s);
	float push=clamp(.37*contact,0.,.014)+.0065*load;
	p-=axis*push*w;
	float jac=1.-push*6.*s*(1.-s)/(.198*span);
	vec3 shear=contact>0. && contact<.014/.37?.37*w*tilt:vec3(0.);
	n=normalize(n+dot(n,axis)*((axis+shear)/jac-axis));
}
#endif
