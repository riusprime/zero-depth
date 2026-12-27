shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// One signed footprint. The authored edge is never warped. Texture, soot
// and the moving bevel all lie on the *inside* of the actual attack shape.
uniform vec4 hue : source_color;
uniform bool inlay;
uniform bool still;
uniform bool lean;
uniform float lock_glow = 1.0;
uniform vec2 altar;
uniform sampler2D grain_tex : filter_linear_mipmap, repeat_enable;

varying flat vec4 style;
varying flat vec4 state;
varying flat vec2 extent;
varying vec2 point;
varying vec2 stone;

// In linear scene colour. Index follows BossStrikeLooks.Pattern, then
// root, brass, silk, mine, caster rune and the ordinary hostile cut.
const vec3 INK[14] = vec3[14](
	vec3(1.0,0.28,0.066), vec3(1.0,0.54,0.14), vec3(0.61,0.91,0.074),
	vec3(1.0,0.64,0.27), vec3(1.0,0.31,0.032), vec3(1.0,0.17,0.013),
	vec3(0.72,0.14,1.0), vec3(0.52,0.84,0.76), vec3(0.86,0.63,0.08),
	vec3(1.0,0.56,0.125), vec3(1.0,0.17,0.22), vec3(1.0,0.35,0.045),
	vec3(1.0,0.205,0.14), vec3(1.0,0.24,0.058)
);

void vertex() {
	style = COLOR;
	state = INSTANCE_CUSTOM;
	extent = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[2].xyz));
	point = VERTEX.xz * extent;
	stone = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float groove(float d, float half_width, float aa) {
	return 1.0 - smoothstep(max(0.0,half_width-aa),half_width+aa,abs(d));
}

