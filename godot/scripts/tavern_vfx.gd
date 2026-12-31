extends RefCounted
# Combat spectacle: pooled shader quads, textured particles and card flights.
# One shader is compiled and warmed up at the start of a match, so the first
# explosion does not stutter. The size of everything follows the damage tier.

const NOISE=preload("res://tavern_assets/premium/noise.png")
const PARTICLES=preload("res://tavern_assets/premium/particles.png")
const MAX_QUADS=46
const MAX_EMITTERS=22
enum {FIRE,RING,BOLT,ICE,ARCANE,VORTEX,BLOOM,RAYS,DUST,SLASH,COMET,CLAWS,FLARE,CRACKS,CIRCLE,BLIZZARD,SHIELD}
enum {STREAK,EMBER,SHARD,LEAF,ROCK,STAR,SMOKE,CROSS,BONE,FEATHER,DROP,SKULL,RUNE,PLATE}

# hot, mid, dark
const PALETTES={
 'fire':[Color('fff3c4'),Color('ff7a1a'),Color('6b1206')],
 'ice':[Color('d8f6ff'),Color('38b4ff'),Color('0f3f8c')],
 'lightning':[Color('e6ecff'),Color('6c86ff'),Color('3a22b8')],
 'arcane':[Color('fbdcff'),Color('9258ff'),Color('2b1a9c')],
 'dark':[Color('f3c8ff'),Color('9a3df0'),Color('1c0633')],
 'nature':[Color('f7ffc9'),Color('74e043'),Color('125c22')],
 'heal':[Color('ffffff'),Color('6dffa8'),Color('0b7a4a')],
 'gold':[Color('fffbe0'),Color('ffc23d'),Color('8a4a06')],
 'earth':[Color('ffe9c0'),Color('c79455'),Color('4a2f19')],
 'steel':[Color('ffffff'),Color('ffdf94'),Color('7a5526')],
 'bite':[Color('ffffff'),Color('ff4a3d'),Color('6e0b16')],
 'moss':[Color('f1f4d0'),Color('9aa877'),Color('3d4a2c')],
 'venom':[Color('f4ffb0'),Color('8fe01f'),Color('1f4a0a')],
 'amber':[Color('fff6cf'),Color('ff9d1f'),Color('8a3202')],
 'star':[Color('ffffff'),Color('5fe6c8'),Color('4a1f9e')],
 'holyfire':[Color('ffffff'),Color('ffc85a'),Color('b8470c')],
 'bone':[Color('ffffff'),Color('e6dab8'),Color('5a4a36')],
 'spirit':[Color('f0ffff'),Color('4fe3e0'),Color('0b4a6e')],
 'blossom':[Color('ffffff'),Color('ff9fd0'),Color('2f7a35')],
 'tide':[Color('ecfff8'),Color('1fc4c0'),Color('05424f')],
 'ruin':[Color('ffe3b8'),Color('e2472a'),Color('260a10')],
}
const STYLE_ALIASES={'storm':'lightning','wind':'lightning','water':'ice','shield':'gold'}
const CORE={'fire':FIRE,'ice':ICE,'lightning':ARCANE,'arcane':ARCANE,'dark':VORTEX,'nature':BLOOM,'heal':BLOOM,'gold':RAYS,'earth':DUST,'steel':SLASH,'bite':CLAWS,'tide':RING}
const DEBRIS={'fire':EMBER,'ice':SHARD,'lightning':STREAK,'arcane':STAR,'dark':SMOKE,'nature':LEAF,'heal':CROSS,'gold':STAR,'earth':ROCK,'steel':STREAK,'bite':STREAK,'tide':DROP}
const BLAST_SIZE=[215.0,310.0,440.0,640.0]
const BLAST_SECONDS=[0.42,0.56,0.78,1.05]
const DEBRIS_COUNT=[8,14,24,36]
const SHAKE=[2.0,4.5,9.0,16.0]
const SHAKE_SECONDS=[0.13,0.20,0.32,0.48]

const SHADER="""
shader_type canvas_item;
render_mode blend_premul_alpha,unshaded;
uniform sampler2D noise_map:repeat_enable,filter_linear;
uniform int kind=0;
uniform float t=0.0;
uniform float seed=0.0;
uniform float opacity=1.0;
uniform vec3 hot:source_color=vec3(1.0);
uniform vec3 mid:source_color=vec3(1.0);
uniform vec3 dark:source_color=vec3(0.0);

vec3 ramp(float h){ return h<0.5 ? mix(dark,mid,h*2.0) : mix(mid,hot,h*2.0-1.0); }
float sq(float x){ return x*x; }

void fragment(){
 vec2 p=(UV-0.5)*2.0;
 float r=length(p);
 float a=atan(p.y,p.x);
 float grow=1.0-pow(1.0-t,3.5);
 float fade=1.0-t;
 vec3 rgb=vec3(0.0);
 float alpha=0.0;
 float square=smoothstep(1.0,0.86,max(abs(p.x),abs(p.y)));
 if(kind==0||kind==8){
  // Fireball that cools into smoke. Kind 8 is the same body made of dust.
  float R=mix(0.18,0.78,grow);
  float n=texture(noise_map,p*0.30/(0.45+grow)+seed).r*0.65+texture(noise_map,p*0.75-vec2(0.0,t*0.35)+seed).g*0.35;
  float edge=r/R+(n-0.5)*0.95;
  float body=smoothstep(1.05,0.62,edge);
  float erode=smoothstep(t*1.35-0.42,t*1.35-0.05,n);
  alpha=body*erode*(1.0-smoothstep(0.72,1.0,t));
  float heat=clamp(1.45-edge*0.85-t*1.9+n*0.55,0.0,1.0);
  if(kind==8){ rgb=mix(dark,mid,clamp(n*1.3-0.2+0.3*(1.0-edge),0.0,1.0))*alpha*0.85; alpha*=0.72; }
  else { rgb=ramp(heat*0.94)*alpha*(0.62+heat*0.62); alpha*=mix(0.84,0.42,heat); }
 } else if(kind==1){
  float R=grow*0.90;
  float w=0.018+0.11*fade*fade;
  float n=texture(noise_map,vec2(a*0.3183+seed,t*0.3)).g;
  float v=exp(-sq((r-R)/w))*(0.65+0.7*n);
  v+=exp(-sq((r-R)/0.012))*0.7;
  v+=smoothstep(R-0.40,R,r)*step(r,R)*0.20;
  rgb=mix(mid,hot,clamp(v-0.35,0.0,1.0))*v*fade;
 } else if(kind==2){
  // Vertical bolt: UV.y runs from the sky to the target.
  float frame=floor(t*15.0)*0.37+seed;
  float pin=smoothstep(0.0,0.10,1.0-UV.y);
  float off=((texture(noise_map,vec2(frame,UV.y*0.55)).r-0.5)*1.0+(texture(noise_map,vec2(frame+0.4,UV.y*1.9)).g-0.5)*0.34)*pin;
  float d=abs(p.x-off);
  float v=0.030/(d+0.012);
  float side=((texture(noise_map,vec2(frame+0.71,UV.y*1.3)).r-0.5)*1.7)*smoothstep(0.25,0.75,UV.y);
  v+=0.011/(abs(p.x-off-side)+0.012)*step(0.25,UV.y)*pin;
  float life=(1.0-smoothstep(0.35,1.0,t))*(0.72+0.28*sin(t*90.0));
  rgb=mix(mid*v,hot*v,clamp(v*0.45,0.0,1.0))*life*smoothstep(1.0,0.55,abs(p.x))*smoothstep(0.0,0.05,UV.y);
 } else if(kind==3){
  // Faceted ice crystals bursting outwards.
  float sectors=17.0;
  float s=(a*0.15915+0.5)*sectors;
  float id=floor(s);
  float h=fract(sin(id*91.7+seed*37.0)*4373.5);
  float len=(0.42+0.50*h)*smoothstep(0.0,0.16,t);
  float x=(fract(s)-0.5)*2.0;
  float width=max(0.0,1.0-r/len)*1.05+0.02;
  float inside=smoothstep(width,width-0.13,abs(x+(h-0.5)*0.5))*step(r,len);
  float facet=0.42+0.58*step(0.0,x+(h-0.5)*0.5);
  float shatter=smoothstep(t*1.7-0.75,t*1.7-0.55,texture(noise_map,p*0.6+seed).b);
  alpha=inside*shatter*(1.0-smoothstep(0.75,1.0,t));
  float glow=exp(-r*4.2)*fade*1.3;
  rgb=(mix(mid,hot,facet)*alpha*(0.72+0.5*fade))+mid*glow;
  alpha*=0.66;
 } else if(kind==4){
  float swirl=a*3.0+r*7.0-t*13.0+seed*6.0;
  float arms=pow(0.5+0.5*cos(swirl),3.5);
  float n=texture(noise_map,vec2(a*0.32+t*0.3,r*0.5-t*0.6)+seed).g;
  float R=0.22+0.70*grow;
  float v=arms*smoothstep(R,R*0.35,r)*(0.5+n);
  v+=exp(-r*r*(9.0+t*22.0))*2.3;
  v+=exp(-sq((r-R*0.92)/0.03))*0.8;
  v*=fade*sqrt(fade);
  rgb=mix(mid,hot,clamp(v-0.45,0.0,1.0))*v;
 } else if(kind==5){
  // Implodes until the middle of its life and then bursts.
  float turn=0.52;
  float R=t<turn ? mix(0.92,0.24,smoothstep(0.0,turn,t)) : mix(0.24,1.0,1.0-pow(1.0-(t-turn)/(1.0-turn),3.0));
  float life=t<turn ? smoothstep(0.0,0.14,t) : 1.0-smoothstep(turn,1.0,t);
  float n=texture(noise_map,vec2(a*0.477+r*0.8-t*1.6,r*0.6+t*0.8)+seed).r;
  float q=r/R;
  float disc=smoothstep(1.05,0.55,q+(n-0.5)*0.6);
  float rim=exp(-sq((q-0.86)/0.22))*(0.4+1.3*n);
  alpha=disc*life*0.93;
  rgb=(mid*rim+hot*pow(rim,3.0)*0.6)*life+dark*alpha*0.35;
  rgb+=hot*exp(-r*7.0)*smoothstep(turn-0.12,turn,t)*life*1.6;
 } else if(kind==6){
  float petals=0.60+0.28*cos(a*6.0+t*2.5+seed*6.0);
  float R=petals*(0.22+0.80*grow);
  float edge=r/R;
  float v=smoothstep(1.0,0.72,edge)*(0.28+0.72*edge);
  float n=texture(noise_map,p*0.5+seed).g;
  v*=smoothstep(t*1.3-0.45,t*1.3,n);
  v+=exp(-r*5.5)*fade*1.1+exp(-sq((r-0.92*grow)/0.022))*0.55*fade;
  alpha=smoothstep(1.0,0.8,edge)*fade*0.35;
  rgb=mix(mid,hot,clamp(v*0.7,0.0,1.0))*v*fade*1.25;
 } else if(kind==7){
  float n=texture(noise_map,vec2(a*0.80+seed,t*0.10)).g*texture(noise_map,vec2(a*0.32-t*0.12,seed)).r;
  float v=smoothstep(0.16,0.55,n)*smoothstep(1.0,0.10,r)*1.1+exp(-r*4.6)*1.4;
  v*=smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.45,1.0,t));
  rgb=mix(mid,hot,clamp(v-0.3,0.0,1.0))*v;
 } else if(kind==9){
  // Blade crescent that sweeps along its arc.
  vec2 q=p+vec2(0.0,0.62);
  float rr=length(q);
  float aa=atan(q.y,q.x);
  float sweep=mix(2.95,0.05,1.0-pow(1.0-min(t*2.3,1.0),2.0));
  float tail=clamp((aa-sweep)/1.9,0.0,1.0);
  float on=step(sweep,aa)*(1.0-tail);
  float w=0.24*on*sin(clamp(aa,0.0,3.1416));
  float v=smoothstep(w,0.0,abs(rr-0.86))*on;
  v*=1.0-smoothstep(0.42,1.0,t);
  rgb=mix(mid,hot,clamp(v*1.4,0.0,1.0))*v*2.1;
 } else if(kind==10){
  // Projectile: the head is at x=0.62 and the tail streams to the left.
  vec2 q=vec2(p.x-0.62,p.y);
  float back=clamp(-q.x/1.5,0.0,1.0);
  float n=texture(noise_map,vec2(p.x*0.42+t*2.6,p.y*0.36)+seed).r;
  float w=mix(0.40,0.05,back)*(0.55+0.9*n);
  float tail=smoothstep(w,0.0,abs(p.y))*(1.0-back)*step(q.x,0.06);
  float head=exp(-dot(q,q)*17.0)*2.3;
  float heat=clamp(tail*(1.15-back*1.35)+head*0.5,0.0,1.0);
  float v=tail*(1.0-back)*1.35+head;
  rgb=ramp(heat*0.90)*min(v,1.25)*square; alpha=clamp(tail*0.35,0.0,1.0);
 } else if(kind==11){
  float v=0.0;
  for(int i=0;i<3;i++){
   float s=float(i)-1.0;
   vec2 q=vec2(p.x*0.80+p.y*0.60,p.y*0.80-p.x*0.60);
   float along=q.y;
   float x=q.x-s*0.40-0.10*along*along;
   float front=mix(-1.0,1.0,min(1.0,t*4.2-float(i)*0.12));
   float w=0.105*(1.0-along*along/0.72)*step(along,front);
   v+=smoothstep(w,0.0,abs(x))*step(0.001,w);
  }
  v*=1.0-smoothstep(0.38,1.0,t);
  rgb=mix(mid,hot,clamp(v*1.2-0.25,0.0,1.0))*v*1.9;
  alpha=clamp(v,0.0,1.0)*0.35;
 } else if(kind==12){
  float s=0.45+0.55*grow;
  vec2 q=p/s;
  float v=exp(-dot(q,q)*6.5)*1.5;
  v+=0.035/(abs(q.y)+0.030)*exp(-abs(q.x)*3.6)+0.035/(abs(q.x)+0.030)*exp(-abs(q.y)*3.6);
  v*=fade*fade*smoothstep(1.0,0.55,r);
  rgb=mix(mid,hot,clamp(v*0.8,0.0,1.0))*v*1.5;
 } else if(kind==13){
  // Scorched ground with glowing cracks, under the cards.
  float n=texture(noise_map,p*0.42+seed).r;
  float reach=smoothstep(0.0,0.10,t);
  float area=smoothstep(1.0,0.35,r/(0.55+0.4*n)/max(reach,0.01));
  float line=1.0-smoothstep(0.0,0.13,texture(noise_map,p*0.52+seed).b);
  float ember=line*area*(1.0-smoothstep(0.15,0.80,t));
  alpha=area*0.62*(1.0-smoothstep(0.55,1.0,t));
  rgb=mix(mid,hot,ember)*ember*1.7;
 } else if(kind==14){
  // Summoning circle: rings, ticks and rotating glyph marks.
  float R=0.86*smoothstep(0.0,0.25,t);
  float v=exp(-sq((r-R)/0.014))+exp(-sq((r-R*0.76)/0.010))*0.8+exp(-sq((r-R*0.42)/0.010))*0.6;
  float ticks=step(0.72,abs(sin(a*12.0+t*5.0)))*smoothstep(0.05,0.0,abs(r-R*0.88));
  float star=min(abs(cos(a*2.0-t*3.0)),1.0);
  v+=ticks*0.8+smoothstep(0.035,0.0,abs(r*cos(mod(a-t*2.4,1.0472)-0.5236)-R*0.37))*step(r,R*0.76)*0.55;
  v+=exp(-r*3.0)*0.35*star;
  v*=sin(min(t,1.0)*3.1416);
  rgb=mix(mid,hot,clamp(v-0.5,0.0,1.0))*v*1.4;
 } else if(kind==15){
  // Horizontal storm of snow across a whole row.
  float life=smoothstep(0.0,0.18,t)*(1.0-smoothstep(0.62,1.0,t));
  float band=smoothstep(1.0,0.45,abs(p.y))*smoothstep(1.0,0.72,abs(p.x));
  float fog=texture(noise_map,vec2(UV.x*0.9-t*1.5,UV.y*0.42)+seed).r;
  float s1=texture(noise_map,vec2(UV.x*0.75-t*2.6,UV.y*3.4+UV.x*0.4)+seed).g;
  float s2=texture(noise_map,vec2(UV.x*1.2-t*3.7,UV.y*5.2+UV.x*0.7)).g;
  float snow=smoothstep(0.80,0.98,s1)+smoothstep(0.84,0.99,s2);
  alpha=fog*band*life*0.50;
  rgb=(mix(mid,hot,fog)*fog*0.55+hot*snow)*band*life;
 } else if(kind==16){
  // Hexagonal energy dome.
  float R=0.84*smoothstep(0.0,0.20,t);
  vec2 q=p*7.0;
  vec2 g=vec2(q.x*1.1547,q.y+q.x*0.57735);
  vec2 f=fract(g)-0.5;
  float cell=smoothstep(0.36,0.49,max(abs(f.x),abs(f.y)));
  float dome=step(r,R)*pow(r/max(R,0.01),3.0);
  float pulse=0.5+0.5*sin(r*9.0-t*16.0);
  float v=exp(-sq((r-R)/0.030))*1.4+dome*(0.22+cell*(0.35+0.75*pulse));
  v*=1.0-smoothstep(0.45,1.0,t);
  alpha=dome*0.12*fade;
  rgb=mix(mid,hot,clamp(v-0.5,0.0,1.0))*v;
 }
 // Compress the brightness but keep the hue, so ice stays blue and lightning violet.
 rgb=max(rgb,vec3(0.0));
 float peak=max(rgb.r,max(rgb.g,rgb.b));
 rgb*=(1.0-exp(-peak*1.25))/max(peak,0.001);
 // Strong light keeps its colour instead of burning to white over the creature.
 rgb*=0.92/max(0.92,max(rgb.r,max(rgb.g,rgb.b)));
 // Layers of light settle on their own colour instead of adding up to white.
 alpha=max(alpha,0.45*max(rgb.r,max(rgb.g,rgb.b)));
 COLOR=vec4(rgb*square*opacity,clamp(alpha*square*opacity,0.0,1.0));
}
"""

