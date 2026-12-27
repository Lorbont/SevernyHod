shader_type spatial;
uniform sampler2D soil : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D meadow : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D rock : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying float incline;
varying float bank;
uniform float water_level;
void vertex(){ incline=1.-NORMAL.y; bank=1.-smoothstep(.0,.52,VERTEX.y-water_level); }
void fragment(){
 vec2 p=UV*128.;
 float patch=smoothstep(-.8,1.1,sin(p.x*.09817477+sin(p.y*.147262))+cos(p.y*.09817477)+.5*sin((p.x+p.y)*.3436117));
 vec3 a=texture(soil,p*.15625).rgb;
 vec3 b=texture(meadow,p*.125).rgb;
 vec3 base=mix(a,b,patch);
 float grain=dot(base,vec3(.3,.55,.15));
 vec3 land=mix(base,base*vec3(.52,.84,.64),UV2.y);
 vec3 stone=texture(rock,p*.078125).rgb;
 float exposed=smoothstep(.02,.135,incline+.055*UV2.x+grain*.08);
 land=mix(land,stone*vec3(.68,.75,.81),UV2.x*(.29+.71*exposed));
 land=mix(land,vec3(.42,.55,.26)*(grain+.035),COLOR.g);
 land=mix(land,vec3(1.,.72,.29)*(grain+.085),COLOR.b);
 land=mix(land,vec3(.28,.25,.24)*(grain+.035),COLOR.a);
 land=mix(land,vec3(.64,.68,.71)*(.64+.46*grain),COLOR.r*(1.-.72*exposed*UV2.x));
 ALBEDO=mix(land,vec3(.28,.225,.145)*(grain+.18),bank*.82);
 ROUGHNESS=1.-max(COLOR.g,bank)*.68;
}