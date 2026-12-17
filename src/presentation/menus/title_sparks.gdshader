shader_type canvas_item;
render_mode unshaded, blend_add;

uniform float phase;

float seed(float id) {
	return fract(sin(id*112.23 + 31.7) * 15734.23);
}

void vertex() {
	float id = float(INSTANCE_ID);
	float a = seed(id+3.0);
	float b = seed(id+30.3);
	float c = seed(id+62.7);
	float e = seed(id+101.1);
	float t = phase;
	float age = fract(e + t*(0.098 + 0.17*c));
	float life = smoothstep(0.0,0.16,age)*(1.0-smoothstep(0.56,1.0,age));
	vec2 pos;
	vec2 size;
	vec3 tint;
	if (id < 250.0) {
		// Distant cold pinpricks. Drift is slower at greater depth.
		pos = vec2(20.0 + a*2050.0, b*1170.0-50.0);
		pos += vec2(13.0*sin(t*0.17+b*23.0),9.0*sin(t*0.24+a*19.0))*c;
		float fade = 1.0-smoothstep(440.0,750.0,pos.y)*smoothstep(1020.0,1280.0,pos.x);
		fade *= smoothstep(368.0,870.0,pos.x) + 0.18*(1.0-smoothstep(250.0,520.0,pos.x));
		size = vec2(2.4+5.9*c*c);
		tint = mix(vec3(0.35,0.6,1.0),vec3(1.0,0.7,0.61),a);
		tint *= (0.13+0.84*pow(e,3.0))*(0.63+0.37*sin(t*(0.42+c)+a*81.0))*fade;
	} else if (id < 450.0) {
		// Three sources of sparks at different distances from the viewer.
		float close = step(395.0,id);
		pos = mix(vec2(1180.0+604.0*a,548.0+68.0*b),vec2(849.0+807.0*a,951.0+65.0*b),close);
		float height = (109.0+327.0*c)*(1.0+0.2*close);
		pos.y -= age*height;
		pos.x += (b-0.5)*103.0*age + sin(t*1.6+a*58.0+age*2.1)*12.0;
		size = vec2(3.0+6.0*b,5.0+9.0*b)*(1.0+0.48*close);
		tint = mix(vec3(1.0,0.09,0.04),vec3(1.0,0.62,0.27),c*c);
		tint *= life*(0.39+b)*(0.82+0.18*sin(t*6.1+id));
	} else if (id < 524.0) {
		// Stream spiralling into the pillar.
		float turn = a*6.28+t*1.7;
		pos = vec2(1486.0 + (21.0+100.0*b)*cos(turn)*(1.0-age),548.0-age*(254.0+320.0*c));
		size = vec2(4.0+4.0*b,7.0+16.0*c);
		tint = vec3(1.0,0.42,0.30)*life*(0.4+b*1.2);
	} else {
		// Blue motes drift from the sword in the opposite direction.
		pos = mix(vec2(1293.0,856.0),vec2(1382.0,782.0),a);
		pos += vec2(54.0*age + 12.0*sin(t*1.5+id),-age*(28.0+b*102.0));
		size = vec2(4.0+7.0*c);
		tint = vec3(0.3,0.72,1.0)*life*(0.4+b);
	}
	VERTEX = pos + (UV-0.5)*size*2.0;
	COLOR = vec4(tint,1.0);
}

void fragment() {
	vec2 d = UV*2.0-1.0;
	float r2 = dot(d,d);
	float k = max(0.0,1.0-r2);
	float spot = k*k*(0.13+0.90/(1.0+r2*56.0));
	COLOR = vec4(COLOR.rgb,spot);
}
