shader_type canvas_item;
render_mode unshaded;

// The plate occupies a 1920 by 1080 reference frame. Only the crest follows the UI.
uniform vec2 canvas_size = vec2(1920.0,1080.0);
uniform vec2 art_origin = vec2(0.0);
uniform vec2 crest = vec2(324.0,338.0);
uniform float zoom = 1.0;
uniform float phase = 0.0;
uniform float blade_focus = 0.0;

float bell(float x) {
	return 1.0/(1.0+x*x);
}
float lamp(vec2 p, vec2 extent) {
	vec2 x = p/extent;
	return exp(-dot(x,x));
}

// Each gem has a clear margin of black. Keep its silhouette rigid as it drifts.
vec2 shard(vec2 p, vec2 center, vec2 half_size, float time) {
	vec2 d = p-center;
	if (abs(d.x) < half_size.x && abs(d.y) < half_size.y) {
		float angle = 0.043*sin(0.86*time);
		d -= vec2(3.0*cos(time*0.56),8.5*sin(time));
		return center+mat2(vec2(cos(angle),-sin(angle)),vec2(sin(angle),cos(angle)))*d;
	}
	return p;
}
vec2 crystals(vec2 p, float t) {
	if (p.x < 1235.0) {
		p = shard(p,vec2(1109.0,502.0),vec2(30.0,63.0),t*1.03+0.2);
		p = shard(p,vec2(1182.0,322.0),vec2(28.0,65.0),t*1.26+2.7);
	} else if (p.y < 270.0) {
		p = shard(p,vec2(1299.0,178.0),vec2(38.0,78.0),t*1.06);
		p = shard(p,vec2(1681.0,207.0),vec2(28.0,60.0),t*1.12+3.4);
	} else {
		p = shard(p,vec2(1758.0,361.0),vec2(29.0,54.0),t*1.31+1.6);
	}
	return p;
}
vec3 gate(vec2 p, vec3 base, float t) {
	float x = p.x-1487.5;
	float beat = 0.5+0.5*sin(t*2.15);
	// The light travels up the shaft and catches first the keystone, then its bevel.
	float wave = pow(max(0.0,cos(p.y*0.026+t*4.25)),6.0);
	float shaft = (1.0-smoothstep(530.0,541.0,p.y))*bell(x/13.0);
	float aperture = lamp(p-vec2(1487.0,420.0),vec2(127.0,168.0));
	vec2 gem = p-vec2(1487.0,189.0);
	float flash = lamp(gem,vec2(43.0,26.0))*pow(beat,3.0);
	float axis = lamp(gem,vec2(70.0,2.1))+lamp(gem,vec2(1.7,40.0));
	float rock = smoothstep(0.06,0.42,base.r);
	float stairs = lamp(p-vec2(1487.0,573.0),vec2(165.0,48.0));
	float step_light = pow(max(0.0,cos(p.y*0.116-t*2.15)),3.0);
	vec3 warm = vec3(1.0,0.078,0.022);
	base += warm*(shaft*(0.058+0.14*wave)+aperture*(0.028+0.042*beat));
	base += flash*vec3(0.56,0.18,0.07)*(0.48+axis);
	base += vec3(0.56,0.088,0.042)*stairs*rock*(0.17+0.42*step_light);
	float path = lamp(p-vec2(1448.0,670.0),vec2(266.0,92.0));
	float ember = pow(max(cos(p.x*0.013-p.y*0.021+1.31*t),0.0),4.0);
	base += warm*path*rock*ember*0.13;
	return base;
}
vec3 sword(vec2 p, vec3 base, float t) {
	vec2 hilt = vec2(1271.0,844.0);
	vec2 edge = vec2(102.0,-77.0);
	float u = clamp(dot(p-hilt,edge)/dot(edge,edge),0.0,1.0);
	vec2 d = p-(hilt+u*edge);
	float f = smoothstep(0.12,0.66,base.b-base.r);
	float breath = 0.5+0.5*cos(2.15*t+1.04);
	float sweep = bell((u+0.45-fract(t*0.36)*2.1)*12.0);
	float halo = lamp(d,vec2(32.0));
	vec2 tip = p-hilt-edge;
	float glint = lamp(tip,vec2(2.0,23.0))+lamp(tip,vec2(22.0,1.6));
	float steel = halo*(0.036+breath*0.052+sweep*0.076+blade_focus*0.16);
	vec2 floor_light = p-vec2(1330.0,916.0);
	float pool = lamp(floor_light,vec2(105.0,33.0))*(0.036*breath+0.15*blade_focus);
	return base+vec3(0.08,0.61,1.0)*(steel+pool+f*0.06*breath)
		+vec3(0.32,0.83,1.0)*glint*(0.13*breath+0.61*blade_focus);
}

void fragment() {
	vec2 screen = UV*canvas_size;
	vec2 p = (screen-art_origin)/zoom;
	vec2 art = crystals(p,phase);
	vec3 base = texture(TEXTURE,clamp(art/vec2(1920.0,1080.0),vec2(0.0),vec2(1.0))).rgb;
	if (p.x>730.0) {
		if (p.y<800.0) base = gate(p,base,phase);
		if (p.y>700.0) base = sword(p,base,phase);
		// Floor and gems end at the edge of the picture. The shaft continues above it.
		base *= 1.0-smoothstep(1916.0,1920.0,p.x);
		if (art_origin.y>0.0) base *= 1.0-smoothstep(1010.0,1080.0,p.y);
	}
	// A fine line meets the logo. Leave the space behind the menu true black.
	vec2 l = screen-crest;
	float crest_ray = bell(l.x/1.26)*(1.0-smoothstep(-98.0,31.0,l.y));
	base += vec3(0.015,0.19,0.53)*crest_ray*(0.73+0.24*cos(phase*1.31));
	base += vec3(0.025,0.123,0.27)*lamp(l,vec2(75.0,62.0));
	COLOR = vec4(base,1.0);
}