# Shapes that belong to an ability. A second shader keeps the first one short.
const ABILITY_SHADER="""
shader_type canvas_item;
render_mode blend_premul_alpha,unshaded;
uniform sampler2D noise_map:repeat_enable,filter_linear;
uniform sampler2D art:filter_linear;
uniform vec4 region=vec4(0.0,0.0,1.0,1.0);
uniform int kind=0;
uniform float t=0.0;
uniform float seed=0.0;
uniform float opacity=1.0;
uniform vec2 size=vec2(100.0);
uniform float mode=0.0;
uniform vec3 hot:source_color=vec3(1.0);
uniform vec3 mid:source_color=vec3(1.0);
uniform vec3 dark:source_color=vec3(0.0);

vec3 ramp(float h){ h=clamp(h,0.0,1.0); return h<0.5 ? mix(dark,mid,h*2.0) : mix(mid,hot,h*2.0-1.0); }
float sq(float x){ return x*x; }
float hash(float n){ return fract(sin(n*91.7+seed*37.0)*4373.5); }

void fragment(){
 vec2 p=(UV-0.5)*2.0;
 float r=length(p);
 vec3 rgb=vec3(0.0);
 float alpha=0.0;
 float square=smoothstep(1.0,0.90,max(abs(p.x),abs(p.y)));
 if(kind==20){
  // Jaws: two curved gums with interlocking fangs that snap shut.
  float gap=mix(0.42,0.0,pow(clamp(t*3.4,0.0,1.0),2.5))+0.16*smoothstep(0.55,1.0,t);
  float fade=smoothstep(0.0,0.06,t)*(1.0-smoothstep(0.58,1.0,t));
  float lower=step(0.0,p.y);
  float y=abs(p.y);
  float gum=gap+0.50-0.34*p.x*p.x;
  float k=p.x*4.6+0.5*lower;
  float id=floor(k+0.5);
  float x=(k-id)*2.0;
  float fang=abs(id-0.5*lower);
  float len=(fang>1.1&&fang<2.3?0.50:0.30)*(1.0-0.28*abs(p.x));
  float d=(gum-y)/len;
  float w=pow(clamp(1.0-d,0.0,1.0),0.75);
  float tooth=smoothstep(0.0,0.14,w-abs(x+0.25*d*d))*step(0.0,d)*step(abs(p.x),0.80);
  float flesh=smoothstep(0.0,0.03,y-gum+0.02)*smoothstep(0.13,0.07,y-gum)*smoothstep(0.88,0.80,abs(p.x));
  float lit=0.58+0.34*smoothstep(0.5,-0.6,x)+0.12*d;
  alpha=max(tooth,flesh)*fade;
  rgb=(mix(vec3(1.0,0.97,0.90),mid,0.14)*lit*tooth*(1.0-flesh)+mix(dark,mid,0.55-0.6*(y-gum))*flesh)*fade;
  rgb+=mid*exp(-y*6.0)*exp(-p.x*p.x*3.0)*fade*smoothstep(0.20,0.30,t)*(1.0-smoothstep(0.35,0.7,t))*1.3;
 } else if(kind==21){
  // Breath: a cone that leaves the mouth at the left and fills the target.
  float x=UV.x;
  float front=smoothstep(0.0,0.30,t)*1.15;
  float close=smoothstep(0.62,1.0,t);
  float n=texture(noise_map,vec2(x*0.55-t*2.3,p.y*0.33)+seed).r;
  float m=texture(noise_map,vec2(x*1.3-t*3.6,p.y*0.8)+seed).g;
  float w=mix(0.07,0.88,pow(x,0.85))*(0.62+0.55*n);
  float body=smoothstep(w,w*0.35,abs(p.y))*smoothstep(front,front-0.18,x+0.12*m);
  body*=smoothstep(close*1.25-0.2,close*1.25,n*0.6+x*0.5)*smoothstep(1.0,0.86,x);
  float heat=body*(1.18-0.75*x)*(0.55+0.75*m)*(1.0-0.5*close);
  alpha=body*0.60;
  rgb=ramp(heat)*body*1.25;
 } else if(kind==22){
  // Spikes: stone, ice or thorns grow from the floor and sink again.
  float n=max(3.0,floor(size.x/64.0));
  float grow=1.0-pow(1.0-clamp(t*4.5,0.0,1.0),3.0);
  float sink=smoothstep(0.72,1.0,t);
  float best=0.0;
  float shade=0.0;
  for(int layer=0;layer<2;layer++){
   float shift=float(layer)*0.5;
   float k=UV.x*n+shift;
   float id=floor(k);
   float h=(0.48+0.50*hash(id+float(layer)*17.0))*(1.0-0.55*sq((id+0.5-shift)/n*2.0-1.0));
   h*=grow*(1.0-sink)*(layer==0?1.0:0.72);
   float lean=((id+0.5-shift)/n*2.0-1.0)*-0.75+(hash(id+5.0)-0.5)*0.5;
   float y=1.0-UV.y;
   float x=(fract(k)-0.5)*2.0+lean*y;
   float q=y/max(h,0.001);
   float w=min((1.0-q)*2.6,0.92-0.22*q);
   float inside=smoothstep(0.0,0.10,w-abs(x))*step(y,h)*step(0.001,h);
   float cut=(hash(id+11.0)-0.5)*0.7;
   float lit=(x<cut?0.90:0.40)+0.45*smoothstep(0.09,0.0,abs(x-cut))+0.30*smoothstep(0.72,1.0,q)-0.30*texture(noise_map,vec2(k*0.21,y*0.7)+seed).g;
   if(inside>best||layer==1){ shade=mix(shade,lit*(layer==0?0.75:1.0),inside); best=max(best,inside); }
  }
  alpha=best*(1.0-smoothstep(0.86,1.0,t))*0.86;
  rgb=ramp(shade*0.86+0.06)*alpha*1.1;
  rgb+=mid*exp(-(1.0-UV.y)*4.5)*(1.0-abs(p.x))*0.45*(1.0-t);
  // The base melts into the floor instead of ending in a line.
  square=smoothstep(1.0,0.93,abs(p.x))*smoothstep(0.0,0.17,1.0-UV.y-0.10*p.x*p.x);
 } else if(kind==23){
  // Pillar of light falling from above.
  float open=smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.50,1.0,t));
  float n=texture(noise_map,vec2(p.x*0.6+seed,UV.y*0.28-t*0.9)).g;
  float w=0.60*open+0.02;
  float beam=smoothstep(w,0.0,abs(p.x));
  float core=smoothstep(w*0.34,0.0,abs(p.x));
  float down=smoothstep(t*9.0,t*9.0-0.3,UV.y);
  float v=(beam*(0.35+0.8*n)+core*0.9)*open*down*smoothstep(0.0,0.35,UV.y);
  v+=exp(-sq((UV.y-0.93)/0.05))*smoothstep(0.95,0.0,abs(p.x))*open*0.9;
  rgb=mix(mid,hot,clamp(v-0.35,0.0,1.0))*v*1.15;
  square=smoothstep(1.0,0.95,UV.y)*smoothstep(1.0,0.90,abs(p.x));
 } else if(kind==24){
  // Sword pointing down.
  float y=UV.y;
  float x=abs(p.x);
  float taper=smoothstep(1.0,0.74,y);
  float edge=0.25*taper;
  float steel=smoothstep(edge+0.03,edge-0.02,x)*step(0.24,y)*step(y,0.995);
  float guard=smoothstep(0.03,0.0,abs(y-0.22)-0.022-0.012*(1.0-x))*step(x,0.80);
  float grip=smoothstep(0.02,0.0,x-0.085)*step(0.06,y)*step(y,0.22);
  float gem=smoothstep(0.145,0.10,length(vec2(p.x,(y-0.05)*size.y/size.x*2.0)));
  float shape=clamp(steel+guard+grip+gem,0.0,1.0);
  float fade=smoothstep(0.0,0.10,t)*(1.0-smoothstep(0.78,1.0,t));
  float lit=steel*(p.x<0.0?0.98:0.68)+steel*smoothstep(0.05,0.0,x)*-0.25+guard*0.72+grip*0.30+gem;
  float halo=exp(-max(0.0,x-edge)*7.0)*smoothstep(0.0,0.25,y)*taper;
  alpha=shape*fade*0.97;
  float outline=shape*smoothstep(0.55,1.0,x/max(edge,0.01))*step(0.24,y)*0.45;
  rgb=(ramp(lit*0.92+0.04)*shape*(1.0-outline)+mid*halo*0.55)*fade;
 } else if(kind==25){
  // Tether: a living strand that runs from the source to the destination.
  float x=UV.x;
  float head=smoothstep(0.0,0.38,t)*1.05;
  float tail=smoothstep(0.45,1.0,t)*1.05;
  float on=smoothstep(head,head-0.04,x)*smoothstep(tail-0.04,tail,x);
  float bend=sin(x*9.0+seed*20.0-t*7.0)*0.30*sin(x*3.1416);
  float bend2=sin(x*12.0+seed*9.0+t*9.0)*0.36*sin(x*3.1416);
  float a=0.055/(abs(p.y-bend)+0.035)+0.032/(abs(p.y-bend2)+0.03);
  float bead=exp(-sq((fract(x*7.0-t*4.0)-0.5)*5.0))*exp(-sq((p.y-bend)*7.0));
  float tip=exp(-sq((x-head)*size.x/size.y*2.4)-sq((p.y-bend)*2.6))*step(t,0.42)*2.0;
  float v=(a*0.75+bead*1.2)*on+tip;
  v*=smoothstep(1.0,0.5,abs(p.y));
  rgb=mix(mid,hot,clamp(v*0.55-0.2,0.0,1.0))*v;
  square=smoothstep(1.0,0.8,abs(p.y));
 } else if(kind==26){
  // Wings opening from the middle.
  float open=1.0-pow(1.0-clamp(t*2.8,0.0,1.0),3.0);
  float fade=smoothstep(0.0,0.08,t)*(1.0-smoothstep(0.52,1.0,t));
  vec2 q=vec2(abs(p.x)-0.05,-(p.y-0.42));
  float ang=atan(q.y,q.x);
  float rad=length(q);
  float spread=mix(1.45,-0.05,open);
  float u=(ang-spread)/(1.50-spread+0.001);
  float k=u*8.0;
  float id=floor(k);
  float len=(0.52+0.48*sin(clamp((id+0.5)/8.0,0.0,1.0)*2.6))*(0.45+0.55*open);
  float f=fract(k)-0.5;
  float wide=0.52*sqrt(clamp(1.0-pow(rad/max(len,0.01),4.0),0.0,1.0));
  float feather=smoothstep(wide,wide-0.12,abs(f))*step(0.0,u)*step(u,1.0)*step(rad,len)*step(0.0,q.x+0.02);
  float quill=smoothstep(0.07,0.0,abs(f))*0.35;
  float lit=0.30+0.60*rad/max(len,0.01)-0.18*f+quill;
  alpha=feather*fade*0.55;
  rgb=(ramp(lit)*feather*1.15+mid*exp(-r*2.6)*0.35)*fade;
 } else if(kind==27){
  // Whirlwind.
  float h=1.0-UV.y;
  float w=mix(0.16,0.86,pow(h,1.25))*(0.85+0.15*sin(h*9.0+t*22.0));
  float x=p.x+0.10*sin(h*6.0-t*17.0);
  float s=clamp(x/w,-1.0,1.0);
  float a=asin(s);
  float n=texture(noise_map,vec2(a*0.30-t*2.8,h*1.1+a*0.10)+seed).g;
  float inside=smoothstep(1.0,0.86,abs(x/w));
  float v=smoothstep(0.42,0.88,n)*inside*(0.55+0.65*abs(s));
  v*=smoothstep(0.0,0.15,t)*(1.0-smoothstep(0.6,1.0,t))*smoothstep(0.0,0.10,h)*smoothstep(1.0,0.72,h);
  alpha=v*0.35;
  rgb=mix(mid,hot,clamp(v-0.35,0.0,1.0))*v*1.35;
 } else if(kind==28){
  // Splash of liquid with a wet rim.
  float a=atan(p.y,p.x);
  float grow=1.0-pow(1.0-clamp(t*2.4,0.0,1.0),3.0);
  float n=texture(noise_map,vec2(cos(a),sin(a))*0.20+seed).r;
  float drip=0.22*smoothstep(0.35,1.0,t)*max(0.0,p.y)*texture(noise_map,vec2(p.x*0.7+seed,0.2)).g*3.0;
  float R=(0.32+0.62*n*n+0.08*sin(a*7.0+seed*30.0))*grow+drip;
  float edge=R-r;
  float fade=1.0-smoothstep(0.55,1.0,t);
  float body=smoothstep(0.0,0.03,edge);
  float rim=body*smoothstep(0.11,0.02,edge);
  float wet=smoothstep(0.72,0.86,texture(noise_map,p*0.45+seed+t*0.10).g)*body;
  float thick=smoothstep(0.0,0.30,edge);
  alpha=body*fade*mix(0.80,0.42,thick);
  rgb=(mix(dark,mid,0.35+0.5*texture(noise_map,p*0.35+seed).r)*body*mix(1.0,0.5,thick)+mid*rim*0.8+hot*wet*0.65)*fade;
 } else if(kind==29){
  // Tongues of fire rising from the floor.
  float h=1.0-UV.y;
  float n=texture(noise_map,vec2(p.x*0.42+seed,h*0.36-t*1.5)).r;
  float m=texture(noise_map,vec2(p.x*0.95-seed,h*0.75-t*2.6)).g;
  float up=smoothstep(0.0,0.20,t)*(1.0-0.65*smoothstep(0.55,1.0,t));
  float reach=up*(1.0-0.75*p.x*p.x)*(0.45+0.75*n);
  float v=smoothstep(reach,reach*0.25,h+(m-0.5)*0.42)*smoothstep(1.0,0.55,abs(p.x));
  v*=1.0-smoothstep(0.65,1.0,t);
  float heat=v*(1.20-h*0.95)*(0.55+0.6*m);
  alpha=v*0.55;
  rgb=ramp(heat)*v*1.30;
  square=smoothstep(1.0,0.90,abs(p.x))*smoothstep(0.0,0.16,h-0.10*p.x*p.x);
 } else if(kind==30){
  // Charged orb.
  float breathe=1.0+0.07*sin(t*40.0);
  float R=0.58*breathe*smoothstep(0.0,0.25,t);
  float a=atan(p.y,p.x);
  float n=texture(noise_map,vec2(a*0.32+t*0.9,r*0.8-t*1.4)+seed).r;
  float ball=smoothstep(R,R*0.72,r);
  float v=ball*(0.55+0.8*n)+exp(-sq((r-R)/0.06))*0.7+exp(-r*3.4)*0.9;
  v*=smoothstep(0.0,0.10,t)*(1.0-smoothstep(0.82,1.0,t));
  alpha=ball*0.45*smoothstep(0.0,0.1,t)*(1.0-smoothstep(0.82,1.0,t));
  rgb=ramp(v*0.62)*v;
 } else if(kind==31){
  // The creature itself, as light: soft oval mask and dissolving edges.
  vec2 uv=region.xy+UV*region.zw;
  vec3 c=texture(art,uv).rgb;
  float l=dot(c,vec3(0.30,0.59,0.11));
  float n=texture(noise_map,p*0.35+seed).r;
  float fade=smoothstep(0.0,0.16,t)*(1.0-smoothstep(0.58,1.0,t));
  float oval=smoothstep(0.95,0.45,length(p*vec2(1.0,0.96))+(n-0.5)*0.35);
  float hold=smoothstep(t*1.5-0.85,t*1.5-0.55,n);
  alpha=oval*hold*fade*0.72;
  rgb=(mix(c,mix(mid,hot,l)*(0.35+l),0.32)*1.35+mid*0.10)*alpha;
  rgb+=mid*smoothstep(0.20,0.0,abs(length(p)-0.70+(n-0.5)*0.35))*fade*0.25;
 } else if(kind==32&&mode>0.5&&mode<1.5){
  // Standing stones of the golem, with a lit rune on each face.
  float up=1.0-pow(1.0-clamp(t*5.0,0.0,1.0),3.0);
  float y=1.0-UV.y;
  float c=UV.x*5.0;float id=floor(c);float f=fract(c)-0.5;
  float tall=(0.50+0.45*hash(id*7.3+2.0)+0.16*(2.0-abs(id-2.0)))*0.80*up;
  float lean=(hash(id*3.7)-0.5)*0.22;
  f-=lean*y;
  float rough=(texture(noise_map,vec2(c*0.21,y*0.5)+seed).r-0.5)*0.10;
  float body=smoothstep(0.0,0.03,0.44-0.13*y/max(tall,0.05)+rough-abs(f));
  body*=smoothstep(0.0,0.03,tall+f*(hash(id*5.1)-0.5)*0.55-y);
  float facet=f+0.10*sin(y*9.0+id*2.0);
  float lit=mix(0.95,0.36,smoothstep(-0.06,0.05,facet))*(0.70+0.6*texture(noise_map,vec2(c*0.4,y*0.9)+seed).g);
  float ry=(y-tall*0.55)/0.16;
  float rune=smoothstep(0.045,0.015,abs(abs(f)-0.13*(1.0-abs(ry))))*step(abs(ry),1.0);
  float gone=1.0-smoothstep(0.72,1.0,t);
  alpha=body*0.88*gone;
  rgb=(mix(dark,mid,0.55)*lit+hot*rune*1.3*smoothstep(0.10,0.30,t))*body*gone;
  square=1.0;
 } else if(kind==32&&mode>1.5){
  // Overlapping plates of the beetle, polished like metal.
  float open_=1.0-pow(1.0-clamp(t*5.0,0.0,1.0),3.0);
  vec2 g=vec2(UV.x*5.0,UV.y*3.6);
  float best=0.0;float shine_=0.0;float rim=0.0;
  for(int i=0;i<3;i++){
   float row=floor(g.y)-float(i);
   float sx=g.x+0.5*mod(row,2.0);
   vec2 o=vec2(fract(sx)-0.5,(g.y-row-0.55)*0.62);
   float d=length(o);
   float cover=smoothstep(0.56,0.53,d)*(1.0-best)*step(0.0,row);
   float hit_=cover;
   shine_+=hit_*(0.40+0.75*pow(max(0.0,1.0-length(o-vec2(-0.12,0.12))*2.3),2.0)+0.35*smoothstep(0.30,0.52,o.y+0.1));
   rim+=hit_*smoothstep(0.43,0.52,d);
   best=clamp(best+cover,0.0,1.0);
  }
  float shell=smoothstep(open_,open_-0.06,length(p*vec2(1.0,0.96)));
  float sweep=exp(-sq((p.x+p.y*0.5-(t*3.4-1.2))/0.16));
  float gone=1.0-smoothstep(0.70,1.0,t);
  alpha=shell*best*0.72*gone;
  rgb=(mix(dark,mid,0.75)*shine_+hot*(rim*0.45+sweep*0.7))*shell*best*gone;
  square=1.0;
 } else if(kind==32){
  // Wall of blocks that rises and stands.
  float up=1.0-pow(1.0-clamp(t*5.0,0.0,1.0),3.0);
  float y=(1.0-UV.y)/max(up,0.01);
  vec2 g=vec2(UV.x*size.x/52.0,y*size.y/40.0);
  float line=floor(g.y);
  g.x+=0.5*mod(line,2.0);
  vec2 f=fract(g)-0.5;
  vec2 cell=floor(g);
  float top=0.80+0.18*hash(cell.x+line*0.0);
  float inside=step(y,top)*smoothstep(0.98,0.93,abs(p.x));
  float joint=smoothstep(0.50,0.41,max(abs(f.x),abs(f.y)));
  float lit=0.42+0.30*hash(cell.x*3.1+line*7.7)+0.22*(-f.y-f.x)+0.20*(texture(noise_map,g*0.17+seed).g-0.5);
  float crumble=smoothstep(t*1.9-1.15,t*1.9-1.0,texture(noise_map,g*0.12+seed).r);
  alpha=inside*crumble*(1.0-smoothstep(0.90,1.0,t))*0.94;
  rgb=ramp(lit*joint+0.05)*alpha;
  square=1.0;
 } else if(kind==34){
  // Living roots: thick curved tendrils with bark, highlights and thorns.
  float grow=1.0-pow(1.0-clamp(t*3.6,0.0,1.0),2.5);
  float back=smoothstep(0.74,1.0,t);
  float y=1.0-UV.y;
  float shade=0.0;
  float cover=0.0;
  float leaf=0.0;
  for(int i=0;i<7;i++){
   float f=float(i);
   float h=(0.55+0.42*hash(f+2.0))*grow*(1.0-back);
   float q=y/max(h,0.01);
   float base=(f-3.0)*0.27+(hash(f)-0.5)*0.16;
   float bend=sin(y*(4.2+2.5*hash(f+7.0))+f*2.1+t*2.0)*0.22*y+(hash(f+4.0)-0.5)*0.7*y*y-base*y*0.35;
   float d=p.x-base-bend;
   float w=0.115*(1.0-q*0.92)*(0.8+0.5*hash(f+9.0));
   float ring=fract(y*11.0+f*0.37);
   float thorn=smoothstep(0.55,0.0,ring)*0.055*(1.0-q)*step(0.12,y);
   float side=mod(floor(y*11.0+f*0.37),2.0)*2.0-1.0;
   float body=smoothstep(w,w-0.022,abs(d))*step(q,1.0);
   float spine=step(0.0,d*side)*smoothstep(w+thorn,w+thorn-0.015,abs(d))*step(q,1.0)*(1.0-body);
   float round=sqrt(max(0.0,1.0-sq(d/max(w,0.001))));
   float bark=texture(noise_map,vec2(d*2.4+f*0.3,y*0.9)+seed).g;
   float lit=0.10+0.50*round+0.30*round*smoothstep(0.1,-0.6,d/max(w,0.001))+0.26*(bark-0.5);
   float now=max(body,spine);
   shade=mix(shade,mix(lit,0.72,spine),now);
   cover=max(cover,now);
   leaf+=exp(-sq((y-h)*9.0)-sq((p.x-base-bend)*13.0))*grow*(1.0-back);
  }
  vec3 wood=mix(vec3(0.16,0.085,0.035),vec3(0.52,0.36,0.16),clamp(shade*1.25,0.0,1.0));
  wood=mix(wood,mix(dark,mid,clamp(shade*1.3,0.0,1.0)),smoothstep(0.15,0.85,y)*0.72);
  alpha=cover*(1.0-smoothstep(0.90,1.0,t))*0.98;
  rgb=wood*1.25*alpha+mix(mid,hot,0.4)*leaf*0.75;
  square=smoothstep(1.0,0.92,abs(p.x))*smoothstep(0.0,0.10,y);
 } else if(kind==33){
  // Skull with volume. mode 0: the dead; 1: horned demon; 2: snake with fangs.
  vec2 q=p*1.32+vec2(0.0,mode>0.5&&mode<1.5?-0.18:0.0);
  float ax=abs(q.x);
  float form;float slant;float teeth=0.0;float extra=0.0;
  if(mode<1.5){
   float cran=length((q-vec2(0.0,-0.24))*vec2(1.0,1.06))-0.60;
   float hw=mix(0.47,0.27,clamp((q.y-0.15)/0.65,0.0,1.0))+0.035*exp(-sq((q.y-0.26)/0.07));
   form=min(cran,max(ax-hw,max(0.10-q.y,q.y-0.82)));
   slant=mode<0.5?0.18:0.62;
   teeth=smoothstep(0.050,0.022,abs(fract(q.x*7.5+0.5)-0.5)/7.5*2.0)*smoothstep(0.46,0.50,q.y);
   teeth=max(teeth,smoothstep(0.028,0.010,abs(q.y-0.63-0.20*q.x*q.x)));
   if(mode>0.5){
    float s_=clamp((-q.y-0.30)/0.80,0.0,1.0);
    float cx=0.44+0.42*sin(s_*2.3);
    extra=smoothstep(0.02,-0.02,abs(ax-cx)-0.17*(1.0-s_))*step(0.0,-q.y-0.30)*step(-q.y,1.10);
   }
  } else {
   float hw=0.60*sqrt(max(0.0,1.0-sq((q.y+0.28)/0.62)))*step(q.y,-0.28)+step(-0.28,q.y)*mix(0.60,0.20,smoothstep(-0.28,0.62,q.y));
   form=max(ax-hw,q.y-0.62);
   slant=0.95;
   float fy=clamp((q.y-0.50)/0.48,0.0,1.0);
   extra=smoothstep(0.015,-0.015,abs(ax-0.17-0.06*sin(fy*3.0))-0.055*(1.0-fy))*step(0.50,q.y)*step(q.y,0.98);
  }
  float head=max(smoothstep(0.02,-0.02,form),extra);
  vec2 e=vec2(ax-(mode<1.5?0.255:0.30),q.y-(mode<1.5?0.0:-0.10));
  e=vec2(e.x*cos(slant)-e.y*sin(slant),e.x*sin(slant)+e.y*cos(slant));
  float socket=length(e*vec2(1.0,mode<0.5?1.15:1.75));
  float eyes=smoothstep(0.20,0.15,socket);
  float pupil=smoothstep(0.10,0.02,socket)*(0.7+0.3*sin(t*40.0));
  float nose=mode<1.5?smoothstep(0.02,-0.01,ax-0.40*(q.y-0.20))*step(q.y,0.38):smoothstep(0.05,0.03,length(vec2(ax-0.08,q.y-0.44)));
  float n=texture(noise_map,vec2(p.x*0.5,p.y*0.4+t*1.6)+seed).r;
  float crack=smoothstep(0.035,0.0,abs(texture(noise_map,q*0.33+seed).g-0.5))*step(q.y,0.05)*0.55;
  float dome_=clamp(1.0-dot(q-vec2(-0.16,-0.42),q-vec2(-0.16,-0.42))*0.95,0.0,1.0);
  float hollow=exp(-dot(vec2(ax-0.43,q.y-0.44),vec2(ax-0.43,q.y-0.44))*26.0);
  float lit=(0.20+0.85*dome_)*(1.0-0.65*hollow)*(1.0-crack)*(1.0-0.85*teeth);
  lit*=1.0-0.75*exp(-sq((socket-0.21)/0.045));
  float hole=clamp(eyes+nose,0.0,1.0);
  float flame=smoothstep(0.95,0.35,length(p+vec2(0.0,0.10*n))+n*0.35)*(1.0-0.9*head);
  float fade=smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.80,1.0,t));
  alpha=head*fade*0.88;
  rgb=(mix(dark,mix(mid,hot,0.55),lit)*lit*head*(1.0-hole)+mid*flame*0.75+hot*pupil*1.3*head)*fade;
 } else if(kind==35){
  // Dome of hexagonal plates. The blow always comes from the left of the quad.
  // mode 0: the plates assemble. 1: it holds and a wave runs over it. 2: it shatters.
  float R=0.84;
  float inside=smoothstep(R+0.01,R-0.03,r);
  float state=mod(mode,10.0);
  float drawing=floor(mode/10.0+0.01);
  vec2 q=p*(1.0+0.45*r*r);
  vec2 cell=q;
  float line=0.0;
  float body=0.10;
  float ang=atan(q.y,q.x);
  if(drawing<0.5){
   // Hexagons.
   q*=3.4;
   vec2 s=vec2(1.0,1.7320508);
   vec2 ga=mod(q,s)-s*0.5;
   vec2 gb=mod(q-s*0.5,s)-s*0.5;
   vec2 g=dot(ga,ga)<dot(gb,gb)?ga:gb;
   cell=(q-g)/3.4;
   line=smoothstep(0.40,0.49,max(dot(abs(g),vec2(0.5,0.8660254)),abs(g.x)));
  } else if(drawing<1.5){
   // Loose stones with moss in the joints.
   q*=2.6;float best=9.0;float second=9.0;vec2 near=q;
   for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){
    vec2 id=floor(q)+vec2(float(i),float(j));
    vec2 o=id+0.5+0.42*vec2(sin(dot(id,vec2(12.9,78.2))),cos(dot(id,vec2(39.3,11.1))));
    float d=length(q-o);
    if(d<best){second=best;best=d;near=o;}else if(d<second)second=d;
   }
   cell=near/2.6;
   line=smoothstep(0.20,0.03,second-best);
   body=0.16+0.16*smoothstep(0.5,0.0,best);
  } else if(drawing<2.5){
   // Two wing cases with ribs, closed over a middle seam.
   float seam=smoothstep(0.05,0.0,abs(q.y));
   float rib=smoothstep(0.75,1.0,cos((abs(q.y)+0.22*q.x*q.x)*30.0));
   line=max(seam,rib*0.75);
   cell=vec2(floor(q.x*3.0)/3.0,sign(q.y)*0.5);
   body=0.14+0.20*pow(max(0.0,1.0-abs(abs(q.y)-0.35)*3.0),2.0);
  } else if(drawing<3.5){
   // Rings of a cut trunk.
   float wob=0.05*sin(ang*5.0+seed*9.0)+0.03*sin(ang*11.0);
   float ring=fract((r+wob)*6.0);
   line=smoothstep(0.30,0.0,min(ring,1.0-ring))*0.8;
   line=max(line,smoothstep(0.035,0.0,abs(sin(ang*3.5+1.0))*r)*0.6);
   cell=vec2(floor((r+wob)*6.0)/6.0,0.0)*vec2(cos(ang),1.0);
   body=0.18;
  } else if(drawing<4.5){
   // Courses of cut granite.
   vec2 b=q*vec2(1.9,3.0);
   float row=floor(b.y);b.x+=0.5*mod(row,2.0);
   vec2 f=abs(fract(b)-0.5);
   line=smoothstep(0.40,0.48,max(f.x,f.y));
   cell=vec2((floor(b.x)+0.5-0.5*mod(row,2.0))/1.9,(row+0.5)/3.0);
   body=0.20;
  } else if(drawing<5.5){
   // Sun: rays from the centre between two rings.
   float k=fract(ang*2.5465+0.5)-0.5;
   line=smoothstep(0.16,0.05,abs(k)*(0.4+r*0.9))*smoothstep(0.24,0.32,r)*smoothstep(0.72,0.40,r);
   line=max(line,exp(-sq((r-0.26)/0.025))+exp(-sq((r-0.70)/0.020)));
   cell=vec2(cos(floor(ang*2.5465+0.5)/2.5465),sin(floor(ang*2.5465+0.5)/2.5465))*0.55;
   body=0.10+0.30*exp(-r*r*12.0);
  } else if(drawing>6.5&&drawing<7.5){
   // Cut faces of a crystal, each one with its own light.
   vec2 z=q*2.3;
   vec2 tri=vec2(z.x+z.y*0.5774,z.y*1.1547);
   vec2 ft=fract(tri);
   float upper=step(1.0,ft.x+ft.y);
   vec3 bar=upper>0.5?vec3(1.0-ft.x,1.0-ft.y,ft.x+ft.y-1.0):vec3(ft.x,ft.y,1.0-ft.x-ft.y);
   line=smoothstep(0.07,0.01,min(bar.x,min(bar.y,bar.z)));
   cell=(floor(tri)+0.33+0.33*upper)/2.3;
   body=0.06+0.34*hash(dot(floor(tri),vec2(3.1,17.3))+upper*5.0);
  } else if(drawing>7.5&&drawing<8.5){
   // Flames of the sun, turning around the hero.
   float curl=ang*1.2732+r*2.4-t*2.0;
   float tongue=abs(fract(curl)-0.5)*2.0;
   line=smoothstep(0.30,0.05,abs(tongue-0.5-0.35*sin(r*7.0)))*smoothstep(0.20,0.45,r);
   cell=vec2(cos(floor(curl)),sin(floor(curl)))*0.5;
   body=0.12+0.25*tongue*r;
  } else if(drawing>9.5){
   // Round shields side by side, each with its boss.
   vec2 z=q*2.2;z.x+=0.5*mod(floor(z.y),2.0);
   vec2 o=fract(z)-0.5;float d=length(o);
   line=exp(-sq((d-0.43)/0.035))+smoothstep(0.13,0.09,d)+0.5*smoothstep(0.03,0.0,min(abs(o.x),abs(o.y)))*step(d,0.43);
   cell=floor(z)/2.2;
   body=0.10+0.22*step(d,0.43);
  } else if(drawing>8.5){
   // Layers of the ground, folded.
   float fold=q.y*5.5+0.9*abs(fract(q.x*1.6+0.5)-0.5)*4.0;
   float ly=fract(fold);
   line=smoothstep(0.16,0.02,min(ly,1.0-ly));
   cell=vec2(0.0,floor(fold)/5.5);
   body=0.10+0.18*hash(floor(fold)*3.7)*texture(noise_map,q*vec2(0.9,0.2)).r*2.0;
  } else {
   // Crescents of the spectral pack, turning.
   vec2 m=vec2(cos(t*2.0),sin(t*2.0));
   vec2 z=vec2(q.x*m.x-q.y*m.y,q.x*m.y+q.y*m.x);
   float sect=floor((atan(z.y,z.x)+3.14159)/2.0944);
   float an=(sect+0.5)*2.0944-3.14159;
   vec2 o=vec2(cos(an),sin(an))*0.46;
   float moon=smoothstep(0.27,0.24,length(z-o))*smoothstep(0.21,0.24,length(z-o*1.30));
   line=moon*1.3+0.5*exp(-sq((r-0.18)/0.02));
   cell=o;
   body=0.10+0.12*texture(noise_map,q*0.5+t*0.2).r;
  }
  float h=hash(dot(floor(cell*7.0+0.5),vec2(1.37,7.91)));
  vec2 c=vec2(-0.72,0.0);
  float rim=exp(-sq((r-R)/0.045))+0.55*pow(clamp(r/R,0.0,1.0),5.0)*inside;
  float shine=exp(-sq((length(p-vec2(-0.25,-0.42))-0.10)/0.22))*0.22;
  float wave=exp(-sq((length(p-c)-t*2.6)/0.17))*(1.0-t);
  float hit=exp(-length(p-c)*3.2)*exp(-t*6.0);
  float show=1.0;float hot_=0.0;float fade=1.0;
  if(state<0.5){
   float at_=0.42*(0.5-0.5*cell.y)+0.16*h;
   show=smoothstep(at_,at_+0.05,t);
   hot_=show*(1.0-smoothstep(at_+0.05,at_+0.24,t));
   wave=0.0;hit=0.0;
   fade=1.0-smoothstep(0.66,1.0,t);
  } else if(state<1.5){
   hot_=wave*0.9;
   fade=smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.55,1.0,t));
  } else {
   float gone=0.06+0.20*length(cell-c)+0.12*h;
   show=1.0-smoothstep(gone,gone+0.10,t);
   hot_=smoothstep(gone-0.10,gone,t)*show;
   rim*=1.0-smoothstep(0.10,0.40,t);
   fade=1.0;
  }
  float v=0.78*(line*(0.42+1.1*wave)+body+shine+hot_*0.75+hit*1.6)*inside*show+rim*max(show,0.35*step(state,1.5));
  alpha=inside*show*(0.12+body)*fade;
  rgb=mix(mid,hot,clamp(v*0.55-0.08,0.0,1.0))*v*fade;
 } else if(kind==36){
  // Pressure of a heavy blow: a crescent and speed lines thrown to the right.
  vec2 q=p-vec2(-0.62,0.0);
  float d=length(q);
  float a=atan(q.y,q.x);
  float reach=(1.0-pow(1.0-t,3.0))*1.45;
  float open=smoothstep(1.05,0.35,abs(a));
  float arc=0.0;
  // One, two or three fronts; straight, broken or curled, after the card.
  float bend=mode<8.5?0.0:mode<17.5?0.10*sin(a*(9.0+mode)):0.16*a;
  for(int i=0;i<=int(mod(mode,3.0));i++)arc+=exp(-sq((d+bend-reach+0.20*float(i))/(0.045+0.08*t)))*(1.0-0.25*float(i));
  arc*=open;
  float k=a*(2.0+0.55*mod(mode,13.0))+seed*9.0;
  float ray=smoothstep(0.42,0.05,abs(fract(k)-0.5)*2.0*(0.7+0.9*hash(floor(k))))*smoothstep(0.95,0.55,abs(a));
  ray*=smoothstep(reach,reach-0.10,d)*smoothstep(reach-0.75,reach-0.25,d);
  float v=(arc*1.25+ray*0.85)*(1.0-smoothstep(0.35,1.0,t));
  rgb=mix(mid,hot,clamp(v*0.8,0.0,1.0))*v*1.2;
  alpha=arc*0.15*(1.0-t);
 } else if(kind==37){
  // Two weapons meet: a long star, a cross and a ring of sparks.
  float out_=exp(-t*5.0)*(1.0-smoothstep(0.7,1.0,t));
  float grow=0.45+0.75*(1.0-exp(-t*14.0));
  vec2 q=p/grow;
  float arms=2.0+mod(mode,5.0);
  float kin=floor(mode/5.0+0.01);
  float a=atan(p.y,p.x);
  float rq=length(q);
  float twist=kin<0.5?0.0:kin<1.5?rq*2.6:kin<2.5?0.30*sign(sin(rq*26.0))*smoothstep(0.0,0.2,rq):0.0;
  float sec=6.28318/(arms*2.0);
  float bq=mod(a+twist+0.35,sec)-sec*0.5;
  float across=abs(rq*sin(bq));
  float long_=mod(floor((a+twist+0.35)/sec),2.0);
  float star=exp(-across*34.0)*exp(-rq*(2.3+2.6*long_));
  if(kin>2.5&&kin<3.5)star*=0.35+1.1*step(0.5,fract(rq*7.0-t*3.0));
  if(kin>4.5)star=star*0.7+0.55*exp(-sq((rq-0.30-0.22*cos((a+0.35)*arms))/0.035));
  else if(kin>3.5)star=exp(-abs(across-0.10*rq)*40.0)*exp(-rq*(2.0+2.0*long_));
  float spark=step(0.58,hash(floor(a*9.0)))*exp(-sq((fract(a*9.0)-0.5)*5.0))*exp(-sq((r-t*1.5-0.10)/0.10));
  float v=(star*1.8+exp(-r*r*26.0)*2.0)*out_+spark*(1.0-t)*1.1;
  rgb=mix(mid,hot,clamp(v*0.7,0.0,1.0))*v*1.25;
 } else if(kind==38){
  // Finishing cut: the line crosses the body, opens and goes out.
  float head=smoothstep(0.0,0.16,t)*2.2-1.1;
  float on=smoothstep(head,head-0.10,p.x);
  float lens=max(0.0,1.0-p.x*p.x);
  float open=0.035+0.075*smoothstep(0.14,0.34,t)*(1.0-smoothstep(0.45,1.0,t));
  float y=abs(p.y+0.05*(p.x*p.x-0.5));
  float w=open*lens;
  float edge=exp(-sq((y-w)/0.018))*step(0.02,lens);
  float core=smoothstep(w+0.01,w-0.01,y)*(1.0-smoothstep(0.16,0.30,t));
  float glow_=exp(-y*9.0)*lens;
  float fade=1.0-smoothstep(0.42,1.0,t);
  float tip=exp(-sq((p.x-head)*5.0)-sq(p.y*9.0))*step(t,0.18)*2.0;
  float v=((edge*1.3+core*1.6+glow_*0.55)*on+tip)*fade;
  alpha=smoothstep(w+0.01,w-0.01,y)*on*fade*smoothstep(0.14,0.30,t)*0.90;
  rgb=mix(mid,hot,clamp(v*0.7,0.0,1.0))*v*1.2;
 } else if(kind==39){
  // War axe: it comes turning and stops with the edge on the target.
  float spin=-2.6*(1.0-smoothstep(0.0,0.36,t));
  vec2 b=mat2(vec2(cos(spin),-sin(spin)),vec2(sin(spin),cos(spin)))*p;
  float ax=abs(b.x);
  float head=max(length(vec2(ax-0.12,b.y+0.40))-0.44,max(0.33-length(vec2(ax-0.17,b.y+0.95)),0.33-length(vec2(ax-0.17,b.y-0.15))));
  float steel=smoothstep(0.015,-0.015,head);
  float bevel=smoothstep(-0.11,-0.09,head);
  float shaft=smoothstep(0.012,-0.012,ax-0.045)*step(-0.86,b.y)*step(b.y,0.90);
  float wrap=shaft*step(0.45,b.y)*step(0.5,fract(b.y*13.0));
  float knob=smoothstep(0.02,-0.02,length(b-vec2(0.0,0.90))-0.075)+smoothstep(0.02,-0.02,length(b-vec2(0.0,-0.40))-0.10);
  float shape=clamp(steel+shaft+knob,0.0,1.0);
  float fade=smoothstep(0.0,0.08,t)*(1.0-smoothstep(0.72,1.0,t));
  float lit=steel*(0.42+0.52*bevel+0.10*step(0.0,b.x))*(1.0-0.55*shaft)+shaft*0.26+wrap*0.20+knob*0.60;
  float arc=exp(-sq((length(p-vec2(0.0,0.05))-0.72)/0.13))*smoothstep(0.02,0.16,t)*(1.0-smoothstep(0.30,0.55,t));
  alpha=shape*fade*0.97;
  rgb=ramp(clamp(lit,0.0,1.0))*shape*fade+mid*arc*(1.0-shape)*0.9;
 }
 rgb=max(rgb,vec3(0.0));
 float peak=max(rgb.r,max(rgb.g,rgb.b));
 rgb*=(1.0-exp(-peak*1.35))/max(peak,0.001);
 // Strong light keeps its colour instead of burning to white over the creature.
 rgb*=0.92/max(0.92,max(rgb.r,max(rgb.g,rgb.b)));
 // Layers of light settle on their own colour instead of adding up to white.
 alpha=max(alpha,0.45*max(rgb.r,max(rgb.g,rgb.b)));
 COLOR=vec4(rgb*square*opacity,clamp(alpha*square*opacity,0.0,1.0));
}
"""

