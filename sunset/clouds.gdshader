shader_type sky;
render_mode use_debanding;
float hash(vec2 p){
 vec3 q=fract(p.xyx*vec3(.1031,.1030,.0973));
 q+=dot(q,q.yzx+33.33);
 return fract((q.x+q.y)*q.z);
}
float noise(vec2 p){
 vec2 i=floor(p),f=fract(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
float clouds(vec2 p){
 float v=0.,a=.52;
 for(int i=0;i<7;i++){
  v+=a*noise(p);p=mat2(vec2(1.63,1.27),vec2(-1.27,1.63))*p+6.;a*=.5;
 }
 return v;
}
void sky(){
 vec3 d=EYEDIR;
 float h=max(0.,d.y);
 float s=max(dot(d,LIGHT0_DIRECTION),0.);
 vec3 base=mix(vec3(1.26,.76,.48),vec3(.12,.36,.65),smoothstep(0.,.36,h));
 base=mix(base,vec3(.025,.095,.24),smoothstep(.37,1.,h));
 base+=vec3(1.,.49,.15)*pow(s,8.)*.85;
 vec2 p=d.xz/(h+.035)*vec2(1.45,2.6);
 float n=clouds(p);
 float edge=clouds(p+LIGHT0_DIRECTION.xz*.12);
 vec3 cloud=mix(vec3(.47,.42,.48),vec3(1.7,1.12,.78),clamp(.62+(n-edge)*3.+s*.44-h*.5,0.,1.));
 base=mix(base,cloud,smoothstep(.46,.68,n)*smoothstep(.04,.28,h)*.89);
 base+=vec3(1.,.62,.26)*(pow(s,64.)*1.3+pow(s,720.)*3.+smoothstep(.99988,.99994,s)*15.);
 COLOR=base*.55;
}
