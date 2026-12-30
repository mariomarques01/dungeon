extends Node2D
# The living stage: the table and the room take part in every card.
# Marks stay on the table after the blow, the air of the room changes during the great
# moments, the painted table ripples, and the torches answer to the elements.
# It lies below the creatures, so nothing here can hide a number or a card.

const NOISE=preload("res://tavern_assets/premium/noise.png")
const Vfx=preload("res://scripts/tavern_vfx.gd")
enum {SCORCH,FROST,CRACK,GROWTH,STAIN,BURN,HALLOW,PUDDLE}
enum {FLAMES,CREEP,VINES,STORM,VOID,SHAFTS,QUAKE}
enum {CALM,FLARE,OUT}
# Few and short traces: the board has to be read at a glance.
const MAX_MARKS=4
const MARK_SECONDS=3.6
# Below about 36 frames per second the room gives up its costliest layers.
const SLOW_FRAME=1.0/36.0
const LIGHT_MARKS=2

# What each tone of the choreography leaves on the table.
const TONE_MARK={
 'fire':SCORCH,'amber':SCORCH,'holyfire':SCORCH,'ice':FROST,'lightning':BURN,'arcane':STAIN,'dark':STAIN,'star':STAIN,
 'nature':GROWTH,'moss':GROWTH,'blossom':GROWTH,'heal':GROWTH,'gold':HALLOW,'earth':CRACK,'steel':CRACK,'bone':CRACK,
 'venom':PUDDLE,'tide':PUDDLE,'bite':CRACK,'ruin':CRACK,'spirit':FROST,
}
# mark and tone: trace on each victim. air: the room around the table. torch: the two flames.
# wave: strength of the ripple. swirl: the table turns into the target. fall: what the ceiling drops.
const SPELLS={
 'fireball':{'mark':SCORCH,'tone':'fire','torch':FLARE,'wave':1.0},
 'meteor':{'mark':SCORCH,'tone':'fire','torch':FLARE,'wave':1.5,'air':FLAMES,'fall':'ember'},
 'bolt':{'mark':BURN,'tone':'lightning','torch':OUT,'wave':0.7},
 'tide':{'mark':PUDDLE,'tone':'tide','torch':OUT,'wave':1.7},
 'frost':{'mark':FROST,'tone':'ice','torch':OUT,'wave':0.5},
 'blizzard':{'mark':FROST,'tone':'ice','torch':OUT,'air':CREEP,'fall':'snow'},
 'missiles':{'mark':STAIN,'tone':'arcane','wave':0.4},
 'healing':{'mark':GROWTH,'tone':'blossom','torch':FLARE},
 'blessing':{'mark':HALLOW,'tone':'gold','torch':FLARE,'air':SHAFTS},
 'roots':{'mark':GROWTH,'tone':'nature','wave':0.6,'air':VINES},
 'pack':{'from':1,'mark':FROST,'tone':'spirit','torch':OUT,'air':SHAFTS},
 'barrier':{'mark':HALLOW,'tone':'gold','torch':FLARE,'wave':0.5},
 'vortex':{'mark':STAIN,'tone':'dark','torch':OUT,'air':VOID,'swirl':1.0},
 'rune_blade':{'mark':CRACK,'tone':'ruin','torch':FLARE,'wave':0.9},
 'wisdom':{'from':2,'mark':STAIN,'tone':'arcane','air':SHAFTS},
 'crystal':{'mark':FROST,'tone':'ice','wave':0.4},
 'solar':{'from':5,'mark':SCORCH,'tone':'amber','torch':FLARE,'wave':1.8,'air':SHAFTS,'fall':'ember'},
 'power':{'mark':SCORCH,'tone':'fire'},
}
const ABILITIES={
 'firelord':{'from':1,'tone':'fire','torch':FLARE,'wave':0.8,'air':FLAMES},
 'demon':{'from':2,'tone':'fire','torch':FLARE,'wave':1.8,'air':FLAMES,'fall':'ember'},
 'dragon':{'from':3,'tone':'amber','torch':FLARE,'wave':1.6,'air':FLAMES},
 'wyrm':{'from':1,'tone':'ice','torch':OUT,'wave':0.8,'air':CREEP,'fall':'snow'},
 'phoenix':{'from':3,'tone':'holyfire','torch':FLARE,'wave':1.4,'air':SHAFTS},
 'archmage':{'tone':'star','torch':OUT,'wave':0.7},
 'gryphon':{'from':1,'tone':'lightning','torch':OUT,'wave':0.6,'air':STORM},
 'necro':{'from':1,'tone':'dark','torch':OUT,'air':VOID},
 'golem':{'tone':'earth','wave':1.4,'air':QUAKE,'fall':'stone'},
 'knight':{'from':4,'tone':'gold','torch':FLARE,'air':SHAFTS},
 'treant':{'from':1,'tone':'nature','air':VINES},
 'saboteur':{'tone':'lightning','torch':OUT,'wave':0.4},
 'sentinel':{'tone':'ice','wave':0.9},
 'warlord':{'tone':'bite','torch':FLARE,'wave':1.2},
}
# The heroes awaken: each one changes the room in its own way.
const AWAKENINGS={
 'elyra':{'from':7,'tone':'holyfire','torch':FLARE,'wave':1.4,'air':SHAFTS},
 'brasa':{'from':4,'tone':'fire','torch':FLARE,'wave':1.8,'air':FLAMES,'fall':'ember'},
 'musgar':{'from':3,'tone':'nature','torch':FLARE,'wave':0.8,'air':VINES},
 'granito':{'from':2,'tone':'earth','wave':2.2,'air':QUAKE,'fall':'stone'},
 'zefira':{'from':3,'tone':'lightning','torch':OUT,'wave':1.0,'air':STORM},
 'nevia':{'from':3,'tone':'ice','torch':OUT,'wave':0.7,'air':CREEP,'fall':'snow'},
 'malgruk':{'from':3,'tone':'dark','torch':OUT,'wave':1.2,'air':VOID},
}
# Matter that ends another when both meet on the same spot.
const QUENCH={SCORCH:[FROST,GROWTH,PUDDLE],FROST:[SCORCH,PUDDLE],GROWTH:[SCORCH,CRACK]}

