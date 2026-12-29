shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
varying flat vec4 eruption;
varying vec3 p;

void vertex() {
	eruption = INSTANCE_CUSTOM;
	p = VERTEX;
	// Unfurl in uneven lobes rather than the regular arcs of the unit ball.
	float t = eruption.x;
	float ripple = sin(dot(p,vec3(7.7,2.4,4.71))+3.1*t);
	float flake = sin(dot(p,vec3(-12.4,5.86,7.1))-2.3*t);
	VERTEX *= 0.96 + (ripple * 0.076 + flake * 0.044) * eruption.z;
}

void fragment() {
	float t = eruption.x;
	float hot = eruption.y;
	float sharp = eruption.z;
	float shell = 1.0 - clamp(dot(VIEW,NORMAL),0.0,1.0);
	float a = atan(p.y + 0.0001, p.x) + 2.0 * p.z;
	vec2 cloud_at = p.xz * 0.75 + p.y * vec2(-0.74,0.89);
	float billow = texture(clouds, cloud_at * 1.35 - vec2(t * 0.49, 0.0)).r;
	float glow = texture(clouds, cloud_at * 0.87 + t * 1.4).g;
	float turbulent = 0.19 * billow + 0.04 * sin(a * 7.0 + t * 2.1 + 4.1 * glow);
	float edge = abs(shell - 0.69 - turbulent);
	float crown = exp2(-edge * 16.3) + exp2(-edge * 47.0) * 0.91;
	float edge2 = exp2(-abs(shell - 0.55 + turbulent) * 17.0);
	float gas = smoothstep(0.39,0.69,glow) * (0.27 + edge2);
	float pockets = texture(clouds,cloud_at * 2.7 + vec2(t * 0.91,2.1*billow)).r;
	float vein = max(0.0,sin(a * 7.0 + p.z * 8.0 + 4.31 * turbulent + 4.91*pockets));
	float vent = pow(vein, 4.1) * exp2(-abs(shell - 0.47) * 4.3);
	vent *= 0.36 + 0.64 * smoothstep(0.27,0.68,glow);
	float plume = (crown * (0.68 + billow) + gas + vent * sharp) * (1.0 - t);
	plume += exp2(-shell * 7.6) * exp2(-t * 6.7) * 1.92;
	plume *= 0.63 + 0.52 * smoothstep(0.23,0.62, pockets);
	vec3 fire = mix(vec3(0.57,0.086,1.29), vec3(1.94,0.73,0.081), hot);
	ALBEDO = fire * plume + vec3(1.21,0.78,1.53) * plume * plume * 0.28;
	ALPHA = eruption.w * (1.0 - smoothstep(0.83,1.0,shell));
}
