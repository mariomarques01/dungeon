extends Node2D

const THEMES=[
 {'name':'Castelo','id':'tavern','wide':"res://tavern_assets/environments/ember_wide.webp",'portrait':"res://tavern_assets/environments/ember_portrait.webp",'tray':Color.WHITE,'hall':Color.WHITE,'torch':Color('ffb76b'),'motes':Color('ffd692')},
 {'name':'Masmorra','id':'dungeon','wide':"res://tavern_assets/environments/dungeon_wide.webp",'portrait':"res://tavern_assets/environments/dungeon_portrait.webp",'tray':Color('d2c4ec'),'hall':Color('5a5668'),'torch':Color('ff8d51'),'motes':Color('c9b4ed')},
 {'name':'Floresta','id':'forest','wide':"res://tavern_assets/environments/forest_wide.webp",'portrait':"res://tavern_assets/environments/forest_portrait.webp",'tray':Color('c2d8bc'),'hall':Color('566458'),'torch':Color('e5dc8a'),'motes':Color('c6ee9e')},
]
# The table in embers, with its river, torches and floor. It covers half to one: see fragment.
const TABLES=[preload('res://tavern_assets/royal/ember_table_wide.webp'),preload('res://tavern_assets/royal/ember_table_portrait.webp')]
const ELEMENT_LIGHT={
 'fire':Color(1.42,1.15,0.83),
 'water':Color(0.63,0.84,1.12),
 'wind':Color(0.85,0.88,1.28),
 'nature':Color(0.84,1.21,0.80),
 'earth':Color(0.82,0.68,0.50),
}

# The table that can be struck waves like cloth, in rings that leave the heart of that half.
# On the rival cloth the rings have the shape of the great heart.
# Shared by the painted table and by its cracks, so both move together.
const CALL_WAVES="""
 uniform vec2 calls=vec2(0.0);
 uniform float call_floor=0.27;
 uniform float call_clock=0.0;
 uniform float call_aspect=1.0;
 // The great heart: middle, tip, width and height.
 uniform vec4 heart_box=vec4(0.5,0.257,0.55,0.2);
 float square(vec2 v) { return dot(v,v); }
 // Distance to the great heart, in widths of the table: negative inside.
 float great_heart(vec2 uv) {
  float size=heart_box.w/1.10355*call_aspect;
  vec2 p=vec2((uv.x-heart_box.x)/heart_box.z*1.2071,(heart_box.y-uv.y)/heart_box.w*1.10355);
  p.x=abs(p.x);
  if (p.x+p.y>1.0) return (sqrt(square(p-vec2(0.25,0.75)))-0.35355)*size;
  return sqrt(min(square(p-vec2(0.0,1.0)),square(p-0.5*max(p.x+p.y,0.0))))*sign(p.x-p.y)*size;
 }
 // Shift of the cloth (xy), crest of the ring (z) and how much of the call reaches this point (w).
 vec4 call_wave(vec2 uv) {
  bool rival=uv.y<0.452;
  float power=rival?calls.y:calls.x;
  if (power<=0.0) return vec4(0.0);
  vec2 heart=rival?vec2(0.5,0.1065):vec2(0.5,0.664);
  float wide=rival?0.065:0.20;
  float place=smoothstep(wide,wide+0.10,min(uv.x,1.0-uv.x));
  place*=rival?smoothstep(0.105,0.150,uv.y)*(1.0-smoothstep(call_floor-0.02,call_floor+0.05,uv.y)):smoothstep(0.605,0.635,uv.y)*(1.0-smoothstep(0.700,0.735,uv.y));
  place*=power;
  vec2 q=(uv-heart)*vec2(1.0,call_aspect);
  float dist=length(q)+0.0001;
  float phase=(rival?great_heart(uv):dist)*62.0*(call_aspect<1.0?1.7:1.0)-call_clock*5.0+sin(uv.x*17.0+call_clock*1.3)*0.55;
  vec2 shift=q/dist*cos(phase)*0.0085*place/vec2(1.0,call_aspect);
  shift.x+=sin(uv.y*70.0-call_clock*3.1)*0.0030*place;
  return vec4(shift,pow(0.5+0.5*sin(phase),5.0),place);
 }
"""

var back: Sprite2D
var middle: Sprite2D
var lights: Array[PointLight2D]=[]
var smoke: Array[CPUParticles2D]=[]
var motes: CPUParticles2D
var board_size=Vector2.ZERO
var theme_index=-1
var portrait_mode=false
var battle=false
var offset=Vector2.ZERO
var room_light=Color.WHITE
var spell_light=Color.WHITE
var spell_left=0.0
var torch_power=[1.0,1.0]