# Shared by the hand, the flying cards and the reveal.
const CARD_SHADER="""
shader_type canvas_item;
uniform sampler2D noise_map:repeat_enable,filter_linear;
uniform vec2 card_size=vec2(180.0,268.0);
uniform vec2 origin=vec2(0.0);
uniform float dissolve=0.0;
uniform float sheen=0.0;
uniform vec4 edge:source_color=vec4(1.0);
varying vec2 px;
void vertex(){ px=VERTEX; }
void fragment(){
 if(sheen>0.0){
  float line=(px.x+px.y*0.45)/(card_size.x*1.2);
  float band=smoothstep(0.13,0.0,abs(line-fract(TIME*0.21)*3.4+1.7));
  COLOR.rgb+=vec3(1.0,0.90,0.62)*band*sheen*0.50;
 }
 if(dissolve>0.0){
  float n=texture(noise_map,px/210.0).r*0.75+texture(noise_map,px/70.0).g*0.25;
  float d=n-dissolve*1.12+0.06;
  COLOR.rgb=mix(edge.rgb*1.5,COLOR.rgb,smoothstep(0.02,0.16,d));
  COLOR.a*=smoothstep(0.0,0.025,d);
 }
}
"""

class CardSprite extends Node2D:
 var owner_view: WeakRef
 var card_id=''
 const SIZE=Vector2(240,358)
 func _draw() -> void:
  var view=owner_view.get_ref()
  if view==null or card_id.is_empty():return
  var previous=view.canvas
  view.canvas=self
  view.paint_card(card_id,Rect2(-SIZE/2,SIZE),0,Color.WHITE,true)
  view.canvas=previous