const MARK_SHADER="""
shader_type canvas_item;
render_mode blend_premul_alpha,unshaded;
uniform sampler2D noise_map:repeat_enable,filter_linear;
uniform int kind=0;
uniform float age=0.0;
uniform float fade=1.0;
uniform float seed=0.0;
uniform float variant=0.0;
uniform vec3 hot:source_color=vec3(1.0);
uniform vec3 mid:source_color=vec3(1.0);
uniform vec3 dark:source_color=vec3(0.0);
float sq(float x){ return x*x; }
void fragment(){
 vec2 p=(UV-0.5)*2.0;
 float r=length(p);
 float a=atan(p.y,p.x);
 vec4 n=texture(noise_map,p*0.36+seed);
 vec4 m=texture(noise_map,p*0.95-seed);
 float rim=smoothstep(1.0,0.90,r);
 float birth=1.0-exp(-age*7.0);
 vec3 rgb=vec3(0.0);
 float alpha=0.0;
 // Jagged rays shared by the cracked and the lightning-burnt table.
 // Every card writes its own drawing: number of rays, how much they bend, outline.
 float arms=3.0+mod(variant,7.0);
 float curl=floor(variant/7.0);
 p*=1.0+0.10*sin(a*(2.0+mod(variant,5.0))+variant);r=length(p);
 float bent=a+(texture(noise_map,vec2(r*0.55+seed,a*0.16)).r-0.5)*(0.5+0.4*curl)+r*(curl-2.5)*0.35;
 float turns=arms/6.28318;
 float sector=fract(bent*turns+seed)-0.5;
 float reach=0.55+0.45*fract(sin(floor(bent*turns+seed)*53.7)*917.3);
 float ray=smoothstep(0.050*(1.15-r)+0.006,0.0,abs(sector)*r*0.72)*smoothstep(reach*birth,reach*birth-0.18,r);
 if(kind==0){
  float burn=smoothstep(0.98,0.38,r+(n.r-0.5)*1.05+0.10*cos(a*arms+curl))*birth;
  float vein=smoothstep(0.075,0.0,abs(m.g-0.5))*smoothstep(0.92,0.25,r);
  float heat=exp(-age*0.50)*(0.72+0.28*sin(age*5.0+n.b*14.0));
  alpha=burn*0.80;
  rgb=vec3(0.035,0.016,0.012)*alpha+mix(mid,hot,heat*0.5)*(vein*heat*1.25+burn*exp(-age*3.2)*0.55)*burn;
 } else if(kind==1){
  float needles=abs(fract(a*arms*0.31831+n.g*1.2)-0.5);
  float grow=0.15+0.85*(1.0-exp(-age*3.0));
  float ice=smoothstep(grow,grow-0.34,r+needles*0.42+(n.r-0.5)*0.45);
  float vein=smoothstep(0.055,0.0,abs(m.r-0.5));
  alpha=ice*0.50;
  rgb=mix(mid,hot,0.45+0.55*vein)*ice*(0.44+0.42*vein);
  rgb+=hot*step(0.80,m.b)*ice*(0.35+0.35*sin(age*4.0+n.g*40.0));
 } else if(kind==2){
  float dent=smoothstep(0.72,0.0,r)*birth;
  float lip=smoothstep(0.050*(1.15-r)+0.006,0.0,abs(sector-0.035)*r*0.72)*smoothstep(reach*birth,reach*birth-0.18,r);
  float core=smoothstep(0.26,0.06,r+(n.r-0.5)*0.35);
  alpha=max(ray*0.94,max(core*0.72,dent*0.30));
  rgb=mid*(lip*(1.0-ray)*0.42)+dark*core*0.10;
 } else if(kind==3){
  float grow=0.12+0.88*(1.0-exp(-age*2.0));
  float moss=smoothstep(0.42,0.60,n.r+0.40-r*0.50)*smoothstep(grow,grow-0.25,r);
  vec2 cell=p*(3.2+0.35*mod(variant,6.0))+n.gb*0.6;vec2 id=floor(cell);
  float pick=fract(sin(dot(id,vec2(12.98,78.23))+seed*9.0)*4375.5);
  vec2 f=fract(cell)-0.5;float leaf=0.24+0.08*cos(atan(f.y,f.x)*5.0);
  float open=smoothstep(0.4+pick,0.9+pick,age);
  float flower=step(0.70,pick)*smoothstep(leaf*open+0.02,leaf*open-0.03,length(f))*open*smoothstep(0.95,0.7,r);
  alpha=max(moss*0.62,flower*0.92);
  rgb=mix(dark,mid,0.18+0.62*m.g)*moss*0.62*(1.0-flower)+mix(mid,hot,smoothstep(0.02,0.14,length(f)))*flower*0.92;
 } else if(kind==4){
  float arms=0.5+0.5*cos(a*arms+r*(4.0+2.0*curl)-age*1.1+n.r*3.0);
  float body=smoothstep(0.95,0.30,r+(n.r-0.5)*0.55)*birth;
  float ring=exp(-sq((r-0.66)/0.035))+0.6*exp(-sq((r-0.50)/0.018));
  float tick=step(0.62,fract(a*arms*0.31831+age*0.05));
  alpha=body*0.55;
  rgb=dark*body*0.24+mid*(arms*body*0.30+ring*(0.25+0.5*tick)*birth)*(0.65+0.35*sin(age*2.4));
 } else if(kind==5){
  float char_=smoothstep(0.85,0.10,r+(n.r-0.5)*0.6)*birth;
  float live=exp(-age*1.1)*(0.6+0.4*step(0.35,fract(age*7.0+n.b*3.0)));
  float fine=smoothstep(0.035,0.0,abs(m.r-0.5))*smoothstep(0.95,0.35,r);
  alpha=max(ray*0.85,char_*0.50);
  rgb=vec3(0.03,0.02,0.05)*alpha+mix(mid,hot,0.5)*(ray*1.2+fine*0.8)*live;
 } else if(kind==6){
  float rings=exp(-sq((r-0.80)/0.020))+exp(-sq((r-0.70)/0.010))+0.8*exp(-sq((r-0.34)/0.014));
  float beams=pow(0.5+0.5*cos(a*(arms+3.0)),18.0)*smoothstep(0.32,0.38,r)*smoothstep(0.72,0.66,r);
  float glow=exp(-r*r*3.6);
  float beat=0.70+0.30*sin(age*2.1);
  rgb=(mix(mid,hot,0.35)*(rings*0.62+beams*0.55)+mid*glow*0.26)*birth*beat;
  alpha=glow*0.10*birth;
 } else {
  float pool=smoothstep(0.90,0.80,r+(n.r-0.5)*0.85+0.35*exp(-age*2.2));
  float edge=pool*smoothstep(0.66,0.88,r+(n.r-0.5)*0.85);
  vec2 cell=p*(4.0+0.5*mod(variant,5.0));vec2 id=floor(cell);
  float pick=fract(sin(dot(id,vec2(39.3,11.1))+seed*7.0)*2431.7);
  float size=0.34*fract(age*0.55+pick);
  float bubble=smoothstep(0.05,0.0,abs(length(fract(cell)-0.5)-size))*(1.0-size*2.4)*pool;
  alpha=pool*0.66;
  rgb=mix(dark,mid,0.30+0.42*m.g)*alpha+hot*(edge*0.30+bubble*0.75);
 }
 COLOR=vec4(rgb,clamp(alpha,0.0,1.0))*rim*fade;
}
"""

