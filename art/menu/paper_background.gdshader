shader_type canvas_item;
uniform sampler2D fibers : repeat_enable, filter_linear;
uniform float strength : hint_range(0.0,0.2) = 0.075;
varying vec4 tint;
void vertex(){ tint=COLOR; }
void fragment(){
	vec4 ink=texture(TEXTURE,UV);
	vec3 paper=texture(fibers,UV/TEXTURE_PIXEL_SIZE/155.0).rgb;
	float grain=(paper.r-.5)*.8+(paper.g-.5)*.2;
	COLOR=vec4(ink.rgb*(1.0+grain*strength),ink.a)*tint;
}