var view_ref: WeakRef
var v:
 get:return view_ref.get_ref()
var ground: Node2D
var top: Node2D
# The numbers are information, not movement: they stay when the effects are off.
var words: Node2D
var shade: ColorRect
var flash_rect: ColorRect
var flash_left=0.0
var flash_strength=0.0
var shader: Shader
var ability_shader: Shader
var signs
var card_shader: Shader
var additive: CanvasItemMaterial
var sprites: Array[Texture2D]=[]
var free_quads: Array[ColorRect]=[]
var quads: Array[Dictionary]=[]
var quad_count=0
var emitters: Array[CPUParticles2D]=[]
var next_emitter=0
var pending: Array[Dictionary]=[]
var flights: Array[Dictionary]=[]
var free_cards: Array[CardSprite]=[]
var shake_left=0.0
var shake_total=0.17
var shake_power=0.0
var zoom_left=0.0
var zoom_power=0.0
var warmed=false

func _init(view) -> void:
 view_ref=weakref(view)
 var host: Control=view.game.art_layer
 ground=Node2D.new();ground.z_index=5;host.add_child(ground)
 top=Node2D.new();top.z_index=110;host.add_child(top)
 words=Node2D.new();words.z_index=110;host.add_child(words)
 shade=ColorRect.new();shade.color=Color.TRANSPARENT;shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;shade.z_index=-1;top.add_child(shade)
 flash_rect=ColorRect.new();flash_rect.color=Color.TRANSPARENT;flash_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE;flash_rect.z_index=3;top.add_child(flash_rect)
 shader=Shader.new();shader.code=SHADER
 ability_shader=Shader.new();ability_shader.code=ABILITY_SHADER
 signs=load("res://scripts/tavern_signatures.gd").new(self)
 card_shader=Shader.new();card_shader.code=CARD_SHADER
 additive=CanvasItemMaterial.new();additive.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
 var sheet=PARTICLES.get_image()
 if sheet.is_compressed():sheet.decompress()
 for i in range(PARTICLES.get_width()/64):sprites.append(ImageTexture.create_from_image(sheet.get_region(Rect2i(i*64,0,64,64))))