const AIR_SHADER="""
shader_type canvas_item;
render_mode blend_premul_alpha,unshaded;
uniform sampler2D noise_map:repeat_enable,filter_linear;
uniform int kind=0;
uniform float t=0.0;
uniform float age=0.0;
uniform float aspect=1.0;
uniform float seed=0.0;
uniform float variant=0.0;
uniform vec3 hot:source_color=vec3(1.0);
uniform vec3 mid:source_color=vec3(1.0);
uniform vec3 dark:source_color=vec3(0.0);
float sq(float x){ return x*x; }
void fragment(){
 // Distances in units of the shorter side: borders are as thick in both orientations.
 vec2 span=vec2(1.0,aspect)/min(1.0,aspect);
 vec2 p=UV*span;
 float env=smoothstep(0.0,0.16,t)*(1.0-smoothstep(0.62,1.0,t));
 float side=min(p.x,span.x-p.x);
 float ends=min(p.y,span.y-p.y);
 float d=min(side,ends);
 vec3 rgb=vec3(0.0);
 float alpha=0.0;
 if(kind==0){
  float n=texture(noise_map,vec2(p.x*1.5+seed,p.y*0.9+age*0.75)).r*0.62+texture(noise_map,vec2(p.x*3.1,p.y*1.7+age*1.35)).g*0.38;
  // 0 falls from above, 1 rises from the floor, 2 closes on every side, 3 sweeps across.
  float near=min(side,span.y-p.y);
  if(variant<0.5)near=p.y+0.10*sin(p.x*9.0+seed*7.0);
  else if(variant<1.5)near=span.y-p.y;
  else if(variant<2.5)near=d;
  else near=min(abs(p.x-span.x*(t*1.5-0.15))*0.8+0.02,span.y-p.y);
  float h=clamp(1.0-near/(0.24*env+0.001)+(n-0.5)*1.7,0.0,1.0)*env;
  rgb=(h<0.6?mix(dark,mid,h/0.6):mix(mid,hot,(h-0.6)*1.6))*h*0.86;
  rgb+=mid*exp(-near*4.2)*0.22*env;
  alpha=h*0.45;
 } else if(kind==1){
  float n=texture(noise_map,p*0.9+seed).r;
  float fern=abs(fract(texture(noise_map,p*0.45-seed).g*5.0)-0.5)*2.0;
  // 0 closes on the border; 1 comes down from the ceiling like teeth.
  if(variant>0.5)d=p.y*0.55+0.10*abs(fract(p.x*5.0+seed)-0.5);
  float grow=0.27*env;
  float ice=smoothstep(grow,grow*0.45,d+(n-0.5)*0.17+fern*0.045)*step(0.001,env);
  float vein=smoothstep(0.22,0.0,fern);
  rgb=mix(mid,hot,0.40+0.60*vein)*ice*(0.36+0.46*vein);
  rgb+=mid*exp(-d*5.0)*0.24*env;
  alpha=ice*0.42;
 } else if(kind==2){
  for(int i=0;i<5;i++){
   float k=float(i);
   float row=(k+0.5+0.30*sin(k*7.3+seed*20.0))/5.0*span.y;
   float len=(0.20+0.10*sin(k*3.1+seed*9.0))*env;
   if(variant>0.5)len*=1.0+1.1*step(0.7,p.y/span.y);
   float wave=row+sin(side*21.0+k*2.0)*0.030-side*0.18;
   float w=0.017*(1.0-side/(len+0.001));
   float off=p.y-wave;
   float stem=smoothstep(w,w*0.45,abs(off))*step(side,len);
   // Slanted leaves leave the stem alternately on each side.
   float half_=step(0.0,off);
   float cell=(fract((side-abs(off)*0.8)*15.0+k*0.3+half_*0.5)-0.5)/15.0;
   float along=clamp(abs(off)/0.044,0.0,1.0);
   float leaf=smoothstep(0.003,0.0,abs(cell)-0.0135*sin(along*3.14159))*step(abs(off),0.044)*step(side,len*0.92);
   float light=0.45+0.55*smoothstep(w,-w,off);
   rgb=mix(rgb,mix(dark,mid,light*0.30),stem);
   rgb=mix(rgb,mix(dark,mid,0.18+0.42*along+0.12*smoothstep(0.004,0.0,abs(cell))),leaf);
   alpha=max(alpha,max(stem,leaf));
  }
  float glow=exp(-side*6.0)*0.20*env;
  rgb+=mid*glow;
 } else if(kind==3){
  float cloud=texture(noise_map,vec2(p.x*0.55+age*0.06,p.y*0.9-age*0.02)+seed).r;
  float roof=smoothstep(0.58,0.0,p.y/span.y+(cloud-0.5)*0.55);
  vec2 q=variant<0.5?vec2(p.x*7.0+p.y*1.3,p.y*0.42-age*2.3):vec2(p.y*7.0+p.x*0.9,p.x*0.42-age*3.1);
  float rain=smoothstep(0.70,0.86,texture(noise_map,q).b)*0.30+smoothstep(0.72,0.86,texture(noise_map,q*1.6+0.4).g)*0.18;
  float bolt=pow(max(0.0,sin(age*9.0+seed*6.0)),24.0);
  alpha=(roof*0.62+0.16)*env;
  rgb=mix(dark*0.16,mid*0.36,cloud)*alpha+mix(mid,hot,0.4)*rain*env+mid*roof*bolt*0.50*env;
 } else if(kind==4){
  vec2 q=(UV-0.5)*2.0;float r=length(q);float a=atan(q.y,q.x);
  float n=texture(noise_map,vec2(a*0.3183*2.0+age*0.12,r*0.42+age*0.38)).r;
  float edge=smoothstep(0.55,1.25,r+(n-0.5)*0.55);
  // 1: mist of the graves, from the floor.
  if(variant>0.5){edge=smoothstep(0.45,1.05,UV.y+(texture(noise_map,vec2(p.x*0.8+age*0.10,p.y*1.3+age*0.22)).r-0.5)*0.75);a=p.x*4.0;}
  float arm=pow(0.5+0.5*cos(a*4.0+r*7.0+age*3.0),4.0)*smoothstep(0.45,1.0,r);
  alpha=edge*0.82*env;
  rgb=dark*0.22*alpha+mid*(arm*n*0.55)*env;
 } else if(kind==5){
  // Where the light comes from: 0 above, 1 the moon at the right, 2 the floor, 3 the left
  // window, 4 a single wide shaft, 5 both upper corners.
  vec2 q=vec2((UV.x-0.5)*span.x,p.y+0.22*span.y);
  if(variant>0.5&&variant<1.5)q=vec2(p.x-span.x*1.05,p.y+0.12*span.y);
  else if(variant>1.5&&variant<2.5)q.y=span.y*1.2-p.y;
  else if(variant>2.5&&variant<3.5)q=vec2(p.x+0.10*span.x,p.y+0.05*span.y);
  else if(variant>4.5)q.x=(abs(UV.x-0.5)-0.62)*span.x;
  float a=atan(q.x,q.y);
  float n=texture(noise_map,vec2(a*1.15+seed,age*0.035)).r*0.6+texture(noise_map,vec2(a*2.9-seed,age*0.05+0.3)).g*0.4;
  float fall_=variant>1.5&&variant<2.5?1.0-UV.y:UV.y;
  float beam=smoothstep(0.46,0.78,n)*(1.0-smoothstep(0.35,1.0,fall_));
  if(variant>3.5&&variant<4.5)beam=smoothstep(0.24,0.05,abs(UV.x-0.5+(n-0.5)*0.12))*(0.55+0.6*n);
  rgb=mix(mid,hot,0.30)*beam*0.46*env+mid*exp(-fall_*span.y*3.2)*0.20*env;
 } else {
  float dust=texture(noise_map,vec2(p.x*2.6+seed,p.y*0.36-age*0.55)).r*0.7+texture(noise_map,vec2(p.x*6.0,p.y*0.9-age*0.95)).g*0.3;
  float fallen=smoothstep(age*1.35+0.15,age*1.35-0.25,p.y);
  float v=smoothstep(0.52,0.82,dust)*fallen*(1.0-0.55*UV.y)*env;
  alpha=v*0.50;rgb=mix(dark,mid,0.72)*alpha;
 }
 COLOR=vec4(rgb,clamp(alpha,0.0,1.0));
}
"""

