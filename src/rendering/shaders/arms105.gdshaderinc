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

// Keep the point of the elbow round and draw the opposing fold inwards.
// Compression in the plane of the bend is recovered across the elbow.
void elbow105(inout vec3 p,inout vec3 n,vec3 pivot,vec3 upper,vec3 lower,float flex){
	vec3 line=cross(upper,lower);
	if(flex<.001 || dot(line,line)<.0001)return;
	vec3 ray=p-pivot;
	float w=1.-smoothstep(.064,.118,length(ray));
	if(w<=0.)return;
	vec3 across=normalize(line);
	vec3 inside=normalize(lower-upper);
	float pressure=.087*flex*w;
	float k=1.+pressure;
	p+=pressure*(across*dot(ray,across)-inside*(dot(ray,inside)/k+.045));
	n=normalize(n+pressure*(inside*dot(n,inside)-across*dot(n,across)/k));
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
