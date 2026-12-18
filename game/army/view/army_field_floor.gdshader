shader_type canvas_item;
render_mode unshaded;

// Brush samples from the empty courtyard (650 x 365 reference coordinates).
// Register the washes in world space, independently of the camera and aspect.
uniform sampler2D pigment : source_color, filter_linear;
uniform vec2 bounds;
uniform vec2 pad;
uniform vec2 gate;
uniform vec2 camp;
uniform vec2 spur;
uniform bool interior = false;
uniform float west;

vec2 hash2(vec2 p) {
	vec3 a = fract(p.xyx * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.xx+a.yz)*a.zy);
}

float wash(vec2 pt) {
	vec2 p = floor(pt);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(pt));
	return mix(mix(hash2(p).x,hash2(p+vec2(1,0)).x,f.x),
		mix(hash2(p+vec2(0,1)).x,hash2(p+1.).x,f.x),f.y);
}

// Crossfade overlapping brush swatches. Every sample uses forward UVs.
// Vary origin and size to avoid a visible tiling or reflection axis.
vec3 brush(sampler2D src, vec2 p, vec2 origin, vec2 extent) {
	vec2 coord = p / extent;
	vec2 cell = floor(coord);
	vec2 f = fract(coord);
	vec2 mixval = smoothstep(vec2(.56),vec2(1.),f);
	vec3 color = vec3(0.);
	for (int j=0; j<2; j++) {
		for (int i=0; i<2; i++) {
			vec2 corner = vec2(float(i),float(j));
			vec2 w = mix(1.-mixval,mixval,corner);
			// Outside an overlap the second swatch has exactly zero weight.
			if (w.x == 0. || w.y == 0.) {
				continue;
			}
			vec2 region = (f-corner+.44)*.56+hash2(cell+corner)*.18;
			vec2 sample_at = (origin+region*extent)/vec2(650.,365.);
			color += textureLod(src,sample_at,0.).rgb*w.x*w.y;
		}
	}
	return color;
}

float track(vec2 p, vec2 start, vec2 end, float width) {
	vec2 axis = end-start;
	float t = clamp(dot(p-start,axis)/max(1.,dot(axis,axis)),0.,1.);
	return length(p-start-axis*t)/width;
}

void fragment() {
	vec2 p = UV*(bounds+pad+vec2(270.,300.))-pad;
	vec2 g = p * vec2(1.,.78);
	float cloud = wash(g*.0038);
	float rough = wash(g*.014);
	float broken = wash(g*.051);
	float spray = wash(g*.21);
	float grain = cloud*.44 + rough*.29 + broken*.18 + spray*.09;
	vec2 stroke = p * vec2(1.14,.82) + vec2(13.*rough+4.*spray, 9.*broken+2.*spray);
	vec2 bend = vec2(0.,42.*sin(p.x*.0067)*sin(p.x*.002));
	float way = min(track(p+bend,gate,camp,113.), track(p-bend,gate+vec2(195.,0.),spur,80.)+.18);
	way = min(way,track(p-bend,spur,camp-vec2(220.,0.),75.)+.19);
	if (interior && p.x<gate.x) {
		// Parallel patrol street with two branches at the actual camp doors.
		vec2 lane = p + vec2(7.*sin(p.y*.014),4.*sin(p.x*.024));
		way = min(way, abs(lane.x+46.)/61.);
		way = min(way, track(lane,vec2(-733.,557.),vec2(-46.,557.),49.));
		way = min(way, track(lane,vec2(-733.,759.),vec2(-46.,759.),49.));
		way = min(way, abs(lane.x+733.)/47.);
		way = min(way, track(lane,vec2(-733.,265.),vec2(-46.,265.),62.));
		way = min(way, track(lane,vec2(-733.,1025.),vec2(-46.,1025.),62.));
	}
	float worn = 1.-smoothstep(.28,1.34,way+(grain-.5)*3.2);
	float edge = min(min(bounds.y-p.y,p.y),min(camp.x-p.x,p.x-(interior ? west : gate.x)));
	float shades = smoothstep(-50.,190.,edge+110.*(grain-.5));
	vec3 earth = brush(pigment,stroke*.92,vec2(168.,265.),vec2(244.,32.));
	vec3 moss = brush(pigment,stroke*1.17,vec2(174.,189.),vec2(217.,31.));
	vec3 heath = brush(pigment,stroke*.89,vec2(137.,316.),vec2(198.,42.));
	vec3 floor_color = mix(heath*vec3(.88,.93,1.04),moss*vec3(.70,.78,.86),
		smoothstep(.31,.79,grain+.2*shades-.16));
	floor_color = mix(floor_color, earth*vec3(.89,.89,.96),clamp(.05+worn*.83+.15*rough,0.,1.));
	// Dry paper and stippling at the scale of the character brush.
	vec2 paper_uv = fract((p*vec2(1.4,.94)+3.*rough)/vec2(433.,97.));
	float paper = textureLod(pigment, (paper_uv*vec2(184.,40.)+vec2(158.,322.))/vec2(650.,365.),0.).g;
	float light = .84+(grain-.5)*.81+.13*shades+.57*(paper-.25)+.12*(hash2(floor(p*1.6)).x-.5);
	vec3 color = mix(floor_color*light, vec3(.085,.132,.19),.26*(1.-shades));
	color *= .48 + .52*smoothstep(-65., 8., edge+32.*(broken-.5));
	color = mix(color,vec3(.072,.112,.178),.62*smoothstep(22.,260.,-edge));
	COLOR = vec4(color,1.);
}