var view_ref: WeakRef
var v:
 get:return view_ref.get_ref()
var free_marks: Array[ColorRect]=[]
var marks: Array[Dictionary]=[]
var air: ColorRect
var air_age=0.0
var air_seconds=0.0
var pending: Array[Dictionary]=[]
var history: Array=[]
var waves: Array[Dictionary]=[]
var swirl_age=INF
var swirl_at=Vector2.ZERO
var torch_mood=CALM
var torch_left=0.0
var torch_power=[1.0,1.0]
# Torches put out by the player's own hand stay out until touched again.
var torch_doused=[false,false]
var poked=0.0
var frame_load=0.0

func _init(view) -> void:
 view_ref=weakref(view)
 var shader=Shader.new();shader.code=MARK_SHADER
 for i in range(MAX_MARKS):
  var node=plate(shader)
  free_marks.append(node)
 var air_shader=Shader.new();air_shader.code=AIR_SHADER
 air=plate(air_shader)
 air.z_index=1

func plate(shader: Shader) -> ColorRect:
 var node=ColorRect.new()
 node.mouse_filter=Control.MOUSE_FILTER_IGNORE
 node.material=ShaderMaterial.new()
 node.material.shader=shader
 node.material.set_shader_parameter('noise_map',NOISE)
 node.hide()
 add_child(node)
 return node

