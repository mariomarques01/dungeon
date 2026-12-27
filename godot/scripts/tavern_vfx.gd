extends RefCounted
# Combat spectacle: pooled shader quads, textured particles and card flights.
# One shader is compiled and warmed up at the start of a match, so the first
# explosion does not stutter. The size of everything follows the damage tier.

const NOISE=preload("res://tavern_assets/premium/noise.png")
const PARTICLES=preload("res://tavern_assets/premium/particles.png")
const MAX_QUADS=30
const MAX_EMITTERS=18
enum {FIRE,RING,BOLT,ICE,ARCANE,VORTEX,BLOOM,RAYS,DUST,SLASH,COMET,CLAWS,FLARE,CRACKS,CIRCLE,BLIZZARD,SHIELD}
enum {STREAK,EMBER,SHARD,LEAF,ROCK,STAR,SMOKE,CROSS}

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
 'bite':[Color('ffffff'),Color('ff6a5a'),Color('6e0b16')],
}
const STYLE_ALIASES={'storm':'lightning','wind':'lightning','water':'ice','shield':'gold'}
const CORE={'fire':FIRE,'ice':ICE,'lightning':ARCANE,'arcane':ARCANE,'dark':VORTEX,'nature':BLOOM,'heal':BLOOM,'gold':RAYS,'earth':DUST,'steel':SLASH,'bite':CLAWS}
const DEBRIS={'fire':EMBER,'ice':SHARD,'lightning':STREAK,'arcane':STAR,'dark':SMOKE,'nature':LEAF,'heal':CROSS,'gold':STAR,'earth':ROCK,'steel':STREAK,'bite':STREAK}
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
var shade: ColorRect
var flash_rect: ColorRect
var flash_left=0.0
var flash_strength=0.0
var shader: Shader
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
 shade=ColorRect.new();shade.color=Color.TRANSPARENT;shade.mouse_filter=Control.MOUSE_FILTER_IGNORE;shade.z_index=-1;top.add_child(shade)
 flash_rect=ColorRect.new();flash_rect.color=Color.TRANSPARENT;flash_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE;flash_rect.z_index=3;top.add_child(flash_rect)
 shader=Shader.new();shader.code=SHADER
 card_shader=Shader.new();card_shader.code=CARD_SHADER
 additive=CanvasItemMaterial.new();additive.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
 var sheet=PARTICLES.get_image()
 if sheet.is_compressed():sheet.decompress()
 for i in range(8):sprites.append(ImageTexture.create_from_image(sheet.get_region(Rect2i(i*64,0,64,64))))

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
func quad(kind: int,at: Vector2,size: Vector2,seconds: float,style: String,options: Dictionary={}) -> void:
 if v.game.reduced_motion:return
 var node: ColorRect
 if not free_quads.is_empty():node=free_quads.pop_back()
 elif quad_count<MAX_QUADS:
  node=ColorRect.new()
  node.mouse_filter=Control.MOUSE_FILTER_IGNORE
  var material=ShaderMaterial.new()
  material.shader=shader
  material.set_shader_parameter('noise_map',NOISE)
  node.material=material
  top.add_child(node)
  quad_count+=1
 elif not quads.is_empty():
  node=quads.pop_front().node
 else:return
 var parent=ground if options.get('ground',false) else top
 if node.get_parent()!=parent:node.reparent(parent,false)
 var colors: Array=PALETTES[style]
 node.size=size
 node.pivot_offset=size/2
 node.position=at-size/2
 node.z_index=-1 if options.get('behind',false) else 1
 node.rotation=options.get('rotation',0.0)
 node.material.set_shader_parameter('kind',kind)
 node.material.set_shader_parameter('seed',options.get('seed',randf()))
 node.material.set_shader_parameter('opacity',options.get('opacity',1.0))
 node.material.set_shader_parameter('hot',colors[0])
 node.material.set_shader_parameter('mid',colors[1])
 node.material.set_shader_parameter('dark',colors[2])
 node.material.set_shader_parameter('t',0.0)
 node.hide()
 var record=options.duplicate()
 record.merge({'node':node,'age':-float(options.get('delay',0.0)),'seconds':seconds},true)
 quads.append(record)

func emit(kind: int,at: Vector2,color: Color,amount: int,options: Dictionary={}) -> void:
 if v.game.reduced_motion:return
 var delay=float(options.get('delay',0.0))
 if delay>0:
  var later=options.duplicate();later.erase('delay')
  pending.append({'left':delay,'call':emit.bind(kind,at,color,amount,later)})
  return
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
 var solid=kind in [LEAF,ROCK,SMOKE]
 node.texture=sprites[kind]
 node.material=null if solid else additive
 if node.amount!=amount:node.amount=amount
 node.position=at
 node.color=color
 node.lifetime=options.get('life',0.7)
 node.direction=options.get('direction',Vector2.UP)
 node.spread=options.get('spread',180.0)
 node.gravity=options.get('gravity',Vector2(0,420))
 node.initial_velocity_min=speed*0.35
 node.initial_velocity_max=speed
 node.damping_min=speed*0.5
 node.damping_max=speed*0.9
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
 if v.game.reduced_motion or strength<flash_strength*flash_left/0.16:return
 flash_rect.color=color
 flash_strength=strength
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

