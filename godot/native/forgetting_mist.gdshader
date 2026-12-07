shader_type canvas_item;
render_mode unshaded;
uniform sampler2D noise_grid : filter_nearest, repeat_enable;
uniform float clock = 0.0;
uniform vec2 center = vec2(.5,.5);
uniform vec2 viewport_size = vec2(1280.,720.);
float at(vec2 p){return texture(noise_grid,(mod(p,vec2(32.,24.))+.5)/vec2(32.,24.)).r;}
float noise(vec2 p){vec2 base=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(at(base),at(base+vec2(1.,0.)),f.x),mix(at(base+vec2(0.,1.)),at(base+vec2(1.,1.)),f.x),f.y);}
void fragment(){
 float phase=mod(floor(clock*20.)/20.,6.4)/6.4*6.28318530718;
 float u=UV.x*384.,v=UV.y*216.;
 float n=noise(vec2(u/16.+.5*sin(phase),v/16.+.2*cos(phase)));
 vec2 delta=vec2(u,v)-center*vec2(384.,216.);
 float protect=1.-.68*exp(-dot(delta,delta)/(2.*48.*48.));
 float band=max(0.,(.5+.5*sin(v/22.+.45*sin(u/82.-phase)+phase))-.48)/.52;
 float curl=max(0.,sin(v/34.+u/160.+phase+.9*sin(u/60.+phase))-.62)/.38;
 float filament=exp(-pow((v-(108.+20.*sin(u/84.+phase)))/13.,2.))+.7*exp(-pow((v-(43.2+14.*sin(u/108.-phase)))/10.,2.));
 float a=clamp((.05+.55*band*n+.16*curl*n)*protect,0.,.65);
 float b=.38*curl*(.4+n*.6)*protect;
 float c=clamp(.24*filament*(.5+n*.5)*protect,0.,.5);
 float alpha=1.-(1.-a)*(1.-b)*(1.-c);
 vec3 rgb=(vec3(64.,88.,111.)*a*(1.-b)*(1.-c)+vec3(157.,178.,189.)*b*(1.-c)+vec3(151.,178.,194.)*c)/max(.00001,alpha)/255.;
 for(int i=0;i<6;i++){
  float q=fract(clock/6.4+float(i)/6.);
  vec2 p=vec2(mod(float(i)*71.+23.+12.*sin(clock/6.4*6.28318530718+float(i)),384.)/384.,(236.-q*256.)/216.);
  vec2 d=(UV-p)*viewport_size;
  if(d.x>=0.&&d.y>=0.&&d.x<max(1.,viewport_size.x/384.)&&d.y<max(1.,viewport_size.y/108.)){
   float dust=.23*sin(q*3.14159265359);rgb=(vec3(150.,176.,191.)/255.*dust+rgb*alpha*(1.-dust))/max(.00001,dust+alpha*(1.-dust));alpha=dust+alpha*(1.-dust);
  }
 }
 COLOR=vec4(rgb,alpha);
}