func tint(node: ColorRect,tone: String) -> void:
 var colors: Array=Vfx.PALETTES[tone]
 node.material.set_shader_parameter('hot',colors[0])
 node.material.set_shader_parameter('mid',colors[1])
 node.material.set_shader_parameter('dark',colors[2])

func quiet() -> bool:
 return v.game.reduced_motion or v.layout.is_empty()

func strained() -> bool:
 return frame_load>SLOW_FRAME

# ------------------------------------------------------------------ primitives
func mark(kind: int,at: Vector2,size: float,tone: String,seconds=MARK_SECONDS,delay=0.0,card='') -> void:
 if quiet():return
 if delay>0:
  pending.append({'left':delay,'call':mark.bind(kind,at,size,tone,seconds,0.0,card)})
  return
 for record in marks:
  if record.at.distance_to(at)>size*0.45:continue
  # Fire over ice hisses; the same matter again only renews the trace.
  if record.kind in QUENCH.get(kind,[]):
   record.age=maxf(record.age,record.seconds-0.5)
   if SCORCH in [kind,record.kind] and FROST in [kind,record.kind]:steam(at)
  elif record.kind==kind:record.age=maxf(record.age,record.seconds-0.7)
 var node: ColorRect
 if free_marks.is_empty() or (strained() and marks.size()>=LIGHT_MARKS):node=marks.pop_front().node
 else:node=free_marks.pop_back()
 node.size=Vector2(size,size*0.92)
 node.position=at-node.size/2
 tint(node,tone)
 node.material.set_shader_parameter('kind',kind)
 node.material.set_shader_parameter('variant',float(card_number(card)))
 node.material.set_shader_parameter('seed',randf())
 node.material.set_shader_parameter('age',0.0)
 node.material.set_shader_parameter('fade',1.0)
 node.show()
 marks.append({'node':node,'kind':kind,'at':at,'age':0.0,'seconds':seconds})

