shader_type canvas_item;
uniform float atlas_size;
void fragment(){
	// Apply the print treatment only to equipment viewport textures.
	vec2 dim=round(1.0/TEXTURE_PIXEL_SIZE);
	if(dim==vec2(568.,904.) || dim==vec2(380.,310.) || dim==vec2(1350.,750.) || dim==vec2(atlas_size)){
		float l=dot(COLOR.rgb,vec3(.299,.587,.114));
		float grain=fract(sin(dot(floor(FRAGCOORD.xy),vec2(12.9898,78.233)))*43758.5453);
		vec3 sepia=vec3(.092,.066,.059)+vec3(.94,.865,.77)*(l+.055*(grain-.5));
		float edge=abs(dFdx(l))+abs(dFdy(l));
		COLOR.rgb=mix(COLOR.rgb,sepia,.86)*(1.-min(.42,edge*.65));
	}
}
