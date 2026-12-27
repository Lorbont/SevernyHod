shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
uniform sampler2D tint_map : source_color, filter_linear_mipmap;
uniform sampler2D mask_map : filter_linear_mipmap;
uniform bool separate_mask;
uniform bool foliage;
uniform bool reeds;
uniform float wind = 1.0;
uniform float height;
uniform float bend;

varying vec3 climate;
void vertex() {
 climate=INSTANCE_CUSTOM.yzw;
 float weight=clamp(VERTEX.y/height,0.,1.);
 float phase=INSTANCE_CUSTOM.x;
 float pulse=sin(TIME*1.6-phase)+0.4*sin(TIME*3.1-phase*1.7);
 float wave=(0.56+0.44*sin(TIME*.71-phase*.32))*(.66+.48*pulse);
 float ripple=sin(4.2*TIME+VERTEX.y*2.+VERTEX.z+phase);
 vec2 dir=vec2(0.91,0.41);
 vec2 local=vec2(dot(normalize(MODEL_MATRIX[0].xz),dir),dot(normalize(MODEL_MATRIX[2].xz),dir));
 VERTEX.xz+=local*wind*height*bend*weight*(wave*weight+(foliage?.115:0.)*ripple);
}
void fragment(){
 vec4 tex=reeds?COLOR:texture(tint_map,UV);
 if(foliage && (separate_mask?texture(mask_map,UV).r:tex.a)<.31) discard;
 if(!FRONT_FACING) NORMAL=-NORMAL;
 ALBEDO=tex.rgb*(foliage?vec3(.72,.79,.69):vec3(.85));
 if(foliage && climate.z>.55) discard;
 if(foliage) {
  ALBEDO=mix(ALBEDO,vec3(.86,.59,.22)*dot(tex.rgb,vec3(.38)),climate.y);
  ALBEDO=mix(ALBEDO,vec3(.65,.75,.86),climate.x*smoothstep(.15,.83,tex.g+.23));
 }
 ALBEDO=mix(ALBEDO,ALBEDO*.08,climate.z);
 ROUGHNESS=.95;
}