func card_number(id: String) -> int:
 return maxi(0,v.game.cards.keys().find(id))

func steam(at: Vector2) -> void:
 v.vfx.emit(Vfx.SMOKE,at,Color(0.86,0.93,1.0,0.60),12,{'speed':120,'scale':2.1,'gravity':Vector2(0,-190),'life':1.3,'radius':46.0})
 v.game.audio_engine.play('shimmer',-10.0,0.7)

func atmosphere(kind: int,tone: String,seconds: float,variant=0) -> void:
 if quiet() or strained():return
 tint(air,tone)
 air.material.set_shader_parameter('kind',kind)
 air.material.set_shader_parameter('variant',float(variant))
 air.material.set_shader_parameter('seed',randf())
 air_age=0.0
 air_seconds=seconds
 air.show()

func wave(at: Vector2,power: float) -> void:
 if quiet() or strained() or power<=0:return
 if waves.size()>=2:waves.pop_front()
 waves.append({'at':at/v.game.logical_size,'age':0.0,'power':power})

func torches(mood: int,seconds=1.5) -> void:
 if quiet():return
 torch_mood=mood
 torch_left=seconds

func fall(matter: String) -> void:
 if quiet() or strained():return
 var w: float=v.layout.w
 var roof=Vector2(w/2,-30)
 match matter:
  'ember':v.vfx.emit(Vfx.EMBER,roof,Color('ff9a3c'),26,{'speed':260,'direction':Vector2.DOWN,'spread':24.0,'gravity':Vector2(0,300),'scale':0.55,'life':1.9,'radius':w*0.52})
  'snow':v.vfx.emit(Vfx.STAR,roof,Color('dff5ff'),30,{'speed':190,'direction':Vector2.DOWN,'spread':30.0,'gravity':Vector2(26,190),'scale':0.34,'life':2.3,'radius':w*0.54})
  _:
   # Each arena sheds its own matter: beams, vault stones or leaves.
   var forest: bool=v.game.arena_theme==2
   var color=Color('b98a5a') if v.game.arena_theme==0 else Color('a9a3b8') if v.game.arena_theme==1 else Color('8fce5a')
   v.vfx.emit(Vfx.LEAF if forest else Vfx.ROCK,roof,color,18,{'speed':330,'direction':Vector2.DOWN,'spread':16.0,'gravity':Vector2(0,190 if forest else 720),'scale':0.42,'life':2.0 if forest else 1.3,'radius':w*0.5})
   v.vfx.emit(Vfx.SMOKE,roof,Color(color,0.34),9,{'speed':200,'direction':Vector2.DOWN,'spread':30.0,'gravity':Vector2(0,150),'scale':2.6,'life':1.5,'radius':w*0.5})

func river(tone: String) -> void:
 if quiet() or strained():return
 var y: float=v.layout.h*0.452
 var middle=Vector2(v.layout.w/2,y)
 # Energy runs from the medallion along the channel to both walls.
 for way in [-1,1]:
  v.vfx.quad(Vfx.COMET,middle,Vector2(260,74),0.60,tone,{'ground':true,'rotation':0.0 if way>0 else PI,'from':middle,'to':middle+Vector2(way*v.layout.w*0.52,0)})
 v.vfx.quad(Vfx.CIRCLE,middle,Vector2.ONE*230,0.95,tone,{'ground':true})

func play(scene: Dictionary,at: Vector2) -> void:
 if scene.has('torch'):torches(scene.torch,2.0 if scene.has('air') else 1.3)
 if scene.has('wave'):wave(at,scene.wave)
 # A spell with its own air already fills the room: nothing else falls through it.
 if scene.has('fall') and not scene.has('air'):fall(scene.fall)

func note(id: String,phase: String) -> void:
 history.append({'id':id,'phase':phase})
 if history.size()>40:history.pop_front()

# ------------------------------------------------------------------ moments of the match
# The gesture: the room holds its breath before the great spells.
func cast(action: Dictionary) -> void:
 if quiet() or action.get('kind','')=='attack':return
 var id: String=action.get('id','')
 if not SPELLS.has(id):return
 var scene: Dictionary=SPELLS[id]
 note(id,'cast')
 if not scene.has('air'):river(scene.tone)
 else:atmosphere(scene.air,scene.tone,2.3,scene.get('from',0))
 if scene.get('torch',CALM)==OUT:torches(OUT,2.4 if scene.has('air') else 1.6)
 if scene.has('swirl') and not strained():
  swirl_at=action.destination/v.game.logical_size
  swirl_age=0.0

# The contact of a spell, once for the whole table.
func impact(action: Dictionary) -> void:
 if quiet():return
 var id: String=action.get('id','')
 if action.get('kind','') in ['card','power'] and SPELLS.has(id):
  play(SPELLS[id],action.get('destination',v.layout.board_zone.get_center()))

