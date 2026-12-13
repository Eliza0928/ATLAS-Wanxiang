shader_type spatial;
render_mode unshaded;
float cells(vec2 p,float t){
 vec2 q=floor(p), f=fract(p);
 float a=9.0,b=9.0;
 for(int i=-1;i<=1;i++){
  for(int j=-1;j<=1;j++){
   vec2 n=vec2(float(i),float(j));
   vec2 seed=vec2(dot(q+n,vec2(17.3,71.7)),dot(q+n,vec2(113.5,23.1)));
   vec2 d=n+0.5+0.39*sin(t+6.28*fract(sin(seed)*4271.2))-f;
   float r=length(d);
   b=min(b,max(a,r)); a=min(a,r);
  }
 }
 return exp(-18.0*(b-a));
}
void fragment(){
 float t=TIME*0.8;
 vec2 p=UV;
 p.y+=0.013*sin(p.x*14.0+t)+0.006*cos(p.x*26.0-2.0*t);
 float depth=clamp((p.y-0.065)*1.1,0.0,1.0);
 float x=p.x+depth*0.15*(p.x-0.5)+0.018*sin(p.y*7.0+t);
 float shafts=pow(0.5+0.5*sin(31.0*x+t+sin(17.0*x-t)),3.0);
 float foam=cells(vec2(p.x*6.0,p.y*18.0)+0.18*sin(p.yx*28.0+t),t);
 vec3 c=mix(vec3(0.015,0.73,0.85),vec3(0.002,0.042,0.18),sqrt(depth));
 c+=vec3(0.11,0.55,0.58)*shafts*(1.0-depth)*0.48;
 c+=vec3(0.5,1.0,1.0)*foam*(exp(-depth*10.0)+0.38*pow(depth,8.0));
 c+=vec3(0.06,0.35,0.49)*pow(depth,7.0);
 if(p.y<0.055){c=vec3(0.005,0.052,0.09);}
 c+=vec3(0.75,1.0,1.0)*exp(-330.0*abs(p.y-0.055));
 ALBEDO=c;
}
