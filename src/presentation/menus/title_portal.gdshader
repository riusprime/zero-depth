shader_type canvas_item;
render_mode unshaded;

// Positions in the original 1920 x 1080 painting. The menu column is screen fixed.
uniform vec2 canvas_size = vec2(1920.0,1080.0);
uniform vec2 art_origin = vec2(0.0);
uniform vec2 crest = vec2(324.0,338.0);
uniform float zoom = 1.0;
uniform float phase = 0.0;
uniform float focus = 0.0;
uniform sampler2D clouds : repeat_enable, filter_linear;

float bell(float x) {
	return 1.0 / (1.0 + x*x);
}

// Each of the six detached stones has black clearance around it. Move the
// rigid piece inside that clearance, keeping the masonry behind it still.
vec2 stone(vec2 p, vec2 pivot, vec2 extent, float cycle, float lift) {
	vec2 d = p - pivot;
	if (abs(d.x) < extent.x && abs(d.y) < extent.y) {
		float a = 0.052*sin(cycle*0.73);
		d -= vec2(2.6*cos(cycle*0.65),lift*sin(cycle));
		return pivot + mat2(vec2(cos(a),-sin(a)),vec2(sin(a),cos(a))) * d;
	}
	return p;
}

vec2 levitate(vec2 p, float t) {
	if (p.y < 294.0) {
		p = stone(p,vec2(1309.0,212.0),vec2(41.0,81.0),t*1.19,10.5);
		p = stone(p,vec2(1667.0,208.0),vec2(44.0,86.0),t*0.96+2.3,9.0);
	} else if (p.y < 465.0) {
		p = stone(p,vec2(1227.0,362.0),vec2(36.0,76.0),t*1.34+1.6,11.0);
		p = stone(p,vec2(1750.0,370.0),vec2(41.0,89.0),t*1.1+3.7,9.0);
	} else {
		p = stone(p,vec2(1127.0,540.0),vec2(34.0,74.0),t*0.97+3.7,10.0);
		p = stone(p,vec2(1826.0,514.0),vec2(26.0,54.0),t*1.42+1.0,11.0);
	}
	return p;
}

// Cool light at the crest falls off into the red cloud bank beyond the ruins.
vec3 air(vec2 p, vec2 screen, float t) {
	vec2 uv = p*vec2(0.00072,0.0014);
	uv.y += uv.x*0.63;
	float n = texture(clouds,uv + vec2(t*-0.009,t*0.012)).r;
	float fine = texture(clouds,uv*2.7 + vec2(t*0.008,t*0.023+n*0.16)).r;
	float vapor = (n*n + 0.68*fine*n);
	vec2 d = (p-vec2(1486.0,408.0))/vec2(490.0,360.0);
	vec2 band = (p-vec2(976.0,623.0))/vec2(630.0,300.0);
	band.y += band.x*0.76;
	float distance_glow = exp(-dot(d,d)*0.82);
	float tide = exp(-dot(band,band));
	vec2 l = screen-crest;
	float cold = exp(-length(l)/290.0);
	vec3 sky = vec3(0.013,0.017,0.038) + vec3(0.011,0.017,0.042)*n;
	sky += vec3(0.20,0.025,0.048)*distance_glow*(0.38+vapor*0.84);
	sky += vec3(0.06,0.048,0.125)*tide*(0.30+vapor*0.91);
	sky += vec3(0.03,0.095,0.22)*cold*(0.54+vapor*0.61+focus*0.30);
	// A needle of light extends from the blue sigil. Leave the rows dark.
	// A single blue ripple rolls out beneath the crest as focus changes.
	float ring = bell((length(l)-85.0-(1.0-focus)*132.0)/3.2);
	sky += vec3(0.06,0.24,0.46)*ring*focus*(1.0-focus)*1.8;
	float pillar = bell(l.x/2.0) + 0.46*bell(l.x/18.0);
	sky += vec3(0.085,0.28,0.56)*pillar*cold*(1.0-smoothstep(72.0,175.0,l.y));
	sky += vec3(0.08,0.24,0.50)*bell(l.y/2.0)*cold*cold;
	return sky;
}

