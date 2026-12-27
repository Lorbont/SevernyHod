shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D ripples : repeat_enable,filter_linear_mipmap;
uniform float water_level;
uniform float datum;
varying float depth;
void vertex(){
 depth=water_level-VERTEX.y;
 VERTEX.y=datum;
 NORMAL=vec3(0.,1.,0.);
}
void fragment(){
 if(depth<=0.) discard;
 vec2 p=UV*128.;
 float stream=UV2.x;
 float time=TIME*(.27+.89*stream);
 vec2 flow=vec2(time,.18*time);
 float ripple=texture(ripples,(p-flow)*vec2(.0625,.25)).r;
 float wave=texture(ripples,(p.yx+flow.yx)*vec2(.125,.03125)).g;
 float rough=(ripple+wave-.25);
 float fresnel=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 float distance_mix=smoothstep(.04,1.,depth);
 vec3 tint=mix(vec3(.12,.27,.25),vec3(.022,.095,.123),distance_mix);
 tint=mix(tint,vec3(.09,.145,.075),COLOR.g);
 tint=mix(tint,vec3(.095,.074,.061),COLOR.a);
 tint=mix(tint,vec3(.095,.24,.31),COLOR.r);
 vec3 sky=mix(vec3(.53,.67,.73),vec3(.42,.49,.35),COLOR.g);
 float edge=1.-smoothstep(.0,.105+rough*.09,depth);
 vec3 water=mix(tint,sky,clamp(fresnel*.87+rough*.32,.0,.94));
 water+=vec3(.5,.57,.51)*(edge*.27+smoothstep(.27,.58,rough)*(.3+stream*.43));
 ALBEDO=water;
 ALPHA=mix(.44,.94,smoothstep(.0,.51,depth))+.05*fresnel;
}