void fragment() {
	if (state.y != 0.0) {
		vec2 offset = stone * vec2(1.0,-1.0) - altar;
		float r2 = dot(offset,offset);
		if (r2 < state.x || (state.y > 0.0 && r2 >= state.y)) { discard; }
	}
	bool lane = style.r > 0.25 && style.r < 0.75;
	bool arc = style.r > 0.75;
	bool track = style.a > 0.25 && style.a < 0.75;
	bool locked = style.a > 0.75;
	int family = clamp(int(state.w + 0.5), 0, 13);
	float p = state.z;
	float t = still ? 0.0 : p;
	float edge;
	float travel;
	float along;
	float width;
	float axis;
	float run;
	float radius = extent.x;
	if (lane) {
		vec2 margin = extent - abs(point);
		edge = min(margin.x, margin.y);
		width = min(extent.x, extent.y);
		run = point.x + extent.x;
		axis = point.y;
		along = (margin.y < margin.x) ? point.x : point.y;
		travel = run / max(0.001,2.0 * extent.x);
	} else {
		float r = length(point);
		float inner = style.g * radius;
		float bearing = atan(point.y, point.x + 0.000001);
		float outside = radius - r;
		edge = inner > 0.0 ? min(outside,r-inner) : outside;
		width = (radius - inner) * (inner > 0.0 ? 0.5 : 1.0);
		run = r - inner;
		axis = bearing * radius;
		along = bearing * (outside <= run ? radius : max(inner,0.15));
		if (arc) {
			float side = (style.b * 3.14159265 - abs(bearing)) * r;
			if (side < edge) { along = run; }
			edge = min(edge,side);
		}
		travel = run / max(0.001,radius-inner);
	}
	float aa = clamp(0.64 * fwidth(edge),0.009,0.06);
	if (edge < 0.0) { discard; }

	// The dark groove carries the contour over snow or fire. The thin
	// unbroken wire keeps the same width on a large slam and a narrow rail.
	float scale = clamp(width * 2.45,0.48,1.0);
	float inset = edge / scale;
	float grain = lean ? 0.5 : texture(grain_tex,stone*0.36 + vec2(0.31,0.19)).r;
	float wide = lean ? 0.5 : texture(grain_tex,stone*0.175 + vec2(0.11,0.59)).r;
	float chip = 0.136*(grain-0.5) + 0.166*(wide-0.5);
	float wire = groove(inset - 0.039,0.039,aa/scale);
	// The perimeter stays continuous. The floor breaks up the *inner*
	// shadow and the wash behind it so the painted edges sit in the stone.
	inset = max(0.0,inset - chip*smoothstep(0.0,0.139,inset));
	float kerf = groove(inset - 0.106,0.068,aa/scale + 0.017);
	float halo = 1.0 - smoothstep(0.062,0.37+0.14*wide,inset);
	float wave = (!track && !locked) ? groove((travel-p)*2.0*width,0.055,aa+0.026) : 0.0;
	float lit = locked ? 1.0 : (1.0 - smoothstep(p - 0.085,p + 0.014,travel));
	float stroke = 0.0;
	float glint = 0.0;
	float ember = 0.0;
	if (!lean) {
		// Fractures are world anchored. Only the light along them moves.
		float fine = texture(grain_tex,stone*0.80 + grain*0.18).r;
		float hot = texture(grain_tex,vec2(along*0.36-t*1.42,run*0.33+grain*0.29)).r;
		float f = abs(fract(along * 0.78 + 0.5)-0.5);
		float pad = smoothstep(0.13,0.23,inset) * (1.0-smoothstep(0.34,0.56,inset));
		float flute = groove(inset - 0.174,0.015,aa) * smoothstep(0.09,0.22,f);
		float tooth = 1.0 - smoothstep(0.114,0.114+aa,abs(inset-0.18)*0.63 + f);
		float crack = groove((fine+grain*0.32)-0.595,0.035,0.025);
		float front = 1.0 - smoothstep(0.18,0.56,inset);
		float radial = lane ? axis : run;
		// A negative cut, then a short bevel. Avoid a second full circle.
		stroke = max(flute*0.55,tooth);
		ember = crack * hot * front;
		if (family == 0) { // crushed stone
			stroke = tooth * 0.73;
			ember = crack * smoothstep(0.34,0.71,hot) * (0.28 + 0.72 * front);
			glint = pad * smoothstep(0.54,0.84,grain) * 0.42;
		} else if (family == 1) { // a chisel pulled along the blade
			float slash = abs(fract(along*1.15 - inset*1.85+0.5)-0.5);
			stroke = max(flute,groove(slash,0.047,aa)*pad);
			glint = groove(inset-(0.27 + 0.21*grain),0.018,aa) * smoothstep(0.5,0.74,hot);
		} else if (family == 2) { // a wet stippled meniscus
			float foam = grain*0.64+fine*0.21+wide*0.15;
			stroke = groove(inset - (0.074+0.46*foam),0.027,aa+0.016) * front * (0.42+0.8*grain);
			glint = groove(foam-0.615,0.016,0.045) * smoothstep(0.42,0.63,hot);
			ember = smoothstep(0.63,0.8,foam) * 0.48;
		} else if (family == 3 || family == 9) { // glass facets or the brass gear's ticks
			float dash = abs(fract(2.34*along+0.5)-0.5);
			float pegs = groove(dash,0.061,aa) * (1.0-smoothstep(0.19,0.25,inset));
			stroke = max(stroke,pegs * (family == 9 ? 0.72 : 0.36));
			glint = groove(f+abs(inset-0.225)*0.91-0.14,0.024,aa) * front;
			ember *= 0.32;
		} else if (family == 4 || family == 11) { // bomb seat, recessed tangs
			float pin = abs(fract(along*0.61+0.5)-0.5);
			stroke = max(flute, (1.0-smoothstep(0.068,0.082,pin+inset*0.13))*front);
			ember *= 0.52;
		} else if (family == 5) { // a travelling liquid seam
			stroke = groove(inset-0.14-0.18*grain,0.04,aa)*front;
			ember = crack * hot;
		} else if (family == 6) { // a fork in torn violet glass
			float cut = abs(fract(along*0.8 - inset*0.45+0.5)-0.5);
			stroke = max(flute,groove(cut,0.03,aa)*pad);
			glint = groove(inset - (0.173+0.39*hot),0.022,aa)*front;
			ember = crack*smoothstep(0.42,0.78,hot);
		} else if (family == 7) { // water gathers against the outer lip
			float froth = abs(fract(radial*1.75-grain*0.42+t*1.4)-0.5);
			stroke = groove(froth,0.04,aa) * front;
			glint = groove(fine-0.65,0.026,0.02) * smoothstep(0.31,0.67,hot);
			ember *= 0.42;
		} else if (family == 8) { // hooked thorns
			stroke = (1.0-smoothstep(0.114,0.16,f+inset*0.37))*front;
			ember = max(ember,groove((abs(axis)+0.26*grain)-0.21,0.019,aa)*0.7);
		} else if (family == 10) { // two interwoven strands
			stroke = max(flute,groove(inset-0.187-0.054*sin(along*15.0),0.024,aa) * front);
			ember *= 0.3;
		} else if (family == 12) { // make room for the original casting sigil
			stroke = 0.0;
			ember = 0.0;
		}
	}

	// The family colour lives in the cut. Red is always the outer warning.
	vec3 tint = INK[family];
	float charge = track ? 0.10 : (locked ? 1.0 : p);
	float heat = 0.63 + 0.46 * grain + 0.32*wide;
	float fire = max(stroke, max(glint*0.8,ember*0.8));
	float interior = track ? 0.0 : lit;
	float shade = (0.49*kerf + halo*0.33) * (1.19-0.52*grain) + (inlay ? 0.028 : 0.14)*interior;
	vec3 key = mix(hue.rgb*1.05,vec3(1.75,0.56,0.16),charge);
	if (locked) { key = vec3(2.15,0.89,0.37); }
	if (track) { key = mix(hue.rgb * 0.54, tint*0.38,0.14); }
	vec3 bed = mix(vec3(0.018,0.006,0.012),tint*0.17,halo*(1.0-kerf));
	float facet = fire * (0.22+0.78*interior) * (0.39+0.76*wide);
	float line = max(wire*(inlay ? 0.75 : 1.0),wave*0.35);
	vec3 color = mix(bed, tint*(0.68+0.72*charge)*heat, facet);
	color += tint * halo * (1.0-kerf) * (0.11 + 0.24*charge) * heat;
	color = mix(color,key*heat,line);
	float alpha = clamp(max(wire*(inlay ? 0.64 : 0.97),shade + facet*0.73 + wave*0.34),0.0,1.0);
	if (!arc && style.b > 0.5) {
		// Hostile charge. The unbroken leading lip follows the exact collision
		// radius (or the Conduit's lane length). Only the wake can fracture.
		// Once tracking ends the whole footprint flashes at once. The
		// same pulse as the hard fallback keeps reduced motion steady.
		float behind = (locked ? 1.0 : p) * radius * (lane ? 2.0 : 1.0) - run;
		float cover = smoothstep(-aa,aa,behind);
		float lip = (1.0-smoothstep(0.038,0.072+aa,behind)) * cover;
		float cells = smoothstep(0.24,0.76,grain * 0.59 + wide * 0.41);
		float bevel = groove(behind-0.114-chip,0.053,aa+0.024) * cover;
		float tail = (1.0-smoothstep(0.09,0.74+chip,behind)) * cover;
		vec3 stain = mix(hue.rgb*0.58,tint*0.56,family == 6 ? 0.72 : 0.39);
		vec3 cut = mix(vec3(0.024,0.005,0.014),stain,0.16+0.71*cells);
		vec3 bright = mix(tint,vec3(2.33,1.05,0.49),0.28+0.23*charge);
		vec3 pool = mix(cut,tint*0.76,cells*tail*0.68);
		if (locked) { pool += tint * (0.062+0.17*cells) * lock_glow; }
		pool = mix(pool,vec3(0.035,0.009,0.015),bevel*0.73);
		color = mix(pool,color,max(halo,max(wire,facet)));
		color = mix(color,bright*heat,lip);
		float wash = cover*(0.109+0.164*cells) + tail*0.14 + bevel*0.38;
		if (locked) { wash += 0.049+0.085*lock_glow; }
		alpha = max(max(wire*0.78,alpha - wave*0.34),max(wash,lip*0.94));
	}
	ALBEDO = color;
	ALPHA = alpha * (track ? 0.8 : 1.0);
	if (state.w > 15.5) {
		// Soil rolling up against the original three burrow traces.
		float lip = 1.0-smoothstep(0.017,0.101,edge);
		ALBEDO = mix(vec3(0.026,0.011,0.003), vec3(0.94,0.47,0.08), grain*lip);
		ALPHA = (0.11+0.58*grain) * (1.0-smoothstep(0.61,1.0,1.0-travel));
	} else if (state.w > 13.5) {
		// The centre thread runs through small cut facets pointing away
		// from the caster. The plane itself is only the aim hairline.
		// Nothing extends to the sides of the actual projectile lane.
		float across = abs(axis)/max(0.001,width);
		float subpixel = clamp(aa/max(0.001,width),0.05,0.8);
		float lead = groove((travel-t)*2.0*extent.x,0.14,0.21) * (still ? 0.0 : 1.0);
		float spine = 1.0-smoothstep(0.10,0.58+0.36*subpixel,across);
		float shoulder = 1.0-smoothstep(0.40,0.98,across);
		float cut = abs(fract(run*1.03+0.16*across+0.5)-0.5);
		float bevel = 1.0-smoothstep(0.026,0.072+aa,cut);
		float lens = 1.0-smoothstep(0.12,0.23+aa,cut+across*0.19);
		bool fallen = state.w > 14.5;
		vec3 rim = fallen ? vec3(0.51,0.042,0.37) : vec3(0.74,0.044,0.068);
		vec3 glint = fallen ? vec3(1.86,0.78,1.35) : vec3(1.98,0.92,0.55);
		vec3 lacquer = mix(vec3(0.036,0.005,0.009),rim,0.87*shoulder+0.12*grain);
		float bright = locked ? (0.86+0.14*lock_glow) : (0.28+0.54*lit);
		float thread = max(spine,0.84*bevel+0.15*lens);
		ALBEDO = mix(lacquer, glint, thread*bright) + glint*shoulder*(0.46*lead+0.20*lens);
		ALPHA = track ? 0.33 : (locked ? 0.90 : 0.72);
	}
}