static func style_of(style: String) -> String:
 var known: String=STYLE_ALIASES.get(style,style)
 return known if PALETTES.has(known) else 'arcane'

static func tier(amount: int) -> int:
 return 4 if amount>=8 else 3 if amount>=5 else 2 if amount>=3 else 1

func card_material(size: Vector2,id: String) -> ShaderMaterial:
 var material=ShaderMaterial.new()
 material.shader=card_shader
 material.set_shader_parameter('noise_map',NOISE)
 material.set_shader_parameter('card_size',size)
 material.set_shader_parameter('sheen',1.0 if v.game.cards[id].get('legendary',false) else 0.0)
 return material

# ------------------------------------------------------------------ primitives
# When it is an array, every shape asked for is written there (tests compare the cards).
var probe=null

func quad(kind: int,at: Vector2,size: Vector2,seconds: float,style: String,options: Dictionary={}) -> void:
 if probe!=null:probe.append('q%d.%s'%[kind,options.get('mode','')])
 if v.game.reduced_motion:return
 # On a full screen only the drawing of the card itself is shown, not its trimmings.
 if probe==null and kind in TRIMMINGS and crowd()>=CROWDED:return
 var node: ColorRect
 if not free_quads.is_empty():node=free_quads.pop_back()
 elif quad_count<MAX_QUADS:
  node=ColorRect.new()
  node.mouse_filter=Control.MOUSE_FILTER_IGNORE
  var materials=[]
  for code in [shader,ability_shader]:
   var material=ShaderMaterial.new()
   material.shader=code
   material.set_shader_parameter('noise_map',NOISE)
   materials.append(material)
  node.set_meta('materials',materials)
  top.add_child(node)
  quad_count+=1
 elif not quads.is_empty():
  node=quads.pop_front().node
 else:return
 # Columns of light and spirits rise behind the creatures: the cards stay readable.
 var under=kind==23 or options.get('under',false)
 var parent=ground if options.get('ground',false) or under else top
 if node.get_parent()!=parent:node.reparent(parent,false)
 var colors: Array=PALETTES[style]
 node.material=node.get_meta('materials')[1 if kind>=20 else 0]
 if kind>=20:
  node.material.set_shader_parameter('size',size)
  node.material.set_shader_parameter('mode',float(options.get('mode',0)))
  if options.has('card'):
   var card: Dictionary=v.game.cards[options.card]
   var minion=card.kind=='minion'
   var picture: AtlasTexture=v.slice(v.creatures if minion else v.spells,int(card.art),5 if minion else 4,5 if minion else 4)
   var whole=picture.atlas.get_size()
   node.material.set_shader_parameter('art',picture.atlas)
   node.material.set_shader_parameter('region',Vector4(picture.region.position.x/whole.x,picture.region.position.y/whole.y,picture.region.size.x/whole.x,picture.region.size.y/whole.y))
 node.scale=Vector2.ONE
 node.size=size
 node.pivot_offset=size/2
 node.position=at-size/2
 node.z_index=-1 if options.get('behind',false) else 1
 node.rotation=options.get('rotation',0.0)
 node.material.set_shader_parameter('kind',kind)
 node.material.set_shader_parameter('seed',options.get('seed',randf()))
 node.material.set_shader_parameter('opacity',float(options.get('opacity',1.0))*(1.0 if options.get('ground',false) else clampf(1.12-crowd()*0.075,0.42,1.0)))
 node.material.set_shader_parameter('hot',colors[0])
 node.material.set_shader_parameter('mid',colors[1])
 node.material.set_shader_parameter('dark',colors[2])
 node.material.set_shader_parameter('t',0.0)
 node.hide()
 var record=options.duplicate()
 record.merge({'node':node,'age':-float(options.get('delay',0.0)),'seconds':seconds},true)
 quads.append(record)