vec3 gate(vec2 p, vec3 base, float t, float vapor) {
	vec2 d = p - vec2(1486.0,410.0);
	float r = length(d);
	float sweep = fract(t/6.4+0.12);
	float wave = bell((p.y-639.0+sweep*820.0)/63.0) * smoothstep(0.0,0.11,sweep) * (1.0-smoothstep(0.86,1.0,sweep));
	float beat = 0.5+0.5*sin(t*2.45 + 0.65*sin(t*3.1));
	float fire = smoothstep(0.04,0.43,base.r-base.g);
	vec3 red = vec3(1.0,0.085,0.048);
	vec3 glow = vec3(1.0,0.40,0.22);
	// Travelling illumination over the original cracks and crystal facets.
	float flicker = 0.5+0.5*sin(t*4.8 + p.x*0.045 + vapor*4.5);
	vec3 lit = base * (1.0 + fire*(0.10*beat + 0.29*flicker - 0.20));
	lit += red * fire * (0.18*flicker*flicker + 0.09*wave);
	if (p.y < 588.0 && abs(d.x) < 280.0) {
		float column = 1.0-smoothstep(538.0,573.0,p.y);
		float a = atan(d.y,d.x+0.0001);
		float ribbon = sin(4.0*a + t*1.18 + sin(a*3.0 - t*0.91));
		float edge = 191.0+4.0*ribbon;
		float arc = 0.5+0.5*cos(3.0*a-t*0.83);
		float halo = bell((r-edge)/1.07) * arc*arc;
		halo += 0.42*bell((r-edge-9.0)/0.82)*max(0.0,ribbon);
		float behind = 1.0-smoothstep(503.0,557.0,p.y);
		lit += vec3(1.0,0.26,0.16)*behind*(halo*0.67+bell((r-137.0)/5.5)*arc*0.33);
		float charge = 0.35 + 0.34*beat + wave;
		float inner = 1.0-smoothstep(96.0,147.0,r);
		float ray = max(0.0,sin(d.x*0.109 + t*0.6 + vapor*3.0));
		lit += red*(0.042+0.13*vapor)*inner*ray*ray*charge;
		float swirl = 8.0+8.0*sin(p.y*0.022+t*2.2);
		float strand = d.x+swirl*sin(p.y*0.04+t*3.4);
		lit += column*charge*(red*bell(d.x/25.0)*0.25 + glow*bell(strand/1.6)*0.54);
		lit += glow*bell(d.x/3.2)*column*wave;
		lit += vec3(1.0,0.54,0.44)*bell((p.y-258.0)/1.8)*bell(d.x/52.0)*(0.26+wave)*(1.0-smoothstep(178.0,268.0,abs(d.x)));
		lit += glow*bell((p.y-539.0)/5.0)*bell(d.x/69.0)*(0.31+wave);
	}
	return lit;
}

// The blade's travelling highlight also catches the eye and the stones at the hero's feet.
vec3 blade(vec2 p, vec3 base, float t) {
	vec2 axis = vec2(0.76,-0.65);
	vec2 d = p-vec2(1293.0,857.0);
	float u = dot(d,axis);
	float v = dot(d,vec2(-axis.y,axis.x));
	float flash = bell((u+64.0-fract(t*0.29+0.18)*275.0)/14.0);
	float edge = bell(v/7.0)*smoothstep(-2.0,10.0,u)*(1.0-smoothstep(110.0,124.0,u));
	float blue = smoothstep(0.15,0.78,base.b-base.r);
	float energy = 0.5+0.5*sin(t*2.3);
	vec3 ice = vec3(0.15,0.65,1.0);
	base += ice*blue*(energy*0.25+focus*0.52-0.085);
	base += vec3(0.75,0.97,1.0)*edge*flash;
	base += ice*bell(v/28.0)*bell((u-54.0)/53.0)*(0.076+flash*0.42+focus*0.42);
	return base;
}

void fragment() {
	vec2 screen = UV*canvas_size;
	vec2 p = (screen-art_origin)/zoom;
	float t = phase;
	vec2 sample_at = p;
	if (p.x > 1080.0 && p.y < 620.0) {
		sample_at = levitate(p,t);
	}
	vec3 base = texture(TEXTURE,clamp(sample_at/vec2(1920.0,1080.0),vec2(0.0),vec2(1.0))).rgb;
	float crop = smoothstep(-1.0,0.0,p.y)*(1.0-smoothstep(1079.0,1080.0,p.y));
	crop *= 1.0-smoothstep(1919.0,1920.0,p.x);
	if (art_origin.y > 0.0) {
		crop *= smoothstep(0.0,60.0,p.y)*(1.0-smoothstep(980.0,1080.0,p.y));
	}
	float sky = (1.0-smoothstep(0.003,0.095,max(max(base.r,base.g),base.b)*crop));
	// Keep the smoke behind the beam continuous with the sky above the arch.
	sky = max(sky, (1.0-smoothstep(78.0,126.0,abs(p.x-1486.0))) * (1.0-smoothstep(146.0,230.0,p.y)));
	vec3 atmosphere = air(p,screen,t);
	if (p.x > 755.0 && p.x < 1905.0) {
		float vapor = texture(clouds,p*vec2(0.003,0.0018)+vec2(0.0,t*0.081)).r;
		base = gate(p,base,t,vapor);
		if (p.y > 665.0) {
			base = blade(p,base,t);
		}
	}
	COLOR = vec4(base*crop + atmosphere*(0.07+0.93*sky),1.0);
}