# Called when an action is scheduled.
func cast(action: Dictionary) -> void:
 if v.game.reduced_motion:return
 var id: String=action.get('id','')
 var style=style_of(action.get('fx',action.get('element','wind')))
 var origin: Vector2=action.get('origin',Vector2.ZERO)
 var dest: Vector2=action.get('destination',Vector2.ZERO)
 if not action.has('impact'):return
 if action.kind=='attack':
  if v.fx.ranged(id):
   quad(FLARE,origin,Vector2.ONE*190,0.30,style)
   if style!='lightning':comet(style,action,origin,dest,110.0 if v.game.cards[id].cost<7 else 180.0,{'arc':34.0,'begin':0.14})
  return
 if action.kind=='power':
  if id=='solar':
   quad(RAYS,origin,Vector2.ONE*620,0.95,'gold')
   quad(CIRCLE,origin,Vector2.ONE*380,0.90,'gold')
   comet('fire',action,origin,dest,300,{'arc':20.0,'begin':0.22})
   emit(EMBER,origin,Color('ffc65c'),24,{'speed':340,'gravity':Vector2(0,-260),'life':0.7})
  elif action.side==0:comet('fire',action,origin,dest,120)
  else:quad(CIRCLE,dest,Vector2.ONE*230,0.8,'earth')
  return
 fly_card(action)
 if action.get('card_kind','')=='minion':
  quad(CIRCLE,dest,Vector2.ONE*250,action.impact+0.35,style)
  if v.game.cards[id].get('legendary',false):
   quad(RAYS,Vector2(v.layout.w/2,v.layout.h*0.42),Vector2.ONE*v.layout.w*1.25,action.impact*0.95,'gold',{'delay':0.08,'behind':true})
  return
 var side: int=action.side
 var row: float=v.layout.enemy_row if side==0 else v.layout.player_row
 match id:
  'fireball':comet('fire',action,origin,dest,190,{'arc':150.0,'begin':0.20})
  'meteor':
   for point in enemy_points(side):
    var sky=point+Vector2(randf_range(150,300),-760)
    comet('fire',action,sky,point,230,{'arc':0.0,'begin':0.12+randf()*0.08})
  'frost':comet('ice',action,origin,dest,170,{'arc':90.0,'begin':0.20})
  'blizzard':quad(BLIZZARD,Vector2(v.layout.w/2,row),Vector2(v.layout.w*1.15,360),1.35,'ice',{'delay':0.18})
  'missiles':
   for i in range(3):quad(FLARE,origin+Vector2.from_angle(i*TAU/3-PI/2)*60-Vector2(0,90),Vector2.ONE*130,0.42,'arcane',{'delay':0.12+i*0.05})
  'thunderstorm':quad(DUST,Vector2(v.layout.w/2,row-190),Vector2(v.layout.w*0.95,260),1.1,'dark',{'opacity':0.9})
  'vortex':quad(VORTEX,dest,Vector2.ONE*400,1.05,'dark')
  'healing','blessing':comet('heal' if id=='healing' else 'gold',action,origin,dest,130,{'arc':110.0,'begin':0.20})
  'roots':comet('nature',action,origin,dest,140,{'arc':-30.0,'begin':0.20})
  'rune_blade':quad(CIRCLE,dest,Vector2.ONE*260,0.85,'steel')
  'pack':
   for i in [-1,1]:quad(CIRCLE,Vector2(v.layout.w/2+i*75,v.layout.player_row if side==0 else v.layout.enemy_row),Vector2.ONE*210,0.9,'nature')
  'barrier':quad(CIRCLE,hero_at(side),Vector2.ONE*330,0.9,'gold')
  'wisdom','crystal':quad(CIRCLE,hero_at(side),Vector2.ONE*300,0.9,'arcane' if id=='wisdom' else 'ice')

func hero_at(side: int) -> Vector2:
 return (v.layout.player_hero if side==0 else v.layout.enemy_hero).get_center()

func enemy_points(side: int) -> Array:
 var points=[]
 for uid in v.unit_views:
  if v.unit_views[uid].side!=side:points.append(v.unit_views[uid].rect.get_center())
 if points.is_empty():points=[Vector2(v.layout.w/2,v.layout.enemy_row if side==0 else v.layout.player_row)]
 return points