# Shapes in view or about to be, without the ones on the ground.
const CROWDED=9
const TRIMMINGS=[RING,RAYS,FLARE,DUST,BLOOM]
func crowd() -> int:
 var count=0
 for record in quads:
  if not record.get('ground',false):count+=1
 return count

func emit(kind: int,at: Vector2,color: Color,amount: int,options: Dictionary={}) -> void:
 if probe!=null:probe.append('p%d'%kind)
 if v.game.reduced_motion:return
 var delay=float(options.get('delay',0.0))
 if delay>0:
  var later=options.duplicate();later.erase('delay')
  pending.append({'left':delay,'call':emit.bind(kind,at,color,amount,later)})
  return
 # Sparks thin out while many are flying.
 if probe==null:
  var flying=emitters.filter(func(other):return other.emitting).size()
  amount=maxi(3,int(amount*clampf(1.15-flying*0.13,0.35,1.0)))
 var node: CPUParticles2D
 if emitters.size()<MAX_EMITTERS:
  node=CPUParticles2D.new()
  node.one_shot=true
  node.emitting=false
  node.explosiveness=0.94
  node.finished.connect(node.hide)
  var curve=Curve.new()
  curve.add_point(Vector2(0,1));curve.add_point(Vector2(0.55,0.85));curve.add_point(Vector2(1,0))
  node.scale_amount_curve=curve
  var fade=Gradient.new()
  fade.offsets=PackedFloat32Array([0.0,0.6,1.0])
  fade.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0)])
  node.color_ramp=fade
  top.add_child(node)
  emitters.append(node)
 else:
  node=emitters[next_emitter]
  next_emitter=(next_emitter+1)%MAX_EMITTERS
 var speed=float(options.get('speed',260.0))
 var solid=kind in [LEAF,ROCK,SMOKE,BONE,FEATHER,DROP,SKULL,PLATE]
 node.texture=sprites[kind]
 node.material=null if solid else additive
 if node.amount!=amount:node.amount=amount
 node.position=at
 node.color=color
 node.lifetime=options.get('life',0.7)
 node.direction=options.get('direction',Vector2.UP)
 node.spread=options.get('spread',180.0)
 node.gravity=options.get('gravity',Vector2(0,420))
 node.initial_velocity_min=minf(speed*0.35,speed)
 node.initial_velocity_max=maxf(speed*0.35,speed)
 node.damping_min=absf(speed)*0.5
 node.damping_max=absf(speed)*0.9
 var scale_factor=float(options.get('scale',0.5))
 node.scale_amount_min=scale_factor*0.45
 node.scale_amount_max=scale_factor
 var aligned=kind in [STREAK,SHARD]
 node.particle_flag_align_y=aligned
 # Aligned sprites point along X in the sheet, so they turn a quarter.
 node.angle_min=90.0 if aligned else -180.0
 node.angle_max=90.0 if aligned else 180.0
 node.angular_velocity_min=0.0 if aligned else -260.0
 node.angular_velocity_max=0.0 if aligned else 260.0
 node.emission_shape=CPUParticles2D.EMISSION_SHAPE_SPHERE
 node.emission_sphere_radius=options.get('radius',14.0)
 node.speed_scale=v.game.speed
 node.show()
 node.restart()