# Every victim or ally: the trace that the blow leaves below them.
func touched(event: Dictionary,at: Vector2,action: Dictionary,cause: Dictionary,index: int) -> void:
 if quiet():return
 var wide: float=v.vfx.signs.unit_size().x
 var amount=int(event.get('amount',0))
 var id: String=cause.get('id','')
 if ABILITIES.has(id) and event.kind in ['damage','freeze','shield_gain','stun']:
  var tone: String=ABILITIES[id].tone
  mark(TONE_MARK[tone],at,wide*2.3,tone,MARK_SECONDS,0.08+0.05*index,id)
 elif id in ['drake','ember_spark'] and event.kind=='damage':mark(SCORCH,at,wide*1.9,'fire',3.0,0.14,id)
 elif action.get('kind','') in ['card','power'] and SPELLS.has(action.get('id','')):
  if event.kind in ['damage','heal','freeze','buff','debuff','destroy','armor','mana','insight']:
   var scene: Dictionary=SPELLS[action.id]
   if event.kind=='freeze' and action.id in ['frost','blizzard']:return
   mark(scene.mark,at,wide*(2.6 if scene.has('air') else 2.2),scene.tone,MARK_SECONDS,0.06*index,action.id)
 elif action.get('kind','')=='attack' and event.kind=='damage' and event.target.side!=action.side:
  # Only heavy blows scar the table.
  if amount>=4:
   var tone: String=v.vfx.signs.sheet(action.get('id','')).tone
   mark(TONE_MARK[tone],at,wide*(1.9 if amount<8 else 2.6),tone,2.6,0.0,action.id)
   wave(at,0.35+amount*0.10)
  if amount>=8:
   atmosphere(QUAKE,'earth',1.5)

func ability(id: String,at: Vector2) -> void:
 if quiet():return
 note(id,'ability')
 if not ABILITIES.has(id):return
 var scene: Dictionary=ABILITIES[id]
 if not scene.has('air'):river(scene.tone)
 else:atmosphere(scene.air,scene.tone,2.2,scene.get('from',0))
 play(scene,at)

# A creature takes its place and the table answers to its nature and its weight.
func landed(id: String,at: Vector2) -> void:
 if quiet():return
 note(id,'landed')
 var card: Dictionary=v.game.cards[id]
 var tone: String=v.vfx.signs.sheet(id).tone
 var wide: float=v.vfx.signs.unit_size().x
 var great: bool=card.get('legendary',false)
 mark(TONE_MARK[tone],at,wide*(2.9 if great else 1.9),tone,MARK_SECONDS if great else 2.2,0.0,id)
 wave(at,1.8 if great else 0.25+0.11*int(card.cost))
 if great:
  mark(CRACK,at,wide*3.2,'earth',MARK_SECONDS,0.0,id)
  fall('stone')
  v.crowd_until=v.clock+1.4

func awaken(key: String,at: Vector2,now: bool) -> void:
 if quiet() or not AWAKENINGS.has(key):return
 var scene: Dictionary=AWAKENINGS[key]
 note(key,'awaken' if now else 'herald')
 if not now:
  torches(scene.get('torch',FLARE),1.8)
  atmosphere(scene.air,scene.tone,2.6,scene.from)
  return
 river(scene.tone)
 play(scene,at)
 mark(TONE_MARK[scene.tone],at,v.layout.w*0.34,scene.tone,MARK_SECONDS)
 v.crowd_until=v.clock+1.2

# The clock of the match: first the river overflows, then the storm arrives.
func quicken(phase: int) -> void:
 if quiet():return
 var middle=Vector2(v.layout.w/2,v.layout.h*0.452)
 river('ice' if phase==1 else 'lightning')
 wave(middle,1.2 if phase==1 else 2.0)
 torches(FLARE if phase==1 else OUT,2.0)
 v.crowd_until=v.clock+1.2
 if phase==1:
  # The overflow reaches the crystals of the energy bar.
  v.vfx.quad(Vfx.RING,middle,Vector2.ONE*760,0.70,'ice',{'ground':true})
  v.vfx.emit(Vfx.STAR,v.energy_bar().get_center(),Color('8fe6ff'),22,{'speed':340,'direction':Vector2.UP,'spread':80.0,'gravity':Vector2(0,260),'scale':0.46,'radius':150.0})
  return
 atmosphere(STORM,'dark',3.0,5)
 v.vfx.quad(Vfx.BOLT,middle-Vector2(0,v.layout.h*0.23),Vector2(330,v.layout.h*0.50),0.50,'arcane')
 v.vfx.quad(Vfx.CRACKS,middle,Vector2.ONE*420,2.4,'arcane',{'ground':true})
 v.vfx.shake(3)

# The defeated hero falls before the result is shown.
func finale(side: int) -> void:
 if quiet():return
 var at: Vector2=v.vfx.hero_at(side)
 note('finale','side%d'%side)
 # Each hero falls in its own way.
 var fallen: Dictionary=v.game.rules.awakening(side)
 v.vfx.signs.downfall(fallen.get('key','brasa'),at)
 v.vfx.shake(4)
 v.vfx.emit(Vfx.PLATE,at,Color('e8bd68'),24,{'speed':620,'gravity':Vector2(0,900),'scale':0.62,'life':1.2,'radius':60.0})
 mark(CRACK,at,v.layout.w*0.62,'earth')
 atmosphere(SHAFTS if side==1 else VOID,'gold' if side==1 else 'dark',2.6)
 torches(FLARE if side==1 else OUT,2.6)
 wave(at,2.4)
 fall('stone')
 v.crowd_until=v.clock+2.2

