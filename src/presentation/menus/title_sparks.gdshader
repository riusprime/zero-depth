shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float phase;
float seed(float id) {
	return fract(sin(id*112.23 + 31.7) * 15734.23);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float u = seed(id+7.0);
	float v = seed(id+19.5);
	float w = seed(id+82.0);
	float age = fract(seed(id+134.0)+phase*(0.14+0.21*w));
	float strength = smoothstep(0.0,0.22,age)*(1.0-smoothstep(0.52,1.0,age));
	vec2 pos;
	vec2 extent;
	vec3 tint;
	if (id < 51.0) {
		// Rising fragments converge on the beam, leaving the sky empty.
		float theta = 6.283*u + phase*(1.1+v);
		float radius = (20.0+110.0*w)*(1.0-age);
		pos = vec2(1487.5+cos(theta)*radius,531.0-251.0*age-117.0*v*age+sin(theta)*radius*0.18);
		extent = vec2(3.2,9.0)*(0.52+v);
		tint = vec3(1.0,0.14+0.30*u,0.12);
	} else if (id < 74.0) {
		float right = step(0.5,w);
		pos = mix(vec2(929.0,815.0),vec2(1544.0,901.0),right);
		pos += vec2((u-0.5)*(52.0+66.0*age),-age*(72.0+75.0*v));
		extent = vec2(3.6,7.8)*(0.35+v);
		tint = vec3(1.0,0.12,0.19);
	} else {
		// Only the blade emits cold light.
		pos = mix(vec2(1270.0,844.0),vec2(1373.0,767.0),u);
		pos += vec2(sin(phase*1.6+id)*12.0+23.0*age,-age*(44.0+59.0*v));
		extent = vec2(3.2,5.4)*(0.56+w);
		tint = vec3(0.15,0.67,1.0);
	}
	VERTEX = pos+(UV-0.5)*extent*2.0;
	COLOR = vec4(tint*strength*(0.38+0.57*v),1.0);
}

void fragment() {
	vec2 d = abs(UV*2.0-1.0);
	float shard = 1.0-smoothstep(0.12,0.42,d.x+d.y);
	float glow = max(0.0,1.0-dot(d,d));
	COLOR = vec4(COLOR.rgb,shard+glow*glow*0.13);
}
