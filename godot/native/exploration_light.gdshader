shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 viewport_size = vec2(1280.0,720.0);
uniform vec2 center = vec2(.5,.48);
uniform float radius_px = 300.0;
uniform vec4 shade_stops = vec4(.019607843,.207843137,.639215686,.823529411);
void fragment(){
 float d=length((UV-center)*viewport_size)/max(1.0,radius_px);
 vec4 a=vec4(246.,206.,121.,89.)/255.;
 vec4 b=vec4(216.,172.,91.,53.)/255.;
 vec4 c=vec4(178.,139.,67.,16.)/255.;
 vec4 warm=d<.3?mix(a,b,clamp(d/.3,0.,1.)):d<.7?mix(b,c,(d-.3)/.4):mix(c,vec4(0.),clamp((d-.7)/.3,0.,1.));
 vec4 dark=shade_stops;
 float shade=d<.28?mix(0.,dark.x,clamp(d/.28,0.,1.)):d<.52?mix(dark.x,dark.y,(d-.28)/.24):d<.77?mix(dark.y,dark.z,(d-.52)/.25):mix(dark.z,dark.w,clamp((d-.77)/.23,0.,1.));
 vec3 scene=texture(screen_texture,SCREEN_UV).rgb;
 vec3 lit=1.-(1.-scene)*(1.-warm.rgb*warm.a);
 COLOR=vec4(lit*(1.-shade),1.);
}