func shake(level: int) -> void:
 if v.game.reduced_motion:return
 # Small blows in a row do not keep the table trembling.
 if level<3 and shake_left>0:return
 var strength=float(SHAKE[level-1])
 if shake_left<=0 or strength>=shake_power*(shake_left/shake_total):
  shake_power=strength
  shake_total=SHAKE_SECONDS[level-1]
  shake_left=shake_total
 if level>=3:
  zoom_power=0.018 if level==3 else 0.035
  zoom_left=0.26

func camera_offset() -> Vector2:
 if shake_left<=0 or v.game.reduced_motion:return Vector2.ZERO
 var decay=shake_left/shake_total
 return Vector2(sin(shake_left*121.0),cos(shake_left*97.0))*shake_power*decay*decay

func zoom() -> float:
 if zoom_left<=0 or v.game.reduced_motion:return 1.0
 return 1.0+zoom_power*pow(zoom_left/0.26,2)

func flash(color: Color,strength: float) -> void:
 if v.game.reduced_motion or strength*0.5<flash_strength*flash_left/0.16:return
 flash_rect.color=color
 # A veil of colour, never a white screen.
 flash_strength=strength*0.5
 flash_left=0.16

func later(seconds: float,call: Callable) -> void:
 if seconds<=0:call.call()
 else:pending.append({'left':seconds,'call':call})

# ------------------------------------------------------------------ recipes
func blast(raw_style: String,level: int,at: Vector2,delay=0.0,direction=Vector2.ZERO) -> void:
 if v.game.reduced_motion:return
 later(delay,explode.bind(style_of(raw_style),level,at,direction))

func explode(style: String,level: int,at: Vector2,direction: Vector2) -> void:
 var i=level-1
 var size: float=BLAST_SIZE[i]
 var life: float=BLAST_SECONDS[i]
 var colors: Array=PALETTES[style]
 quad(FLARE,at,Vector2.ONE*size*1.15,0.20+0.05*i,style)
 var turn=0.0
 if style in ['steel','bite'] and direction!=Vector2.ZERO:turn=direction.angle()+PI/2+randf_range(-0.35,0.35)
 quad(CORE[style],at,Vector2.ONE*size,life,style,{'rotation':turn})
 if style=='lightning':
  var reach=320.0+110.0*i
  for strike in range(1+int(level>=3)):
   quad(BOLT,at-Vector2(0,reach/2-12),Vector2(150+40*i,reach),0.34+0.08*i,style,{'delay':strike*0.07})
 if style in ['steel','bite'] and level>=2:quad(DUST,at,Vector2.ONE*size*0.8,life,'earth',{'opacity':0.6})
 if level>=2:quad(RING,at,Vector2.ONE*size*1.25,0.34+0.08*i,style)
 if level>=3:
  quad(CRACKS,at,Vector2(size*1.05,size*0.85),1.9,style if style!='steel' else 'earth',{'ground':true})
  if style!='fire':quad(FIRE if style=='lightning' else RING,at,Vector2.ONE*size*(0.75 if style=='lightning' else 1.7),0.55,style,{'delay':0.06,'opacity':0.7})
 if level==4:
  quad(RING,at,Vector2.ONE*size*2.0,0.62,style,{'delay':0.07})
  quad(RAYS,at,Vector2.ONE*size*1.5,0.55,style)
 var count: int=DEBRIS_COUNT[i]
 var kind: int=DEBRIS[style]
 var tint: Color=colors[1].lerp(colors[0],0.35)
 var speed=230.0+130.0*i
 match kind:
  EMBER:
   emit(EMBER,at,tint,count,{'speed':speed,'scale':0.34+0.09*i,'gravity':Vector2(0,-90),'life':0.8+0.1*i})
   emit(STREAK,at,colors[0],count,{'speed':speed*1.7,'scale':0.65+0.12*i,'life':0.42+0.06*i})
   if level>=3:emit(SMOKE,at,Color(0.14,0.10,0.10,0.62),7,{'speed':110,'scale':2.2+0.6*i,'gravity':Vector2(0,-120),'life':1.25})
  SHARD:emit(SHARD,at,tint,count,{'speed':speed*1.25,'scale':0.48+0.12*i,'life':0.62+0.08*i,'gravity':Vector2(0,620)})
  STREAK:emit(STREAK,at,tint,count,{'speed':speed*1.6,'scale':0.62+0.14*i,'life':0.36+0.06*i,'direction':direction if direction!=Vector2.ZERO else Vector2.UP,'spread':70.0 if direction!=Vector2.ZERO else 180.0})
  SMOKE:
   emit(SMOKE,at,Color(0.20,0.06,0.33,0.70),mini(count,14),{'speed':speed*0.6,'scale':1.3+0.35*i,'gravity':Vector2(0,-60),'life':0.95})
   emit(STAR,at,tint,count,{'speed':speed,'scale':0.32,'gravity':Vector2.ZERO})
  ROCK:emit(ROCK,at,Color(0.86,0.72,0.56),count,{'speed':speed*1.2,'scale':0.32+0.10*i,'gravity':Vector2(0,900),'life':0.75})
  LEAF:emit(LEAF,at,tint,count,{'speed':speed,'scale':0.36+0.06*i,'gravity':Vector2(0,170),'life':0.95})
  _:emit(kind,at,tint,count,{'speed':speed,'scale':0.36+0.07*i,'gravity':Vector2(0,60)})
 shake(level)
 if level>=3:flash(colors[1].lerp(Color.WHITE,0.35),0.22 if level==3 else 0.42)

func comet(style: String,action: Dictionary,from: Vector2,to: Vector2,size: float,options: Dictionary={}) -> void:
 var record={'action':action,'from':from,'to':to,'arc':options.get('arc',60.0),'begin':options.get('begin',0.10),'finish':action.impact}
 quad(COMET,from,Vector2(size*1.9,size),9.0,style_of(style),record)

func fly_card(action: Dictionary) -> void:
 if v.game.reduced_motion or not v.game.cards.has(action.id):return
 var card: CardSprite
 if free_cards.is_empty():
  card=CardSprite.new()
  card.owner_view=weakref(v)
  card.z_index=0
  top.add_child(card)
 else:card=free_cards.pop_back()
 card.card_id=action.id
 card.material=card_material(CardSprite.SIZE,action.id)
 card.material.set_shader_parameter('edge',PALETTES[style_of(action.get('fx',action.element))][1])
 card.queue_redraw()
 card.hide()
 flights.append({'node':card,'action':action,'burned':false})
 signs.emerge(action.id,card,action)

# Called when an action is scheduled: from the gesture to the contact.
func cast(action: Dictionary) -> void:
 if v.game.reduced_motion or not action.has('impact'):return
 var id: String=action.get('id','')
 if action.kind=='attack':
  signs.attack(action)
  var uid=int(action.target.get('uid',-1))
  if v.unit_views.has(uid):
   signs.brace(v.unit_views[uid].unit.id,v.unit_views[uid].rect,(action.destination-action.origin).normalized(),action.impact*0.45,v.unit_views[uid].unit.shield)
  elif action.target.get('hero',false) and v.game.rules.players[int(action.target.side)].armor>0:
   signs.guard_hero(action.destination,(action.destination-action.origin).normalized(),action.impact*0.4)
  return
 if action.kind=='power':
  signs.spell(action)
  return
 fly_card(action)
 if action.get('card_kind','')=='minion':
  signs.herald(id,action.destination,action.impact)
  if v.game.cards[id].get('legendary',false):
   quad(RAYS,Vector2(v.layout.w/2,v.layout.h*0.42),Vector2.ONE*v.layout.w*1.25,action.impact*0.95,'gold',{'delay':0.08,'behind':true})
 else:signs.spell(action)

func hero_at(side: int) -> Vector2:
 return (v.layout.player_hero if side==0 else v.layout.enemy_hero).get_center()

func enemy_points(side: int) -> Array:
 var points=[]
 for uid in v.unit_views:
  if v.unit_views[uid].side!=side:points.append(v.unit_views[uid].rect.get_center())
 if points.is_empty():points=[Vector2(v.layout.w/2,v.layout.enemy_row if side==0 else v.layout.player_row)]
 return points

