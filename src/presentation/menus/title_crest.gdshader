shader_type canvas_item;
render_mode unshaded;
uniform float phase;
uniform float focus;

void fragment() {
	vec4 art = texture(TEXTURE,UV);
	vec2 d = (UV-vec2(0.5,0.515))*vec2(1.9,1.0);
	float beat = 0.5 + 0.5*sin(phase*2.35);
	float jewel = smoothstep(0.10,0.55,art.b-art.r);
	float sweep = fract(phase/8.5+0.12)*3.2;
	float x = (UV.x+0.14*UV.y+0.30-sweep)*14.0;
	float gleam = exp(-x*x);
	float shine = gleam*smoothstep(0.22,0.91,art.r);
	art.rgb += vec3(0.49,0.66,0.81)*shine;
	art.rgb += vec3(0.13,0.49,0.96)*jewel*(0.39*beat+0.66*focus-0.09);
	float flare = 1.0/(1.0+1800.0*dot(d,d));
	art.rgb += vec3(0.63,0.84,1.0)*flare*(0.24+beat+focus);
	COLOR=art;
}
