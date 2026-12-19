shader_type canvas_item;
varying vec4 tint;
void vertex(){ tint = COLOR; }
void fragment(){
	vec4 ink = texture(TEXTURE,UV);
	float edge = 0.0;
	for(int i=0;i<12;i++){
		float a = float(i)*0.523599;
		edge=max(edge,texture(TEXTURE,UV+vec2(cos(a),sin(a))*0.009).a);
	}
	float grain=fract(sin(dot(floor(UV*420.0),vec2(12.9898,78.233)))*43758.5453);
	vec3 paper=mix(vec3(1.,.92,.76),ink.rgb,ink.a);
	COLOR=vec4(paper*(.975+.05*grain),max(ink.a,edge))*tint;
}
