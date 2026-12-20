shader_type spatial;
render_mode cull_disabled;
uniform sampler2D road : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 point;
void vertex(){ point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
float rnd(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(rnd(i),rnd(i+vec2(1,0)),f.x),mix(rnd(i+vec2(0,1)),rnd(i+1.),f.x),f.y);
}
void fragment(){
 vec3 c=texture(road,UV).rgb;
 vec2 p=point.xz;
 float n=noise(p*.46)*.58+noise(p*.96)*.24+noise(p*3.)*.12+noise(p*9.)*.06;
 float wet=smoothstep(.5,.57,n-c.r*.5);
 ALBEDO=c*mix(.88,.4,wet);
 ROUGHNESS=mix(.66,.115,wet);
 SPECULAR=.48;
 NORMAL=normalize(NORMAL+(VIEW_MATRIX*vec4(noise(p*27.)-.5,0.,noise(p*29.)-.5,0.)).xyz*mix(.18,.028,wet));
}
