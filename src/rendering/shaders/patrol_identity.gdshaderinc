// Static identity for the human Head material only. Endpoints, features
// and distances are in local millimetres. See patrol_roster.gd.
#define STREET102
#include "res://src/rendering/shaders/locks85.gdshaderinc"
uniform vec4 physique = vec4(0.0);
uniform vec4 features = vec4(0.0);
uniform vec4 grooming = vec4(0.0);
uniform vec4 scar = vec4(0.0);

// Signed distance into the hair, from the fringe down to the sideburn
// and over the nape. The four cuts have opposite partings where needed.
float hairline(vec3 p) {
	float cut = abs(grooming.w);
	float x = p.x * sign(grooming.w);
	float u = abs(x);
	float edge = 81.0 + 0.0016*u*u;
	float burn = 14.0;
	if (cut == 2.0) {
		edge = 76.0 + 0.12*x + 5.0*cos(0.065*x - 1.7);
		edge += 9.0 * (1.0 - smoothstep(0.0,12.0,abs(x - 38.0)));
		burn = -9.0;
	} else if (cut == 3.0) {
		edge = 70.0 - 0.07*x + 4.7*sin(x*0.124) + 1.9*sin(x*0.23);
		burn = -20.0;
	} else if (cut == 4.0) {
		edge = 86.0 + 21.0*smoothstep(8.0,49.0,u);
		burn = 4.0;
	}
	edge = mix(edge, burn, smoothstep(-88.0, -42.0, p.z));
	edge += 22.0*smoothstep(-38.0,-22.0,p.z) - 53.0*smoothstep(-2.0,65.0,p.z);
	// The separate inner and outer ear loops sit outside the cut.
	return p.y - edge - 53.0*smoothstep(96.0, 101.0, u);
}

void carve_person(inout vec3 pos, inout vec3 n, vec3 rest) {
	// Deform the actual blink pose as a continuous volume: at full closure
	// upper lid, lower lid and cornea must all sample the very same field.
	vec3 p = pos * 1000.0;
	float u = abs(p.x);
	float side = sign(p.x);
	float front = smoothstep(12.0, 77.0, -p.z);
	float jaw = smoothstep(14.0, 58.0, -p.y) * (1.0 - smoothstep(78.0,118.0,-p.y));
	float cheek = (1.0 - smoothstep(3.0,40.0,abs(p.y+10.0))) * smoothstep(24.0,67.0,u);
	p.x += side * (physique.x*jaw + 0.35*physique.x*cheek) * smoothstep(0.0,70.0,u);
	p.y -= physique.y * jaw * (0.25 + 0.75*front);
	p.z -= 0.48 * physique.y * jaw * front;
	n.x += side * 0.012 * physique.x * jaw;
	// Keep the bridge and both nostril wings inside the police mask.
	float nose = front * (1.0 - smoothstep(7.0,27.0,u)) * (1.0 - smoothstep(10.0,31.0,abs(p.y+3.0)));
	p.x += side * nose * physique.z * smoothstep(0.0,10.0,u);
	p.z -= nose * physique.w;
	n.x -= side * 0.054 * physique.z * nose;
	float socket = front * smoothstep(10.0,28.0,u) * (1.0-smoothstep(57.0,84.0,u))
			* (1.0 - smoothstep(15.0,36.0,abs(p.y-30.0)));
	p.x += side * features.x * socket;
	p.y += socket * features.y * clamp((u-41.0)*0.051,-1.0,1.0) * smoothstep(30.0,42.0,p.y);
	float lips = front * (1.0 - smoothstep(5.5,20.0,abs(p.y+43.0))) * (1.0 - smoothstep(32.0,56.0,u));
	p.x += sign(p.x) * features.z * smoothstep(0.0,32.0,u) * lips;
	p.y += features.w * smoothstep(10.0,32.0,u) * lips;
	float age = smoothstep(22.0,54.0,grooming.x);
	p.z += age * 3.6 * cheek * front;
	float mantle = smoothstep(-1.0, 17.0, hairline(rest * 1000.0));
	float length_mm = abs(grooming.w) == 3.0 ? 6.5 : (abs(grooming.w) == 2.0 ? 4.4 : 1.2);
	// Round the low crown of the fitted mesh within the cap and helmet.
	float crown = smoothstep(80.0,111.0,p.y);
	float radius = length(vec2(p.x, (p.z-8.5)*0.886));
	float dome = 63.0 + 85.0*sqrt(max(0.0,1.0-radius*radius/10712.25));
	p.y = mix(p.y, dome, crown);
	p.xz *= 1.0 - 0.18*crown*(1.0 - smoothstep(25.0,76.0,radius));
	n = mix(n, normalize(vec3(p.x, max(0.0,p.y-52.0), p.z)), crown*0.79);
	p += normalize(vec3(p.x, max(0.0,p.y), p.z)) * length_mm * mantle;
	n = normalize(n);
	pos = p * 0.001;
}

