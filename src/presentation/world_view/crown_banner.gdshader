shader_type spatial;
render_mode cull_disabled;
uniform float wind = 1.0;
varying float facing;

void vertex() {
	float t = TIME*wind;
	float phase = MODEL_MATRIX[3].x * 0.63 + MODEL_MATRIX[3].z*0.27;
	float s = UV.y;
	float crease = UV.x * 17.0 + s*1.6 + sin(s*4.1-t*1.8+phase)*0.6;
	float billow = s*4.2 + UV.x*2.7 + phase - t * 1.75;
	VERTEX.x -= s*(0.16 + 0.16 * sin(billow)) + 0.065 * sin(crease) * smoothstep(0.0,0.3,s);
	VERTEX.z += s*s*0.27 * sin(billow+0.26);
	VERTEX.y += s*s*0.069 * cos(billow+UV.x*4.);
	NORMAL = normalize(vec3(-1.,0.19*cos(billow),-0.41*cos(crease)));
	facing = 0.76 + 0.19*sin(crease) + 0.05*sin(billow);
}

float edge(float d, float w) {
	float a = max(fwidth(d),0.002);
	return 1.0-smoothstep(w-a,w+a,abs(d));
}

void fragment() {
	vec2 p = abs((UV-vec2(0.5,0.438))*vec2(1.0,1.64));
	float d = abs(p.x-0.435);
	float seam = edge(d,0.015)+edge(p.x-0.392,0.005)+edge(UV.y-0.087,0.011);
	float star = max(p.x*1.19,p.y*0.75)+min(p.x*1.19,p.y*0.75)*2.7;
	float metal = edge(star-0.265,0.023)+edge(p.x*1.2+p.y-0.156,0.022);
	float thread = clamp(seam+metal,0.0,1.0);
	vec3 dye = mix(vec3(0.321,0.012,0.039),vec3(0.084,0.005,0.024),smoothstep(0.3,1.0,UV.y));
	vec3 gold = vec3(0.76,0.40,0.142);
	ALBEDO = mix(dye,gold,thread)*facing;
	EMISSION = ALBEDO*(0.29+0.10*thread);
	ROUGHNESS = 0.95-0.37*thread;
}
