shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;

// Instance data contains simulation age, remaining opacity, motion and a stable per-cast offset.
// The two mesh channels identify the moving part and its own phase, then edge falloff and light gain.
varying vec4 light;
varying float soft_edge;

void vertex() {
	float age = INSTANCE_CUSTOM.x;
	float alpha = INSTANCE_CUSTOM.y;
	float motion = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;
	float part = UV.x;
	float cycle = UV.y;
	float gain = UV2.y;
	soft_edge = UV2.x;
	if (part < 0.5) {
		// Fixed pieces share the cast fade.
	} else if (part < 1.5) {
		// A ridge overtakes the point of the lance, travelling away from the caster.
		gain *= 0.75 + 1.2*max(0.0,1.0-abs(VERTEX.x+1.04-age*3.4)*3.3);
		VERTEX.yz *= 1.0-0.72*smoothstep(0.42,1.0,age);
	} else if (part < 2.5) {
		// Crystal fragments break outward, then drop. Leave a crisp contact at age zero.
		float k = smoothstep(0.0,0.64,age);
		float t = age*motion;
		VERTEX *= mix(0.82,0.52+0.57*k,motion);
		VERTEX.x += t*t*(0.14+0.17*cycle);
		VERTEX.y -= t*t*(0.22+0.21*cycle);
		alpha *= 1.0-smoothstep(0.47+0.13*cycle,1.0,age);
	} else if (part < 3.5) {
		gain *= mix(1.0,1.55-age,motion);
		VERTEX *= 1.0-0.57*age*motion;
	} else if (part < 4.5) {
		// Hooks unfold from their roots without moving the damage ring.
		float curl = 0.4+0.66*smoothstep(0.0,0.24,age)-0.25*smoothstep(0.35,1.0,age);
		VERTEX.y *= mix(0.9,curl,motion);
		gain *= 1.0+0.24*motion*sin(cycle+age*7.0);
	} else if (part < 5.5) {
		float beat = age*7.0+cycle;
		float h = VERTEX.y;
		VERTEX.y *= 1.0+motion*(0.3*sin(beat)+0.21*sin(age*12.7+cycle*2.7));
		VERTEX.xz += vec2(-VERTEX.z,VERTEX.x)*motion*h*(0.16*sin(beat)+0.095);
		gain *= 1.0+0.23*sin(beat);
	} else if (part < 6.5) {
		// Each spark rises once before recycling in the body of the fire.
		float u = fract(age*(0.56+fract(cycle)*0.46)+cycle);
		VERTEX.y += u*(0.56+0.30*sin(11.0*cycle));
		VERTEX.xz += vec2(-VERTEX.z,VERTEX.x)*u*(0.025+fract(cycle)*0.10);
		alpha *= smoothstep(0.0,0.14,u)*(1.0-smoothstep(0.27,0.92,u))*motion;
	} else if (part < 7.5) {
		// Attach forks to the same distortion as their parent. Never move the foot.
		float h = VERTEX.y;
		float fork = sin(h*1.67+seed)*0.145+cos(h*2.77+seed)*0.068;
		float flicker = motion*0.057*sin(17.0*age+seed+3.1*h);
		VERTEX.x += (fork+flicker)*min(1.0,h*0.88);
		gain *= 1.0+0.27*cos(12.0*age+h*0.8)*motion;
	} else if (part < 8.5) {
		float arc = sin(cycle*3.0-age*2.75);
		gain *= 0.68+0.26*arc+1.3*pow(max(0.0,arc),14.0);
	} else if (part < 9.5) {
		gain *= 0.86+0.23*sin(age*6.4+cycle*5.0)+0.13*sin(age*9.3+cycle*11.0);
	} else {
		gain *= 0.89+0.22*cos(cycle*4.0-age*4.5);
	}
	light = vec4(pow(COLOR.rgb,vec3(2.2))*gain, COLOR.a*alpha);
}

void fragment() {
	float f = 1.0-abs(soft_edge);
	ALBEDO = light.rgb;
	ALPHA = light.a * f * f;
}