func _ready() -> void:
 back=layer("Fundo")
 middle=layer("Meio")
 middle.light_mask=2
 middle.material=material(CALL_WAVES+"""
 uniform float heart_beat=0.0;
 uniform vec2 flames=vec2(1.0);
 uniform vec3 river_tint:source_color=vec3(0.25,0.77,1.0);
 uniform float river_power=0.0;
 uniform float river_clock=0.0;
 uniform vec3 call_tint:source_color=vec3(1.0,0.8,0.3);
 // Two shock waves (place, age, strength) and one whirlpool (place, turn) bend the painted table.
 uniform vec4 wave_a=vec4(0.0);
 uniform vec4 wave_b=vec4(0.0);
 uniform vec4 whirl=vec4(0.0);
 uniform float aspect=1.0;
 // The half of the loser (player, rival) breaks in two.
 uniform vec2 split=vec2(0.0);
 vec3 ripple(vec4 w,vec2 uv) {
  vec2 q=(uv-w.xy)*vec2(1.0,aspect);
  float dist=length(q)+0.0001;
  float front=(dist-w.z*0.95)/0.075;
  float ring=exp(-front*front)*exp(-w.z*2.6)*w.w;
  return vec3(-q/dist*ring*0.030/vec2(1.0,aspect),ring);
 }
 void fragment() {
  vec2 p=UV;
  vec2 bent=UV;
  float glow=0.0;
  float hole=0.0;
  if (wave_a.w>0.0) { vec3 r=ripple(wave_a,UV);bent+=r.xy;glow+=r.z; }
  if (wave_b.w>0.0) { vec3 r=ripple(wave_b,UV);bent+=r.xy;glow+=r.z; }
  if (whirl.z>0.0) {
   vec2 q=(UV-whirl.xy)*vec2(1.0,aspect);
   float near=exp(-dot(q,q)*30.0)*whirl.z;
   float turn=near*3.4;
   q=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*q*(1.0+near*0.85);
   bent=whirl.xy+q/vec2(1.0,aspect);
   hole=exp(-dot(q,q)*60.0)*whirl.z;
  }
  float broken=p.y<0.452?split.y:split.x;
  float abyss=0.0;
  if (broken>0.0 && p.y>0.13 && p.y<0.735) {
   float far=p.y<0.452?(0.452-p.y)/0.32:(p.y-0.452)/0.28;
   float seam=0.5+0.022*sin(p.y*47.0)+0.013*sin(p.y*113.0+1.0)+0.006*sin(p.y*291.0);
   float gap=broken*0.062*(0.25+0.9*far);
   float d=p.x-seam;
   abyss=1.0-smoothstep(gap-0.004,gap,abs(d));
   bent.x-=sign(d)*gap*smoothstep(0.46,0.05,abs(d));
   glow+=(1.0-smoothstep(gap,gap+0.012,abs(d)))*(1.0-abyss)*1.4;
  }
  vec4 call=call_wave(UV);
  bent+=call.xy;
  if (glow!=0.0 || whirl.z>0.0 || broken>0.0 || call.w>0.0) {
   COLOR=texture(TEXTURE,clamp(bent,vec2(0.002),vec2(0.998)));
   COLOR.rgb*=(1.0+glow*0.55)*(1.0-hole*0.88);
  }
  // The hall behind is seen where the table is not. Its colour stays there in the file.
  float cover=clamp(COLOR.a*2.0-1.0,0.0,1.0);
  COLOR.a=1.0;
  // The painted flames live: they flicker, and go out with the torch.
  if (UV.y>0.60 && UV.y<0.74 && min(UV.x,1.0-UV.x)<0.19) {
   float power=UV.x<0.5?flames.x:flames.y;
   vec2 f=vec2(min(UV.x,1.0-UV.x)-0.094,(UV.y-0.672)*call_aspect);
   float near=exp(-dot(f,f)*mix(330.0,1500.0,step(call_aspect,1.0)));
   float fire=smoothstep(0.25,0.75,COLOR.g)*step(COLOR.b,COLOR.g*0.92)*step(UV.y,0.690);
   float flicker=0.10*sin(call_clock*9.0+UV.x*40.0)*sin(call_clock*5.3+UV.y*90.0);
   COLOR.rgb*=1.0+near*fire*flicker;
   COLOR.rgb=mix(COLOR.rgb,mix(COLOR.rgb*0.30,vec3(0.055,0.022,0.018),fire),near*clamp(1.0-power,0.0,1.0));
  }
  // The river runs from the medallion to both walls. Only water is touched: it is the blue part.
  if (abs(UV.y-0.452)<0.020) {
   float far=abs(UV.x-0.5);
   vec2 drift=vec2(sin(UV.y*620.0+river_clock*2.6)*0.0016,sin(far*85.0-river_clock*4.2)*0.0010);
   vec4 water=texture(TEXTURE,UV+drift);
   float wet=smoothstep(0.02,0.20,min(COLOR.b-COLOR.r,water.b-water.r))*smoothstep(0.045,0.07,far);
   vec3 flow=water.rgb;
   float light=dot(flow,vec3(0.25,0.45,0.30));
   flow=mix(flow,river_tint*(0.20+light*1.55),river_power*0.80);
   float glint=pow(0.5+0.5*sin(far*70.0-river_clock*3.4+sin(UV.y*480.0+far*31.0)*1.5),7.0);
   flow+=mix(vec3(0.55,0.85,1.0),river_tint+vec3(0.25),river_power)*glint*(0.28+0.30*river_power);
   COLOR.rgb=mix(COLOR.rgb,flow,wet);
  }
  // The great heart lights the cloth around it at each beat.
  if (UV.y<0.42) {
   float d=max(great_heart(UV),0.0);
   COLOR.rgb*=1.0-0.45*exp(-d*30.0);
   COLOR.rgb+=vec3(0.60,0.05,0.04)*exp(-d*11.0)*(0.06+0.26*heart_beat)*(1.0-abyss);
  }
  COLOR.rgb+=call_tint*call.w*(0.10+0.62*call.z)*(UV.y<0.452?mix(0.35,1.0,smoothstep(-0.02,0.01,great_heart(bent))):1.0);
  COLOR=mix(COLOR,vec4(0.015,0.006,0.025,1.0),abyss);
  COLOR.a*=cover;
 }
 """)
 var haze=radial(Color.WHITE,Color.TRANSPARENT)
 for i in range(2):
  var lamp=PointLight2D.new()
  lamp.name="LuzTocha%d"%i
  lamp.texture=haze
  lamp.range_item_cull_mask=2
  lamp.texture_scale=3.0
  lamp.energy=0.55
  add_child(lamp)
  lights.append(lamp)
  var plume=particles(6,2.5,haze)
  plume.spread=20
  plume.gravity=Vector2(4,-5)
  plume.initial_velocity_min=8
  plume.initial_velocity_max=18
  plume.scale_amount_min=0.18
  plume.scale_amount_max=0.50
  plume.color=Color(0.65,0.61,0.64,0.20)
  smoke.append(plume)
 motes=particles(18,5.0,haze)
 motes.emission_shape=CPUParticles2D.EMISSION_SHAPE_RECTANGLE
 motes.spread=150
 motes.gravity=Vector2(2,-1)
 motes.initial_velocity_min=4
 motes.initial_velocity_max=12
 motes.scale_amount_min=0.025
 motes.scale_amount_max=0.07

