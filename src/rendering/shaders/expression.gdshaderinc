// PatrolExpression drives the rest mesh in head-local space. UV2 is the
// displacement to the closed eyelid seam. Both edges share one target.
instance uniform vec4 eyes = vec4(0.0);
instance uniform vec4 effort = vec4(0.0);

void expression_pose(inout vec3 pos, inout vec3 normal, inout vec2 uv, vec2 seam) {
	vec3 p = pos * 1000.0;
	float u = abs(p.x);
	float front = smoothstep(25.0, 76.0, -p.z);
	float brow = effort.x;
	float jaw = effort.y;
	float air = effort.z * (1.0 - 0.62*jaw);
	float lift = eyes.w;
	// The upper lid follows the pupil on a downward glance.
	float shutter = mix(0.24*brow - 0.22*lift - 0.047*eyes.y, 1.0, eyes.z);
	vec2 move = seam * shutter;
	pos.yz += move;
	uv.y += move.x;
	// Draw the inner ends of the brows down and together. The underlying
	// brow ridge follows the hair, leaving the lid margins free to meet.
	float ridge = front * smoothstep(31.5, 41.0, p.y) * (1.0 - smoothstep(50.0, 66.0, p.y));
	float inner = 1.0 - smoothstep(20.0, 64.0, u);
	float frown = ridge * inner * brow;
	pos.y += 0.001 * (3.8*ridge*lift - 6.1*frown);
	pos.x -= 0.0026 * sign(p.x) * frown;
	pos.z -= 0.0027 * frown;
	normal.y -= 0.24 * frown;
	// Subtle flare during inhalation. Keep the centre of the nose fixed.
	float wing = front * smoothstep(4.0, 12.0, u) * (1.0-smoothstep(14.0, 25.0, u))
			* (1.0 - smoothstep(1.0, 10.0, abs(p.y+12.0)));
	pos.x += sign(p.x) * 0.00105 * wing * (air + 1.16*jaw);
	pos.z -= 0.00072 * wing * air;
	// Let the chin drop on an exhale, set the masseter, press the lips
	// together and draw the corners down as the guard becomes alert.
	float chin = front * smoothstep(28.0, 62.0, -p.y);
	float muscle = smoothstep(45.0, 73.0, u) * smoothstep(8.0, 57.0, -p.z)
			* (1.0 - smoothstep(7.0, 37.0, abs(p.y+47.0)));
	float lip = front * (1.0-smoothstep(29.0, 43.0, u))
			* (1.0 - smoothstep(6.0, 18.0, abs(p.y+43.0)));
	float corner = smoothstep(12.0, 34.0, u);
	float line = p.y + 42.0 + 0.036*p.x + 0.003*p.x*p.x;
	pos.x += 0.001 * sign(p.x) * (3.8*muscle + 1.65*corner*lip) * jaw;
	pos.y += 0.001 * (chin*(1.9*jaw+1.24*air) - lip*jaw*(2.9*corner + 0.41*line));
	pos.z -= 0.001 * (chin*(2.7*jaw + 0.53*air) - lip*jaw*0.68);
	// Lower jaw rotates down and back. Stretch the recessed seam while
	// keeping both lip corners attached and preserving the upper lip.
	float gap = 1.0 - smoothstep(7.0, 30.0, u);
	float bottom = mix(chin, 1.0 - smoothstep(-1.3, 1.2, line), gap * lip);
	float drop = joint.x * front * bottom;
	pos.y -= 0.023 * drop;
	pos.z += 0.0042 * drop;
	float syllable = clamp(joint.x, 0.0, 1.0);
	float rounded = 4.0*syllable*(1.0-syllable);
	float upper = smoothstep(0.0,2.6,line)*(1.0-smoothstep(5.5,9.0,line));
	pos.x *= 1.0 - (0.064*syllable+0.108*rounded)*lip;
	pos.z -= 0.0022 * rounded * gap * lip;
	pos.y += 0.0017 * upper * gap * lip * syllable;
	normal.x += sign(p.x) * muscle * jaw * 0.22;
	normal = normalize(normal);
}