# Called once per rules event, with the board position already resolved.
# cause is the ability announced just before the event; victim is the card that was hit.
func react(event: Dictionary,at: Vector2,action: Dictionary,index: int,direction: Vector2,cause: Dictionary={},victim='') -> void:
 if v.game.reduced_motion:return
 v.stage.touched(event,at,action,cause,index)
 var amount=int(event.get('amount',0))
 var blow=event.kind in ['damage','shield_break']
 if event.kind=='guard':
  if event.perfect:signs.parry(victim,at,direction)
  return
 if event.kind=='haste':
  signs.hasten(at,index)
  return
 if action.get('kind','') in ['awaken','storm'] and event.kind!='shield_break':
  if signs.awaken_touch(action.id,event.kind,at,index):
   if blow and not victim.is_empty():signs.hurt(victim,at,amount)
   return
 if event.kind=='damage' and int(event.get('modifier',0))!=0:signs.affinity(event,at,victim,direction)
 if not cause.is_empty() and signs.reach(cause.id,event.kind,cause.at,at,amount,index):
  if blow:
   shake(tier(amount))
   if not victim.is_empty():signs.hurt(victim,at,amount)
  if event.kind!='shield_break':return
 elif blow and action.get('kind','')=='attack' and cause.get('id','') not in ['ember_spark']:
  if event.target.side!=action.side:signs.strike(action,at,maxi(amount,2))
  else:
   # The answer lands where the bodies met, not on the empty slot of the attacker.
   var melee: bool=signs.sheet(action.id).move not in ['breath','cast','root']
   if melee:at=action.destination+direction*signs.unit_size().y*0.42
   signs.counter(action.get('defender',''),at,amount,-direction)
   if melee and event.kind=='damage':signs.clash(action.id,at,amount)
   shake(1)
  if not victim.is_empty():signs.hurt(victim,at,amount)
  if event.kind=='damage':return
 elif action.get('kind','') in ['card','power'] and signs.touch(action,event.kind,at,amount,index):
  if blow and not victim.is_empty():signs.hurt(victim,at,amount)
  if event.kind!='shield_break':return
 elif blow and action.has('kind'):
  blast(event.get('fx',event.get('element',action.get('fx','arcane'))),4 if action.get('id','')=='solar' else tier(amount),at,0.075*index,direction)
  if not victim.is_empty():signs.hurt(victim,at,amount)
  if event.kind=='damage':return
 var style=style_of(event.get('fx',event.get('element',action.get('fx',action.get('element','wind')))))
 match event.kind:
  'heal':
   quad(BLOOM,at,Vector2.ONE*240,0.75,'heal')
   emit(CROSS,at,Color('8dffbd'),10,{'speed':120,'gravity':Vector2(0,-240),'life':0.95,'scale':0.42,'radius':46.0})
  'shield_gain':signs.raise_dome(victim if signs.Recipes.DOME_DRAWING.has(victim) else 'knight',at)
  'blocked':signs.deflect(at,direction,v.game.rules.players[int(event.target.side)].armor<=0)
  'armor':
   signs.arm_hero(str(cause.id) if not cause.is_empty() else str(action.get('id','')),at)
  'shield_break':
   signs.shatter(victim,at,direction)
  'buff':
   quad(RAYS,at,Vector2.ONE*280,0.70,'gold')
   emit(STREAK,at+Vector2(0,60),Color('ffdf86'),12,{'speed':420,'direction':Vector2.UP,'spread':18.0,'gravity':Vector2.ZERO,'scale':0.62,'life':0.55,'radius':48.0})
  'debuff':
   quad(BLOOM,at,Vector2.ONE*230,0.70,'nature')
   emit(LEAF,at,Color('9be35c'),12,{'speed':210,'gravity':Vector2(0,220),'scale':0.38})
  'freeze':signs.prison(at)
  'stun':
   quad(RING,at,Vector2.ONE*230,0.45,'gold')
   emit(STAR,at-Vector2(0,70),Color('ffe37a'),8,{'speed':130,'gravity':Vector2.ZERO,'scale':0.48,'life':0.9})
  'destroy':explode('dark',3,at,Vector2.ZERO)
  'mana':
   quad(FLARE,at,Vector2.ONE*200,0.40,'ice')
   emit(STAR,at,Color('8fdcff'),10,{'speed':170,'gravity':Vector2(0,-160),'scale':0.40})
  'insight':
   quad(ARCANE,at,Vector2.ONE*320,0.85,'arcane')
   emit(STAR,at,Color('d7bcff'),16,{'speed':240,'gravity':Vector2(0,-120),'scale':0.42,'life':0.9})
  'resonance':signs.combo(str(event.element),int(event.side))
  'death':
   quad(DUST,at,Vector2.ONE*230,0.70,'earth',{'opacity':0.75})
   emit(STAR,at,Color('f1dcff'),7,{'speed':90,'gravity':Vector2(0,-210),'scale':0.36,'life':1.0})
   if v.game.cards[event.id].get('legendary',false):explode(style,4,at,Vector2.ZERO)

func landed(id: String,at: Vector2) -> void:
 if v.game.reduced_motion:return
 signs.arrive(id,at)
 v.stage.landed(id,at)

func ability(id: String,at: Vector2,side: int) -> void:
 if v.game.reduced_motion:return
 signs.ability(id,at,side)
 v.stage.ability(id,at)

# ------------------------------------------------------------------ clock
func tick(delta: float) -> void:
 if delta<=0:return
 shake_left=maxf(0,shake_left-delta)
 zoom_left=maxf(0,zoom_left-delta)
 flash_left=maxf(0,flash_left-delta)
 var calls=[]
 for entry in pending:
  entry.left-=delta
  if entry.left<=0:calls.append(entry)
 pending=pending.filter(func(entry):return entry.left>0)
 for entry in calls:entry.call.call()

func advance(delta: float) -> void:
 var layout: Dictionary=v.layout
 if layout.is_empty():return
 var bounds=Vector2(layout.w,layout.h)
 # Panels and the card reader stay readable above every effect.
 var visible: bool=v.game.screen=='battle' and (v.game.panel.is_empty() or v.falling()) and v.game.inspect_id.is_empty()
 words.visible=visible
 visible=visible and not v.game.reduced_motion
 top.visible=visible
 ground.visible=visible
 flash_rect.position=-bounds*0.2;flash_rect.size=bounds*1.4
 flash_rect.color.a=flash_strength*flash_left/0.16
 for i in range(quads.size()-1,-1,-1):
  var record=quads[i]
  record.age+=delta
  var node: ColorRect=record.node
  var t: float=record.age/record.seconds
  var finished=t>=1.0
  if record.has('action'):
   var action: Dictionary=record.action
   var age: float=v.visual_action_age(action)
   var travel=clampf((age-record.begin)/(record.finish-record.begin),0,1)
   finished=action.resolved or age>=action.duration or v.game.active_actions.find(action)<0
   var ease_in=travel*travel*(1.7-0.7*travel)
   var at=arc_point(record,ease_in)
   var ahead=arc_point(record,minf(1.0,ease_in+0.02))
   node.position=at-node.size/2
   if ahead.distance_squared_to(at)>0.01:node.rotation=(ahead-at).angle()
   node.visible=travel>0.0 and not finished
   t=fmod(age*1.4,1.0)
  else:
   node.visible=record.age>=0 and not finished
   if record.has('from') and node.visible:
    # Falls hit exactly on the contact; everything else travels evenly.
    var travel=pow(clampf(record.age/record.fall,0,1),3) if record.has('fall') else clampf(t*1.15,0,1)
    node.position=(record.from.lerp(record.to,travel)-Vector2(0,sin(travel*PI)*float(record.get('arc',0.0))))-node.size/2
   if record.has('follow'):
    var card: Node2D=record.follow
    # The flight shows its card one step after the first frame.
    var gone: bool=record.action_end.resolved or (record.age>0.10 and not card.visible)
    if gone:finished=true
    var lift=Vector2(0,float(record.get('rise',0.0))*clampf(t,0,1))
    node.position=card.position+(Vector2(record.offset)+lift)*card.scale.y-node.size/2
    node.rotation=card.rotation
    node.visible=node.visible and not gone
    node.scale=Vector2(maxf(0.08,card.scale.x),card.scale.y)*(1.0+float(record.get('grow',0.0))*clampf(t,0,1))
   elif record.has('grow'):node.scale=Vector2.ONE*(1.0+float(record.grow)*clampf(t,0,1))
  if finished:
   node.hide()
   quads.remove_at(i)
   free_quads.append(node)
  elif node.visible:node.material.set_shader_parameter('t',clampf(t,0,1))
 advance_flights(bounds)
 leak_held_card(delta)

# While a card is held or raised, traces of its ability escape from the picture.
const LEAK_SECONDS=0.17
var leak_wait=0.0
func leak_held_card(delta: float) -> void:
 var id=''
 var rect: Rect2
 if v.game.drag.get('kind','')=='card':
  id=v.game.drag.id
  rect=v.held_card_rect()
 elif v.game.selected_card>=0 and v.game.selected_card<v.hand_views.size():
  id=v.hand_views[v.game.selected_card].id
  rect=v.hand_views[v.game.selected_card].rect
 if id.is_empty() or not top.visible:
  leak_wait=0.0
  return
 leak_wait-=delta
 if leak_wait>0:return
 leak_wait=LEAK_SECONDS
 signs.leak(id,rect,3)

func arc_point(record: Dictionary,t: float) -> Vector2:
 return record.from.lerp(record.to,t)-Vector2(0,sin(t*PI)*float(record.arc))

func advance_flights(bounds: Vector2) -> void:
 var dim=0.0
 for i in range(flights.size()-1,-1,-1):
  var flight=flights[i]
  var action: Dictionary=flight.action
  var node: CardSprite=flight.node
  var age: float=v.visual_action_age(action)
  var alive: bool=v.game.active_actions.find(action)>=0 and (not action.resolved or action.card_kind=='spell') and age<action.duration
  if not alive:
   node.hide()
   flights.remove_at(i)
   free_cards.append(node)
   continue
  node.show()
  var minion: bool=action.card_kind=='minion'
  var legendary: bool=v.game.cards[action.id].get('legendary',false)
  var origin: Vector2=action.origin
  var unit=age/float(action.impact)
  if minion:
   var stage=action.destination-Vector2(0,120 if action.side==0 else -70)
   var peak=0.92
   if legendary:
    stage=Vector2(bounds.x/2,bounds.y*0.42)
    peak=minf(1.75,bounds.y*0.52/CardSprite.SIZE.y)
    dim=maxf(dim,smoothstep(0.02,0.16,unit)*(1.0-smoothstep(0.80,1.0,unit))*0.62)
   var rise=smoothstep(0.0,0.24 if legendary else 0.46,unit)
   var slam=pow(clampf((unit-(0.80 if legendary else 0.68))/(0.20 if legendary else 0.32),0,1),3)
   node.position=origin.lerp(stage,rise).lerp(action.destination,slam)
   var landed_scale=float(v.layout.slot_sizes[action.side].x)/CardSprite.SIZE.x
   var factor=lerpf(lerpf(0.62,peak,rise),landed_scale,slam)
   # A narrow horizontal turn reads as the card flipping in the air.
   var spin=1.0 if unit>0.42 else absf(cos(unit/0.42*PI))
   node.scale=Vector2(factor*maxf(0.08,spin),factor*(1.0+0.10*sin(slam*PI)))
   node.rotation=sin(unit*PI)*0.10*(1 if origin.x<action.destination.x else -1)
   node.modulate.a=smoothstep(0.0,0.06,unit)
   node.material.set_shader_parameter('dissolve',0.0)
  else:
   # The rival's spell stays longer on the left so the play can be read.
   var rival=int(action.side)==1
   var stage=Vector2(minf(origin.x,bounds.x-150),bounds.y*0.66) if not rival else Vector2(bounds.x*0.17,bounds.y*0.43)
   stage.x=maxf(stage.x,150)
   var rise=smoothstep(0.0,0.12,age)
   node.position=origin.lerp(stage,rise)
   node.scale=Vector2.ONE*lerpf(0.55,0.92 if rival else 1.0,rise)
   node.rotation=0.0
   node.modulate.a=smoothstep(0.0,0.05,age)
   var begin=0.72 if rival else 0.13
   var burn=smoothstep(begin,begin+0.36,age)
   node.material.set_shader_parameter('dissolve',burn)
   if burn>0 and not flight.burned:
    flight.burned=true
    var style=style_of(action.get('fx',action.element))
    emit(DEBRIS[style],stage,PALETTES[style][1],18,{'speed':170,'gravity':Vector2(0,-240),'scale':0.42,'life':0.75,'radius':80.0})
   if burn>=1.0:node.hide()
 shade.position=-bounds*0.2;shade.size=bounds*1.4
 shade.color=Color(0.02,0.01,0.05,dim)

# Draws each branch once behind the arena so the first cast has no hitch.
func warm_up() -> void:
 if warmed or v.game.reduced_motion:return
 warmed=true
 for kind in [FIRE,29]:quad(kind,Vector2(4,4),Vector2(6,6),0.12,'fire',{'opacity':0.01})

func clear() -> void:
 for record in quads:
  record.node.hide()
  free_quads.append(record.node)
 quads.clear()
 pending.clear()
 for flight in flights:
  flight.node.hide()
  free_cards.append(flight.node)
 flights.clear()
 for node in emitters:
  node.emitting=false
  node.hide()
 shake_left=0.0;zoom_left=0.0;flash_left=0.0
 shade.color=Color.TRANSPARENT
