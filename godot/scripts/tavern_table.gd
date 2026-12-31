extends ColorRect
# The living table: each half is the life of its player. It cracks from the outer edge
# towards the river, takes the matter of the blows it received, loses tiles when it is
# close to the end, and splits in two at the defeat.
const RIVER=0.452
const ELEMENTS=['fire','water','nature','wind']
var v
# Index 0 is the player, 1 the rival.
var harm=[0.0,0.0]
var skins=[Vector4.ZERO,Vector4.ZERO]
var taken=[0.0,0.0]
var hits=[0.0,0.0]
var split=[0.0,0.0]

func _init(view) -> void:
 v=view
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 var shader=Shader.new()
 shader.code="""
shader_type canvas_item;
render_mode blend_premul_alpha,unshaded;
uniform sampler2D wounds:repeat_enable,filter_linear;
uniform vec2 harm;
uniform vec2 hit;
uniform vec4 skin_player;
uniform vec4 skin_rival;
uniform float clock;
uniform float flip;
"""+v.ArenaRoom.CALL_WAVES+"""
void fragment(){
 vec2 P=vec2(0.065,0.135)+UV*vec2(0.87,0.583);
 bool rival=P.y<0.452;
 float h=rival?harm.y:harm.x;
 float blow=rival?hit.y:hit.x;
 float place=smoothstep(0.135,0.155,P.y)*(1.0-smoothstep(0.700,0.718,P.y))*smoothstep(0.065,0.095,min(P.x,1.0-P.x))*smoothstep(0.016,0.030,abs(P.y-0.452));
 // Below, the cloth narrows towards the heart of the player: the walls and torches never crack.
 float corner=0.20*pow(clamp((P.y-0.575)/0.115,0.0,1.0),1.6);
 place*=smoothstep(corner,corner+0.03,min(P.x,1.0-P.x));
 if((h<=0.001 && blow<=0.001) || place<=0.0) discard;
 vec4 skin=rival?skin_rival:skin_player;
 vec2 S=P+call_wave(P).xy;
 vec2 q=vec2(mix(S.x,1.0-S.x,flip),S.y);
 vec4 t=texture(wounds,q);
 float under=texture(wounds,q+vec2(0.0022,0.0026)).r;
 float reach=h*1.12+blow*0.10;
 float open=smoothstep(reach,reach-0.14,t.g)*step(0.001,reach);
 float line=t.r*open;
 float lip=max(under*open-line,0.0);
 // Cracked cloth: dark cut and a lit edge.
 float a=line*0.92;
 vec3 c=vec3(0.030,0.012,0.022)*a+vec3(0.95,0.62,0.42)*lip*0.30;
 // Whole tiles fall into the dark below the table.
 float gone=smoothstep(0.0,0.05,(h-0.56)*0.62-(t.a-0.1))*open;
 a=max(a,gone*0.88);c=mix(c,vec3(0.018,0.008,0.026)+vec3(0.55,0.34,0.24)*lip,gone);
 float body=t.b+open*0.55-0.62;
 // Fire: soot and embers that breathe inside the cracks.
 float soot=smoothstep(0.02,0.42,body)*open*skin.x;
 c=c*(1.0-soot*0.72)+vec3(0.030,0.012,0.008)*soot*0.72;a=max(a,soot*0.72);
 float ember=line*skin.x*(0.65+0.35*sin(clock*2.6+t.b*14.0));
 c+=vec3(1.0,0.36,0.06)*ember*1.15+vec3(1.0,0.72,0.25)*ember*ember*0.6;
 // Water: frost closes over the cloth.
 float ice=smoothstep(0.00,0.36,body)*open*skin.y;
 c=c*(1.0-ice*0.42)+vec3(0.40,0.72,0.98)*ice*0.40;a=max(a,ice*0.46);
 c+=vec3(0.75,0.94,1.0)*(line*0.75+lip*0.8+step(0.80,t.b)*ice*0.35)*skin.y;
 // Nature: moss spreads and roots fill the cracks.
 float moss=smoothstep(0.10,0.30,body)*open*skin.z;
 c=c*(1.0-moss*0.66)+mix(vec3(0.07,0.15,0.04),vec3(0.24,0.42,0.10),t.b)*moss*0.66;a=max(a,moss*0.66);
 c+=vec3(0.42,0.62,0.16)*(line*0.55+lip*0.6)*skin.z;
 // Wind: lightning still runs through some of the cracks.
 float phase=fract(t.b*1.7+clock*0.9);
 float run=smoothstep(0.55,0.80,phase)*(1.0-smoothstep(0.90,1.0,phase));
 c+=vec3(0.62,0.72,1.0)*line*(0.35+run*1.1)*skin.w;
 // The blow itself: the cracks light up at once.
 c+=vec3(1.0,0.90,0.72)*(line+lip)*blow*1.2+vec3(1.0,0.55,0.35)*blow*0.10;
 // The great heart already tells the wounds of the rival: its cloth stays quieter.
 COLOR=vec4(c,a)*place*(rival?0.5:1.0);
}
"""
 material=ShaderMaterial.new()
 material.shader=shader
 material.set_shader_parameter('wounds',load('res://tavern_assets/premium/table_wounds.png'))

func reset() -> void:
 harm=[0.0,0.0];skins=[Vector4.ZERO,Vector4.ZERO];taken=[0.0,0.0];hits=[0.0,0.0];split=[0.0,0.0]
 material.set_shader_parameter('flip',float(randi()%2))

func wanted(side: int) -> float:
 return clampf(1.0-v.game.rules.players[side].health/30.0,0.0,1.0)

# The table remembers what struck it.
func strike(side: int,element: String,amount: int) -> void:
 taken[side]+=amount
 var kind=ELEMENTS.find(element)
 if kind>=0:skins[side][kind]+=amount
 if not v.game.reduced_motion:hits[side]=clampf(0.45+amount*0.09,0.0,1.0)

func advance(delta: float) -> void:
 if v.game.screen!='battle':
  visible=false
  return
 # Only the cloth is covered: the rest of the screen costs nothing.
 position=v.game.logical_size*Vector2(0.065,0.135)
 size=v.game.logical_size*Vector2(0.87,0.583)
 var calm: bool=v.game.reduced_motion
 for side in range(2):
  harm[side]=wanted(side) if calm else move_toward(harm[side],wanted(side),delta*(0.30+absf(wanted(side)-harm[side])*2.4))
  hits[side]=0.0 if calm else maxf(0.0,hits[side]-delta*2.6)
  split[side]=0.0
  if v.falling() and v.game.rules.players[side].health<=0:split[side]=smoothstep(-v.FALL_SECONDS+0.10,-v.FALL_SECONDS+0.95,v.result_time)
  var skin: Vector4=skins[side]/maxf(1.0,taken[side])
  material.set_shader_parameter('skin_player' if side==0 else 'skin_rival',skin)
 visible=maxf(maxf(harm[0],harm[1]),maxf(hits[0],hits[1]))>0.001
 material.set_shader_parameter('harm',Vector2(harm[0],harm[1]))
 material.set_shader_parameter('hit',Vector2(hits[0],hits[1]))
 material.set_shader_parameter('clock',0.0 if calm else v.clock)
 v.room.middle.material.set_shader_parameter('split',Vector2(split[0],split[1]))

# How far the two pieces of a broken half stand from each other.
func parted(side: int) -> float:
 return split[side]*v.layout.w*0.062