func layer(label: String) -> Sprite2D:
 var sprite=Sprite2D.new()
 sprite.name=label
 add_child(sprite)
 return sprite

func material(fragment: String) -> ShaderMaterial:
 var shader=Shader.new()
 shader.code="shader_type canvas_item;\n"+fragment
 var result=ShaderMaterial.new()
 result.shader=shader
 return result

func radial(center: Color,edge: Color) -> GradientTexture2D:
 var gradient=Gradient.new()
 gradient.offsets=PackedFloat32Array([0.0,0.28,1.0])
 gradient.colors=PackedColorArray([center,Color(center,0.45),edge])
 var texture=GradientTexture2D.new()
 texture.width=128
 texture.height=128
 texture.fill=GradientTexture2D.FILL_RADIAL
 texture.fill_from=Vector2(0.5,0.5)
 texture.fill_to=Vector2(1,0.5)
 texture.gradient=gradient
 return texture

func particles(count: int,duration: float,texture: Texture2D) -> CPUParticles2D:
 var node=CPUParticles2D.new()
 node.emitting=false
 node.texture=texture
 node.amount=count
 node.lifetime=duration
 node.fixed_fps=20
 node.direction=Vector2.UP
 var fade=Gradient.new()
 fade.offsets=PackedFloat32Array([0.0,0.24,0.68,1.0])
 fade.colors=PackedColorArray([Color.TRANSPARENT,Color.WHITE,Color(1,1,1,0.50),Color.TRANSPARENT])
 node.color_ramp=fade
 add_child(node)
 return node