// Paired light and shadow for a wrinkle; the amplitude tapers off before
// the line gets thinner than a pixel.
float crease_line(float d, float width) {
	return 1.0 - smoothstep(0.0, width, abs(d))
			- 0.46 * (1.0 - smoothstep(0.0, width, abs(d+width)));
}

float scar_line(vec2 p, float noise) {
	vec2 path = scar.zw - scar.xy;
	if (dot(path, path) < 1.0) { return 0.0; }
	float t = clamp(dot(p-scar.xy, path) / dot(path, path), 0.0, 1.0);
	float fade = smoothstep(0.0, 0.19, t) * (1.0 - smoothstep(0.76, 1.0, t));
	float d = dot(p - scar.xy, normalize(vec2(path.y, -path.x)));
	d += 0.42*sin(t*9.0) + 0.16*sin(t*26.0) + 0.13*noise;
	float width = 0.36 + fade * (0.82 + 0.2*sin(20.0*t));
	return fade * (0.23*crease_line(d+width, width) - 0.37*crease_line(d-width*0.12, width*1.14));
}

// Bind every fine mark to the undecorated rest surface, before the
// expression, head turn and fear displacement. The world stays greyscale.
vec3 person_surface(vec3 base, vec3 point, float detail, float noise, float pores) {
	vec3 p = point * 1000.0;
	float u = abs(p.x);
	float front = smoothstep(42.0, 77.0, -p.z);
	float age = smoothstep(22.0, 54.0, grooming.x);
	float wear = 0.0;
	if (front > 0.0) {
		float temple = smoothstep(53.0, 64.0, u) * (1.0 - smoothstep(67.0, 83.0, u));
		float fan = p.y-25.0 + 0.18*noise;
		wear += temple * (0.32*crease_line(fan+(u-54.0)*0.43, 0.96)
				+ 0.26*crease_line(fan-0.15*(u-54.0), 0.89)
				+ 0.18*crease_line(fan+0.89*(u-54.0), 1.18));
		// Portrait skin already carries the moving fold in flush87.
		if(cast_eyes.z<=1.) wear+=fold_detail99(p.xy,.4).z;
		float forehead = p.y - 0.0016*u*u + 0.61*sin(p.x*0.18) + noise*0.42;
		wear += (1.0-smoothstep(19.0,59.0,u)) * (0.14*crease_line(forehead-58.0,1.34)
				+ 0.23*crease_line(forehead-64.0+1.6*sin(p.x*0.09+1.4),1.51)
				+ 0.12*crease_line(forehead-72.0+1.34*sin(p.x*0.13),1.44));
		float hollow = p.y - 12.0 - (u-42.0)*(u-42.0)*0.009 + 0.75*sin(p.x*0.14);
		wear += (0.33*crease_line(hollow,2.1) + 0.17*crease_line(hollow+3.4,1.1))
				* (1.0 - smoothstep(9.0, 22.0, abs(u-42.0)));
		base *= 1.04 - 0.13*age - age*front*detail*(wear + 0.09*pores);
		float cut = scar_line(p.xy, noise) * front * detail;
		base *= 1.0 - cut;
		base += albedo * max(0.0, -cut) * 0.49;
		if (grooming.z > 0.0 && p.y < -18.0 && p.y > -59.0) {
			float width = grooming.z == 1.0 ? 29.0 : (grooming.z == 2.0 ? 38.0 : 32.0);
			float t = u / width;
			float top = -25.0 - 11.0*t*t - (grooming.z == 1.0 ? 5.2 : 0.0);
			float bottom = -37.5 - (grooming.z == 2.0 ? 12.0 : 4.0)*t*t;
			float part = 1.0 - smoothstep(0.0, 4.0, u);
			float fringe = min(top - p.y, p.y - bottom) - 4.0*part;
			float field = smoothstep(-1.6, 2.1, fringe + 1.65*noise)
					* (1.0 - smoothstep(0.78,1.04,t + 0.063*pores));
			float tuft = sin(6.7 * (u + p.y*(0.16 + 0.21*t)) + 1.86*noise);
			base = mix(base, albedo * (0.056 + 0.046*detail*tuft + 0.071*age), front*field);
		}
	}
	float h = hairline(p);
	if (h > -3.0) {
		float cut = abs(grooming.w);
		float x = p.x * sign(grooming.w);
		float part = 1.0 - smoothstep(0.3, 3.9, abs(x - 38.0 + 0.22*(p.y-76.0)));
		float comb = 0.0;
		if (cut == 2.0 || cut == 3.0) {
			float arc = (cut == 2.0 ? 0.012 : 0.007) * (x-38.0)*(x-38.0);
			comb = 0.024 * sin(4.4*(p.y+0.29*arc-0.33*p.z)+noise*1.3)
					+ 0.028 * cos(p.y*0.57+arc*0.24);
		}
		float down = 0.028*sin(4.7*p.z - 0.51*p.y + 2.4*noise) + 0.016*sin(1.37*p.z+pores);
		comb = mix(comb, down, smoothstep(-85.0,-52.0,p.z));
		float grey = 0.036 + (cut == 4.0 ? 0.21 : 0.078)*age;
		float lock = grey + detail*(0.038*pores + 0.027*noise + comb);
		if (cut == 2.0) { lock += 0.19*part*front; }
		float cover = smoothstep(-2.2, 3.9, h + 1.39*noise + 1.41*pores);
		// Short regrowth under the helmet fans away from the part
		// before running back across the temple and the nape.
		float side101=smoothstep(-83.,-38.,p.z);
		float flow101=mix(x-.35*p.y+.41*noise,p.z-.11*p.y+.35*noise,side101);
		float edge101=1.-smoothstep(.0,6.5,abs(h));
		if (edge101>.001) {
			// Only the exposed fringe flexes, never the helmet or the
			// hairline itself. Displace the shaft coordinate in mm.
			float stiffness102=.32+.12*sin(flow101*1.61);
			vec3 bend102=strand102(vec2(stiffness102,edge101),237./255.,vec3(0.));
			flow101+=clamp(dot(bend102,vec3(53.,-12.,45.)),-.22,.22);
		}
		float span101=fwidth(flow101);
		float shaft101=sin(flow101*7.98+.47*sin(.27*p.y)+.61*noise);
		float bunch101=cos(flow101*2.32+.19*pores);
		float filter101=1.-smoothstep(.21,1.01,span101);
		float group101=1.-smoothstep(.66,2.72,span101);
		cover=clamp(cover+edge101*(.14*shaft101*filter101+.11*bunch101*group101),.0,1.);
		lock += detail*(.031*shaft101*filter101+.025*bunch101*group101);
		base = mix(base, albedo*max(lock, 0.012), cover);
	}
	return base;
}