# Called once per rules event, with the board position already resolved.
func react(event: Dictionary,at: Vector2,action: Dictionary,index: int,direction: Vector2) -> void:
 if v.game.reduced_motion:return
 var style=style_of(event.get('fx',event.get('element',action.get('fx',action.get('element','wind')))))
 match event.kind:
  'damage':
   var level=tier(int(event.amount))
   if action.get('id','')=='solar':level=4
   var spread=0.0 if index==0 else 0.075*index
   if action.get('id','')=='missiles':
    spread=0.085*index
    var from: Vector2=action.origin-Vector2(0,90)
    var path=at-from
    later(spread,quad.bind(COMET,from+path*0.5,Vector2(path.length()*1.2,90),0.20,'arcane',{'rotation':path.angle()}))
   blast(style,level,at,spread,direction)
  'heal':
   quad(BLOOM,at,Vector2.ONE*240,0.75,'heal')
   emit(CROSS,at,Color('8dffbd'),10,{'speed':120,'gravity':Vector2(0,-240),'life':0.95,'scale':0.42,'radius':46.0})
  'armor','blocked','shield_gain':
   quad(SHIELD,at,Vector2.ONE*(270 if event.kind!='blocked' else 210),0.70,'gold')
   emit(STAR,at,Color('ffe08a'),10,{'speed':180,'gravity':Vector2(0,-60),'scale':0.36,'radius':40.0})
  'shield_break':
   # The blocked blow still lands on the shield with its own element.
   if action.get('kind','')!='':blast(style,2,at,0.0,direction)
   quad(RING,at,Vector2.ONE*300,0.40,'gold')
   emit(SHARD,at,Color('ffe29a'),16,{'speed':430,'scale':0.50,'gravity':Vector2(0,700),'life':0.65,'radius':40.0})
   shake(1)
  'buff':
   quad(RAYS,at,Vector2.ONE*280,0.70,'gold')
   emit(STREAK,at+Vector2(0,60),Color('ffdf86'),12,{'speed':420,'direction':Vector2.UP,'spread':18.0,'gravity':Vector2.ZERO,'scale':0.62,'life':0.55,'radius':48.0})
  'debuff':
   quad(BLOOM,at,Vector2.ONE*230,0.70,'nature')
   emit(LEAF,at,Color('9be35c'),12,{'speed':210,'gravity':Vector2(0,220),'scale':0.38})
  'freeze':
   quad(ICE,at,Vector2.ONE*260,0.85,'ice')
   emit(SHARD,at,Color('c8f1ff'),12,{'speed':260,'scale':0.42,'gravity':Vector2(0,480)})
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
  'resonance':
   var tone: String={'fire':'fire','water':'ice','earth':'earth','wind':'lightning','nature':'nature'}[event.element]
   quad(CIRCLE,at,Vector2.ONE*420,0.95,tone)
   quad(RING,at,Vector2.ONE*560,0.60,tone)
   quad(RAYS,at,Vector2.ONE*420,0.70,tone)
   emit(STAR,at,PALETTES[tone][1],22,{'speed':380,'gravity':Vector2.ZERO,'scale':0.50,'life':0.8})
  'death':
   quad(DUST,at,Vector2.ONE*230,0.70,'earth',{'opacity':0.75})
   emit(STAR,at,Color('f1dcff'),7,{'speed':90,'gravity':Vector2(0,-210),'scale':0.36,'life':1.0})
   if v.game.cards[event.id].get('legendary',false):explode(style,4,at,Vector2.ZERO)

func landed(id: String,at: Vector2) -> void:
 if v.game.reduced_motion:return
 var card: Dictionary=v.game.cards[id]
 var style=style_of(card.get('fx',card.element))
 var heavy=int(card.cost)>=5
 var size=330.0 if heavy else 230.0
 quad(DUST,at+Vector2(0,40),Vector2(size*1.35,size*0.8),0.60,'earth',{'opacity':0.85})
 quad(RING,at,Vector2.ONE*size*1.1,0.42,style)
 emit(ROCK,at+Vector2(0,50),Color(0.80,0.66,0.52),14 if heavy else 7,{'speed':330 if heavy else 210,'direction':Vector2.UP,'spread':75.0,'gravity':Vector2(0,950),'scale':0.34,'life':0.6,'radius':50.0})
 emit(DEBRIS[style],at,PALETTES[style][1],12,{'speed':240,'gravity':Vector2(0,-60),'scale':0.42,'life':0.8,'radius':36.0})
 if card.get('legendary',false):explode(style,3,at,Vector2.ZERO)
 else:shake(2 if heavy else 1)

func strike(action: Dictionary) -> void:
 if v.game.reduced_motion or action.get('kind','')!='attack':return
 var style=style_of(action.get('fx','steel'))
 if style=='lightning' and v.fx.ranged(action.id):
  var path: Vector2=action.destination-action.origin
  quad(BOLT,action.origin+path/2,Vector2(170,path.length()),0.34,style,{'rotation':path.angle()-PI/2})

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
 var visible: bool=v.game.screen=='battle' and v.game.panel.is_empty() and v.game.inspect_id.is_empty() and not v.game.reduced_motion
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
  else:node.visible=record.age>=0 and not finished
  if finished:
   node.hide()
   quads.remove_at(i)
   free_quads.append(node)
  elif node.visible:node.material.set_shader_parameter('t',clampf(t,0,1))
 advance_flights(bounds)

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
 quad(FIRE,Vector2(4,4),Vector2(6,6),0.12,'fire',{'opacity':0.01})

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