# The room answers to a curious finger. Returns whether something was touched.
func poke(point: Vector2) -> bool:
 if quiet() or poked>0:return false
 var w: float=v.layout.w
 var h: float=v.layout.h
 for i in range(2):
  var torch: Vector2=v.room.torch_position(i)
  if point.distance_to(torch)<46:
   torch_doused[i]=not torch_doused[i]
   if torch_doused[i]:v.vfx.emit(Vfx.SMOKE,torch,Color(0.7,0.7,0.75,0.55),8,{'speed':60,'scale':1.3,'gravity':Vector2(0,-140),'life':1.2})
   else:v.vfx.emit(Vfx.EMBER,torch,Color('ffb35a'),14,{'speed':170,'gravity':Vector2(0,-160),'scale':0.4,'life':0.8})
   return answer('grab' if torch_doused[i] else 'ready')
 var medallion=Vector2(w/2,h*0.452)
 if point.distance_to(medallion)<44:
  river(['gold','fire','ice','nature','lightning','earth'][randi()%6])
  wave(medallion,0.7)
  return answer('shimmer')
 if point.y<h*0.15 and (point.x<w*0.13 or point.x>w*0.87):
  v.crowd_until=v.clock+1.1
  v.vfx.emit(Vfx.STAR,point,Color('ffd98a'),12,{'speed':230,'gravity':Vector2(0,260),'scale':0.4,'life':0.9})
  return answer('ready')
 if v.layout.board_zone.has_point(point):
  wave(point,0.30)
  v.vfx.emit(Vfx.SMOKE,point,Color(0.85,0.68,0.50,0.35),5,{'speed':70,'scale':0.9,'gravity':Vector2(0,-30),'life':0.6})
  poked=0.15
  return true
 return false

func answer(sound: String) -> bool:
 poked=0.30
 v.game.audio_engine.play(sound,-8.0,randf_range(0.92,1.10))
 return true

# ------------------------------------------------------------------ clock
func tick(delta: float) -> void:
 if quiet() or v.game.screen!='battle':
  if not marks.is_empty() or air.visible:clear()
  push_table()
  return
 # Average of about one second, in real time. It describes the device, so it outlives the match.
 var real=delta/maxf(0.1,v.game.speed)
 frame_load=lerpf(frame_load,real,minf(1.0,real))
 poked=maxf(0,poked-delta)
 var due=[]
 for entry in pending:
  entry.left-=delta
  if entry.left<=0:due.append(entry)
 pending=pending.filter(func(entry):return entry.left>0)
 for entry in due:entry.call.call()
 for i in range(marks.size()-1,-1,-1):
  var record=marks[i]
  record.age+=delta
  if record.age>=record.seconds:
   record.node.hide()
   free_marks.append(record.node)
   marks.remove_at(i)
   continue
  record.node.material.set_shader_parameter('age',record.age)
  record.node.material.set_shader_parameter('fade',minf(1.0,(record.seconds-record.age)/minf(1.8,record.seconds*0.4)))
 if air.visible:
  air_age+=delta
  if air_age>=air_seconds:air.hide()
  else:
   var area: Vector2=v.game.logical_size
   air.size=area
   air.material.set_shader_parameter('aspect',area.y/area.x)
   air.material.set_shader_parameter('t',air_age/air_seconds)
   air.material.set_shader_parameter('age',air_age)
 for record in waves:record.age+=delta
 waves=waves.filter(func(record):return record.age<1.3)
 swirl_age+=delta
 torch_left=maxf(0,torch_left-delta)
 for i in range(2):
  var goal=0.0 if torch_doused[i] else 1.0
  if torch_left>0 and not torch_doused[i]:goal=2.3 if torch_mood==FLARE else 0.0
  # Flames die at once and come back slowly.
  torch_power[i]=lerpf(torch_power[i],goal,1.0-exp(-delta*(9.0 if goal!=1.0 else 3.0)))
 push_table()

func push_table() -> void:
 var still=quiet() or v.game.screen!='battle'
 var data=[]
 for i in range(2):
  if not still and i<waves.size():data.append(Vector4(waves[i].at.x,waves[i].at.y,waves[i].age,waves[i].power))
  else:data.append(Vector4(0,0,0,0))
 # The table turns slowly, sinks, and springs back after the creature is gone.
 var turn=0.0
 if not still and swirl_age<1.5:turn=smoothstep(0.0,0.45,swirl_age)*(1.0-smoothstep(0.75,1.5,swirl_age))
 v.room.bend(data,Vector4(swirl_at.x,swirl_at.y,turn,0))

func clear() -> void:
 for record in marks:
  record.node.hide()
  free_marks.append(record.node)
 marks.clear()
 pending.clear()
 waves.clear()
 air.hide()
 swirl_age=INF
 torch_left=0.0
 torch_power=[1.0,1.0]
 torch_doused=[false,false]
 push_table()