func configure(area: Vector2,theme: int,is_portrait: bool,in_battle: bool) -> void:
 if area==board_size and theme==theme_index and is_portrait==portrait_mode and battle==in_battle:return
 board_size=area
 theme_index=theme
 portrait_mode=is_portrait
 battle=in_battle
 var config: Dictionary=THEMES[theme]
 var path: String=config.portrait if is_portrait else config.wide
 if not back.texture or back.texture.resource_path!=path:
  back.texture=load(path)
 var texture: Texture2D=back.texture
 var fill=Vector2.ONE*maxf(area.x/texture.get_width(),area.y/texture.get_height())
 back.scale=fill*1.075
 middle.texture=TABLES[int(is_portrait)]
 middle.scale=area/middle.texture.get_size()
 middle.visible=battle
 motes.position=area/2
 motes.emission_rect_extents=area*0.49
 motes.color=Color(config.motes,0.62)
 for i in range(lights.size()):
  lights[i].position=torch_position(i)
  smoke[i].position=lights[i].position
  lights[i].color=config.torch
  lights[i].texture_scale=clampf(area.x*0.29/128,1.8,4.0)
 apply_layers()

func bend(waves: Array,whirl: Vector4) -> void:
 middle.material.set_shader_parameter('wave_a',waves[0])
 middle.material.set_shader_parameter('wave_b',waves[1])
 middle.material.set_shader_parameter('whirl',whirl)
 middle.material.set_shader_parameter('aspect',board_size.y/maxf(1.0,board_size.x))

func call_table(strength: Vector2,reach: float,heart: Rect2,tint: Color,time: float,cracks: ShaderMaterial) -> void:
 for surface in [middle.material,cracks]:
  surface.set_shader_parameter('calls',strength)
  surface.set_shader_parameter('call_floor',reach)
  surface.set_shader_parameter('call_clock',time)
  surface.set_shader_parameter('heart_box',Vector4(heart.get_center().x/board_size.x,heart.end.y/board_size.y,heart.size.x/board_size.x,heart.size.y/board_size.y))
  surface.set_shader_parameter('call_aspect',board_size.y/maxf(1.0,board_size.x))
 middle.material.set_shader_parameter('call_tint',tint)

func torch_position(index: int) -> Vector2:
 return board_size*Vector2(0.094 if index==0 else 0.906,0.672)

func illuminate(element: String) -> void:
 spell_light=ELEMENT_LIGHT.get(element,Color(1.10,0.93,1.23))
 spell_left=1.35

func reset_motion() -> void:
 offset=Vector2.ZERO
 spell_left=0.0
 room_light=Color.WHITE
 apply_layers()
 set_particles(false)

func set_particles(enabled: bool) -> void:
 motes.visible=enabled
 motes.emitting=enabled
 for plume in smoke:
  plume.visible=enabled and battle
  plume.emitting=plume.visible

func advance(delta: float,lean: Vector2,reduced: bool,clock: float) -> void:
 set_particles(not reduced and battle)
 if reduced:
  offset=Vector2.ZERO
  room_light=Color.WHITE
  spell_left=0.0
 else:
  var target=lean.limit_length()*minf(16.0,board_size.x*0.016) if battle else Vector2.ZERO
  var blend=1.0-exp(-delta*7.0)
  offset=offset.lerp(target,blend)
  spell_left=maxf(0,spell_left-delta)
  var desired=Color.WHITE.lerp(spell_light,smoothstep(0.0,1.15,spell_left)) if battle else Color.WHITE
  room_light=room_light.lerp(desired,1.0-exp(-delta*11.0))
 for i in range(lights.size()):
  var lamp=lights[i]
  lamp.enabled=battle
  var flicker=1.0 if reduced else 1.0+0.13*sin(clock*8.0+i*2.1)+0.07*sin(clock*17.0+i)
  lamp.energy=0.57*flicker*(1.0 if reduced else torch_power[i])*clampf((room_light.r+room_light.g+room_light.b)/3.0,0.45,1.45)
 apply_layers()

func apply_layers() -> void:
 if theme_index<0:return
 var center=board_size/2
 back.position=center-offset*0.54
 middle.position=center
 back.modulate=room_light*THEMES[theme_index].hall
 middle.modulate=room_light*THEMES[theme_index].tray
