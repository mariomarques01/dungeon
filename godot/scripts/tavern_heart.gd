extends Node2D
# The life of both players in one crystal. Above, the great heart of the rival runs down in two
# shoulders that become the border of its half; below, the border comes back to the small heart
# of the player. The border is the life: it goes out from the river towards the heart. The great
# heart also holds one shard for each point of life: a wound breaks them away, opening the dark
# case behind, and healing brings them back.
# The stone, its light and the measures below come from scripts/art/ember_arena.py.
const STONE=preload('res://tavern_assets/royal/crystal_heart.webp')
const HALO=preload('res://tavern_assets/royal/crystal_halo.webp')
const SHARDS=30
const FALL=1.05
const RETURN=0.45
# Measures of the painting: 852 points wide, with the middle of the heart at 426.
const WIDE=852.0
const MID=426.0
const CREST=182.0
const TIP=472.0
# Up to here, from the middle, it is the heart; then the shoulder, up to the border.
const CORE=264.0
const EDGE=410.0
const STONE_AT=Vector2(10,170)
const HALO_AT=Rect2(0,96,852,384)
# Right side of the heart, from the dip to the tip.
const LOBE=[Vector2(0,274),Vector2(8,250),Vector2(22,228),Vector2(42,209),Vector2(69,194),Vector2(96,185),Vector2(132,182),Vector2(169,188),Vector2(202,203),Vector2(229,223),Vector2(249,245),Vector2(264,268),Vector2(264,345),Vector2(239,345),Vector2(209,352),Vector2(174,364),Vector2(139,377),Vector2(109,388),Vector2(79,402),Vector2(54,416),Vector2(29,434),Vector2(10,452),Vector2(0,472)]
# Both borders, on the right, in parts of the screen: x from 0 to 852 and y from 0 to 1500.
const RIVAL_LINE=[Vector2(832,392),Vector2(832,460),Vector2(832,540),Vector2(831,590),Vector2(825,622),Vector2(810,643),Vector2(782,654),Vector2(754,657)]
const PLAYER_LINE=[Vector2(478,986),Vector2(520,996),Vector2(562,983),Vector2(598,955),Vector2(640,950),Vector2(676,960),Vector2(702,986),Vector2(742,967),Vector2(780,938),Vector2(807,906),Vector2(825,868),Vector2(832,830),Vector2(832,772),Vector2(825,738),Vector2(810,712),Vector2(782,698),Vector2(754,694)]
# Part of the rival's life that is in the shoulders.
const SHOULDER=0.24
# Half width of the drawing of a border, also written in its shader.
const GLOW=30.0
var v
# The heart itself, without the shoulders, on this screen.
var box=Rect2()
var outline=PackedVector2Array()
# Each shard: its pieces, middle, order and chance. The last of the list is the first to fall.
var shards=[]
# 0 is in place, 1 is gone.
var gone=[]
var jolt=0.0
var shown=''
# Heart beat from 0 to 1, shared with the cloth.
var beat=0.0
var pulse_time=0.0
var built=''
# How many times the shards were drawn: a heart in peace is drawn once.
var drawings=0
var size=1.0
# Light of the great crystal; `case` is the dark place that the shards leave.
var halo: MeshInstance2D
var case: MeshInstance2D
var shoulders: MeshInstance2D
# Borders of the player and of the rival: [right, left].
var borders=[[],[]]
var paths=[[],[]]

const CRYSTAL="""
shader_type canvas_item;
render_mode unshaded;
uniform float beat=0.0;
uniform float call=0.0;
uniform float heat=0.0;
uniform float clock=0.0;
uniform float harm=0.0;
uniform float level=1.0;
uniform float trail=1.0;
uniform vec4 light=vec4(1.0);
varying vec4 info;
// A power of a negative number is not defined in every driver.
float sq(float x){ return x*x; }
void vertex(){ info=COLOR; }
// The painted stone, alive: the fire inside breathes and a reflection crosses the facets.
vec3 alive(vec3 c,vec2 p){
 float shine=dot(c,vec3(0.30,0.45,0.25));
 float fire=smoothstep(0.18,0.75,c.g)*step(c.b,c.g*0.9);
 float flicker=0.5+0.5*sin(clock*2.3+p.x*19.0)*sin(clock*1.7-p.y*23.0+p.x*7.0);
 c*=0.93+0.15*sin(clock*1.1+shine*26.0+p.x*5.0)*smoothstep(0.02,0.3,shine)+0.05;
 c+=vec3(0.95,0.40,0.05)*fire*(0.24*flicker+0.42*beat);
 float middle=exp(-dot(p*vec2(3.0,2.4),p*vec2(3.0,2.4)));
 c+=vec3(0.75,0.05,0.03)*middle*c.r*(0.03+0.42*beat);
 float run=fract(clock*0.11)*2.6-1.3;
 float sheen=exp(-sq((p.x+p.y*0.45-run)*9.0));
 c+=vec3(1.0,0.62,0.60)*sheen*(0.10+shine*1.1)*0.55;
 float wave=pow(0.5+0.5*sin(length(p*vec2(1.0,1.3))*26.0-clock*6.0),3.0)*call;
 c+=mix(vec3(0.85,0.50,0.14),vec3(1.0,0.25,0.08),heat)*wave*(0.12+shine*0.9);
 return c*(1.0+0.12*call);
}
"""
const LINE="""
shader_type canvas_item;
render_mode unshaded,blend_premul_alpha;
uniform float level=1.0;
uniform float trail=1.0;
uniform float beat=0.0;
uniform float wave=9.0;
uniform float call=0.0;
uniform float danger=0.0;
uniform float clock=0.0;
uniform float span=600.0;
uniform float start=0.0;
float sq(float x){ return x*x; }
uniform vec4 light=vec4(1.0);
void fragment(){
 float d=UV.y*30.0;
 float along=UV.x*span;
 float left=(level-UV.x)*span;
 float lit=smoothstep(-2.0,2.0,left)*step(0.001,level);
 float burn=smoothstep(-2.0,2.0,(trail-UV.x)*span)*(1.0-lit);
 // At the river it turns into the golden rail; at the heart it leaves from the crystal.
 float rest=(1.0-UV.x)*span;
 float gold=1.0-smoothstep(8.0,55.0,rest);
 float tail=smoothstep(0.0,22.0,rest)*smoothstep(0.0,14.0,(UV.x-start)*span);
 // Two threads of crystal with red glass between them.
 float outer=exp(-sq((d+2.9)/1.0));
 float inner=exp(-sq((d-2.9)/0.9));
 float glass=1.0-smoothstep(2.6,4.4,abs(d));
 float hot=pow(0.5+0.5*sin(along*0.021+sin(along*0.0077)*3.0-clock*0.5),7.0);
 float run=exp(-sq((UV.x-wave)*7.0));
 vec3 thread=mix(vec3(1.0,0.10,0.055),vec3(1.0,0.74,0.52),clamp(hot*0.9+run*0.55+danger*0.25*(1.0+beat),0.0,1.0));
 thread=mix(thread,vec3(1.0,0.52,0.12),gold*0.8);
 vec3 c=thread*(outer+inner*0.92)+vec3(0.42,0.012,0.020)*glass*(0.75+0.9*hot);
 float glow=exp(-abs(d)/5.5)*0.42+exp(-abs(d)/14.0)*0.20;
 vec3 shine=vec3(1.0,0.055,0.025)*glow*(0.85+0.55*hot+0.75*run+0.35*beat+0.5*call);
 shine*=1.0-smoothstep(0.75,1.0,abs(UV.y));
 // Without life the crystal is dark: only its edges are seen.
 vec3 off=vec3(0.10,0.030,0.040)*glass+vec3(0.20,0.085,0.090)*(outer+inner)*0.75;
 vec3 lost=vec3(1.0,0.86,0.62)*glass+vec3(1.0,0.45,0.15)*glow;
 float spark=exp(-left*left/60.0)*step(0.004,level)*step(level,0.996);
 vec3 rgb=(c+shine)*lit+off*(1.0-lit)*(1.0-burn)+lost*burn;
 rgb+=vec3(1.0,0.62,0.25)*spark*(exp(-abs(d)/5.0)*1.3);
 float a=max(glass,max(outer,inner)*0.9)*0.92;
 COLOR=vec4(min(rgb,vec3(1.0))*light.rgb*light.a*tail,a*light.a*tail);
}
"""

func _init(view) -> void:
 v=view
 halo=layer("""
shader_type canvas_item;
render_mode unshaded,blend_add;
uniform sampler2D stone:source_color,filter_linear;
uniform float beat=0.0;
uniform float call=0.0;
uniform float clock=0.0;
uniform float harm=0.0;
uniform vec4 light=vec4(1.0);
void fragment(){
 vec3 c=texture(stone,UV).rgb;
 vec2 p=(UV-vec2(0.5,0.46))*vec2(2.2,1.0);
 // Rays turn slowly around the heart and sparks climb from it.
 float turn=atan(p.x,-p.y);
 float ray=0.5+0.5*sin(turn*23.0+clock*0.35)*sin(turn*37.0-clock*0.5);
 c*=1.02+0.34*ray+0.55*beat+0.35*call;
 vec2 g=vec2(UV.x*34.0,UV.y*15.0+clock*0.8);
 vec2 cell=floor(g);
 float chance=fract(sin(dot(cell,vec2(12.98,78.23)))*43758.5);
 vec2 at=fract(g)-vec2(0.2+0.6*chance,0.2+0.6*fract(chance*7.7));
 float spark=(1.0-smoothstep(0.0,0.020,dot(at,at)))*step(0.90,chance);
 float around=(1.0-smoothstep(0.12,0.52,length(vec2(p.x*0.8,p.y))))*(1.0-smoothstep(0.24,0.42,UV.y))*smoothstep(0.02,0.16,UV.y);
 c+=vec3(1.0,0.24,0.06)*spark*around*(0.5+0.5*sin(clock*3.0+chance*40.0));
 COLOR=vec4(c*(1.0-0.75*harm)*step(harm,0.99)*light.rgb*light.a,1.0);
}
""")
 halo.material.set_shader_parameter('stone',HALO)
 case=layer(CRYSTAL+"""
void fragment(){
 vec3 c=texture(TEXTURE,UV).rgb;
 vec2 p=(UV-vec2(0.5,0.42))*vec2(2.05,1.0);
 float ember=exp(-dot(p*vec2(2.6,2.6),p*vec2(2.6,2.6)))*(1.0-smoothstep(0.93,1.0,harm));
 float smoke=0.5+0.5*sin(p.x*17.0+sin(p.y*14.0+clock*0.7)*1.8+clock*0.5)*sin(p.y*19.0-clock*0.9+p.x*6.0);
 float ghost=dot(c,vec3(0.25,0.5,0.25));
 // Dark hollow glass: the cut is still seen in it, and the last embers below.
 vec3 dark=vec3(0.075,0.012,0.022)+vec3(0.72,0.15,0.15)*(ghost*0.7+ghost*ghost*1.6);
 dark+=vec3(0.55,0.045,0.020)*ember*(0.22+0.30*smoke+0.50*beat);
 COLOR=vec4(dark*light.rgb,texture(TEXTURE,UV).a*light.a);
}
""")
 shoulders=layer(CRYSTAL+"""
void fragment(){
 vec4 t=texture(TEXTURE,UV);
 vec2 p=(UV-vec2(0.5,0.42))*vec2(2.05,1.0);
 vec3 c=alive(t.rgb,p);
 // Its share of the life goes out like the rest of the border.
 float lit=smoothstep(-0.006,0.006,level-info.r)*step(0.001,level);
 float burn=smoothstep(-0.006,0.006,trail-info.r)*(1.0-lit);
 float ghost=dot(t.rgb,vec3(0.25,0.5,0.25));
 vec3 dark=vec3(0.075,0.012,0.022)+vec3(0.72,0.15,0.15)*(ghost*0.7+ghost*ghost*1.6);
 // The root goes dark together with the heart, so no straight cut is seen between them.
 lit*=mix(1.0,smoothstep(0.0,0.13,info.r+(p.y+0.05)*0.10),smoothstep(0.08,0.35,harm));
 c=mix(dark,c,lit)+vec3(1.0,0.72,0.42)*burn*(0.35+dot(t.rgb,vec3(0.4)));
 COLOR=vec4(c*light.rgb,t.a*light.a);
}
""")
 for node in [case,shoulders]:node.texture=STONE
 var stone=ShaderMaterial.new()
 stone.shader=Shader.new()
 # Only the stone swells: its children, the borders, stay in place.
 stone.shader.code=CRYSTAL.replace('void vertex(){ info=COLOR; }','uniform float swell=1.0;\nuniform vec2 pivot=vec2(0.0);\nvoid vertex(){ info=COLOR;VERTEX=pivot+(VERTEX-pivot)*swell; }')+"""
void fragment(){
 vec4 t=texture(TEXTURE,UV);
 vec2 p=(UV-vec2(0.5,0.42))*vec2(2.05,1.0);
 vec3 c=alive(t.rgb,p);
 // Edges of a broken stone.
 float gap=info.r/max(fwidth(info.r),0.00001);
 float edge=1.0-smoothstep(0.5,2.2,gap);
 float facet=1.0-smoothstep(1.5,7.0,gap);
 c=mix(c,vec3(0.13,0.0,0.01),facet*info.g*0.55);
 c=mix(c,vec3(1.0,0.46,0.26),edge*info.g*0.72);
 c+=vec3(1.0,0.48,0.22)*info.b*(0.35+t.g);
 COLOR=vec4(c*light.rgb,t.a*info.a*light.a);
}
"""
 material=stone
 for side in range(2):
  for wing in range(2):
   var line=layer(LINE)
   borders[side].append(line)
 for node in [halo,case,shoulders]:node.show_behind_parent=true
 gone.resize(SHARDS)
 gone.fill(0.0)
 build()

func layer(code: String) -> MeshInstance2D:
 var node=MeshInstance2D.new()
 # The shader goes in first: a material without one is not seen by the renderer.
 var skin=ShaderMaterial.new()
 skin.shader=Shader.new()
 skin.shader.code=code
 node.material=skin
 add_child(node)
 return node

func reset() -> void:
 gone.fill(0.0)
 jolt=0.0

func missing() -> int:
 return SHARDS-clampi(int(v.game.rules.players[1].health),0,SHARDS)

# ------------------------------------------------------------------ places
# From the painting to the screen. The heart keeps its shape; only the shoulders reach further,
# more at their root, which is level, than at their end, which falls along the border.
func place(point: Vector2) -> Vector2:
 var away=absf(point.x-MID)
 var out=away*size
 if away>CORE:
  var t=clampf((away-CORE)/(EDGE-CORE),0.0,1.0)
  out+=(v.layout.w*EDGE/WIDE-EDGE*size)*(1.0-pow(1.0-t,2.2))
 return Vector2(v.layout.w/2+out*signf(point.x-MID),box.end.y+(point.y-TIP)*size)

# The heart takes what is free above the creatures.
static func fit(screen: Vector2,upright: bool) -> Rect2:
 var tip=screen.y*(0.2475 if upright else 0.247)
 var tall=minf(screen.x/WIDE*(TIP-CREST),tip-screen.y*(0.030 if upright else 0.018))
 var wide=tall/(TIP-CREST)*CORE*2
 return Rect2((screen.x-wide)/2,tip-tall,wide,tall)

func spot(point: Vector2) -> Vector2:
 return (point-STONE_AT)/STONE.get_size()

# Right (0) or left (1) border of a side, from the heart to the river: points, normals and
# lengths. The first stretch of the rival is the shoulder, which has its own drawing.
func border(side: int,wing: int) -> Dictionary:
 fit_screen()
 return paths[side][wing]

func path_of(side: int,way: float) -> Dictionary:
 var screen=Vector2(v.layout.w,v.layout.h)
 var line=PackedVector2Array()
 if side==1:
  line.append(place(Vector2(825,430)))
  line.append(place(Vector2(830,450)))
 # Lying down, the small heart is lower than in the painting.
 var drop: float=v.layout.life[0].y-994.0/1500.0*screen.y
 for point in RIVAL_LINE if side==1 else PLAYER_LINE:
  var at=Vector2(point.x/WIDE*screen.x,point.y/1500.0*screen.y)
  if side==0:
   at.y+=drop*smoothstep(860.0,985.0,point.y)
   if line.is_empty():at.x=screen.x/2+(point.x-MID)*v.layout.life_scale[0]*1.10
  # Where the shoulder ends lower, the first points of the line are not needed.
  if side==1 and point.y<590 and at.y<line[-1].y+6:continue
  line.append(at)
 for turn in range(3):
  var soft=PackedVector2Array([line[0]])
  for i in range(line.size()-1):
   soft.append(line[i].lerp(line[i+1],0.25));soft.append(line[i].lerp(line[i+1],0.75))
  soft.append(line[-1]);line=soft
 if way<0:
  for i in range(line.size()):line[i].x=screen.x-line[i].x
 var normals=PackedVector2Array();var lengths=PackedFloat32Array();var total=0.0
 for i in range(line.size()):
  normals.append((line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized().orthogonal()*way)
  if i>0:total+=line[i-1].distance_to(line[i])
  lengths.append(total)
 return {'points':line,'normals':normals,'lengths':lengths,'total':total}

func fit_screen() -> void:
 var key='%s %s'%[v.layout.w,v.layout.h]
 if built==key:return
 built=key
 shown=''
 box=v.layout.great_heart
 size=box.size.y/(TIP-CREST)
 for side in range(2):
  paths[side]=[path_of(side,1.0),path_of(side,-1.0)]
  for wing in range(2):borders[side][wing].mesh=strip(paths[side][wing],SHOULDER if side==1 else 0.0,borders[side][wing].material)
 shoulders.mesh=shoulder_mesh()
 case.mesh=case_mesh()
 var corners=PackedVector2Array();var spots=PackedVector2Array();var order=PackedInt32Array()
 for i in range(9):
  # The light follows the shoulders when they reach further.
  var x=HALO_AT.size.x*i/8.0
  var at=place(Vector2(clampf(x,MID-EDGE,MID+EDGE),0)).x+(x-clampf(x,MID-EDGE,MID+EDGE))*size
  for y in [0.0,1.0]:
   corners.append(Vector2(at,box.end.y+(HALO_AT.position.y+HALO_AT.size.y*y-TIP)*size))
   spots.append(Vector2(i/8.0,y))
  if i>0:order.append_array([i*2-2,i*2,i*2-1,i*2-1,i*2,i*2+1])
 halo.mesh=mesh_of(corners,spots,PackedColorArray(),order)

static func mesh_of(points: PackedVector2Array,spots: PackedVector2Array,colors: PackedColorArray,indices: PackedInt32Array) -> ArrayMesh:
 var data=[]
 data.resize(Mesh.ARRAY_MAX)
 data[Mesh.ARRAY_VERTEX]=points
 data[Mesh.ARRAY_TEX_UV]=spots
 if not colors.is_empty():data[Mesh.ARRAY_COLOR]=colors
 data[Mesh.ARRAY_INDEX]=indices
 var mesh=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 return mesh

# x of the drawing runs with the life, from `first` to 1; y crosses the line.
func strip(path: Dictionary,first: float,skin: ShaderMaterial) -> ArrayMesh:
 var points=PackedVector2Array();var spots=PackedVector2Array();var order=PackedInt32Array()
 var wide=GLOW*clampf(v.layout.life_scale[1],0.70,1.0)
 for i in range(path.points.size()):
  var share=lerpf(first,1.0,path.lengths[i]/path.total)
  points.append_array([path.points[i]-path.normals[i]*wide,path.points[i]+path.normals[i]*wide])
  spots.append_array([Vector2(share,-1),Vector2(share,1)])
  if i>0:
   var n=i*2
   order.append_array([n-2,n-1,n,n-1,n+1,n])
 skin.set_shader_parameter('start',first)
 skin.set_shader_parameter('span',path.total/(1.0-first))
 return mesh_of(points,spots,PackedColorArray(),order)

func shoulder_mesh() -> ArrayMesh:
 var points=PackedVector2Array();var spots=PackedVector2Array();var colors=PackedColorArray();var order=PackedInt32Array()
 for way in [1.0,-1.0]:
  var first=points.size()
  for i in range(25):
   var t=i/24.0
   # It begins a little inside the heart, so no light passes between them.
   var x=MID+way*lerpf(CORE-4.0,EDGE+3.0,t)
   for y in [250.0,456.0]:
    points.append(place(Vector2(x,y)))
    spots.append(spot(Vector2(x,y)))
    colors.append(Color(t*SHOULDER,0,0))
   if i>0:
    var n=first+i*2
    order.append_array([n-2,n-1,n,n-1,n+1,n])
 return mesh_of(points,spots,colors,order)

func case_mesh() -> ArrayMesh:
 var points=PackedVector2Array();var spots=PackedVector2Array()
 for point in outline:
  points.append(place(point))
  spots.append(spot(point))
 return mesh_of(points,spots,PackedColorArray(),Geometry2D.triangulate_polygon(outline))

# ------------------------------------------------------------------ the shards
func build() -> void:
 outline=PackedVector2Array()
 for point in LOBE:outline.append(Vector2(MID+point.x,point.y))
 # The texture has the exact edge: the cut stays just outside of it.
 for i in range(LOBE.size()-2,0,-1):outline.append(Vector2(MID-LOBE[i].x,LOBE[i].y))
 var grown=Geometry2D.offset_polygon(outline,3.0)
 if not grown.is_empty():
  outline=PackedVector2Array(Array(grown[0]).map(func(point):return Vector2(clampf(point.x,MID-CORE,MID+CORE),point.y)))
 var area=Rect2(MID-CORE,CREST-6,CORE*2,TIP-CREST+12)
 var random=RandomNumberGenerator.new()
 random.seed=1977
 var seeds=[]
 while seeds.size()<SHARDS:
  var point=area.position+Vector2(random.randf(),random.randf())*area.size
  if Geometry2D.is_point_in_polygon(point,outline):seeds.append(point)
 var cells=[]
 # A few rounds spread the seeds, so no shard is a crumb.
 for round_index in range(3):
  cells=[]
  # The seeds move together after the cut, so neighbours share the same edges.
  var moved=seeds.duplicate()
  for i in range(SHARDS):
   var cell=PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
   for j in range(SHARDS):
    if i!=j:cell=cut(cell,(seeds[i]+seeds[j])/2,seeds[j]-seeds[i])
   var pieces=Geometry2D.intersect_polygons(cell,outline)
   cells.append(pieces)
   var middle_sum=Vector2.ZERO
   var weight=0.0
   for part in pieces:
    var share=area_of(part)
    middle_sum+=centre_of(part)*share
    weight+=share
   if weight>0:moved[i]=middle_sum/weight
  if round_index<2:seeds=moved
 shards=[]
 # The heart is eaten from the rim to the middle, where the number is.
 var core=Vector2(MID,328)
 for i in range(SHARDS):
  var away: Vector2=(seeds[i]-core)/Vector2(CORE,150)
  shards.append({'pieces':cells[i],'at':seeds[i],'order':away.length()+random.randf()*0.30,'shade':random.randf(),'spin':random.randf_range(-1,1)})
 shards.sort_custom(func(a,b):return a.order<b.order)

static func cut(cell: PackedVector2Array,at: Vector2,normal: Vector2) -> PackedVector2Array:
 var kept=PackedVector2Array()
 for i in range(cell.size()):
  var a=cell[i]
  var b=cell[(i+1)%cell.size()]
  var da=(a-at).dot(normal)
  var db=(b-at).dot(normal)
  if da<=0:kept.append(a)
  if (da<0 and db>0) or (da>0 and db<0):kept.append(a.lerp(b,da/(da-db)))
 return kept

static func area_of(line: PackedVector2Array) -> float:
 var total=0.0
 for i in range(line.size()):total+=line[i].cross(line[(i+1)%line.size()])
 return absf(total)/2

static func centre_of(line: PackedVector2Array) -> Vector2:
 var total=Vector2.ZERO
 for point in line:total+=point
 return total/maxi(1,line.size())

func advance(delta: float) -> void:
 visible=v.game.screen=='battle' and v.layout.has('great_heart')
 if not visible:return
 fit_screen()
 var calm: bool=v.game.reduced_motion
 var lost=missing()
 for i in range(SHARDS):
  var wanted=1.0 if i>=SHARDS-lost else 0.0
  if gone[i]==0.0 and wanted==1.0:jolt=1.0
  # Shards of the same blow leave one after the other.
  var pace=1.0/FALL if wanted==1.0 else -1.0/RETURN
  gone[i]=wanted if calm else clampf(gone[i]+delta*pace*(0.75+0.5*shards[i].shade),0.0,1.0)
 jolt=0.0 if calm else maxf(0.0,jolt-delta*2.8)
 var calling: float=v.calling[1]
 var harm=lost/float(SHARDS)
 # Two knocks and a rest, faster when the life is short; a heart without life is still.
 pulse_time=fposmod(pulse_time+delta/lerpf(1.25,0.68,harm),1.0)
 beat=0.0 if calm or lost==SHARDS else minf(1.0,exp(-pow((pulse_time-0.12)/0.055,2))+0.62*exp(-pow((pulse_time-0.34)/0.070,2)))
 # The stone swells down from the line of its shoulders, so it never leaves the border.
 var swell=1.0+beat*(0.022+0.014*calling)+jolt*0.02
 var pivot=Vector2(v.layout.w/2,box.position.y+box.size.y*0.50)
 case.transform=Transform2D(0,Vector2.ONE*swell,0,pivot*(1.0-swell))
 var light=v.room.room_light
 light.a=1.0-v.table.split[1]
 for node in [self,halo,case,shoulders]:
  node.material.set_shader_parameter('beat',beat)
  node.material.set_shader_parameter('call',calling)
  node.material.set_shader_parameter('heat',v.call_heat)
  node.material.set_shader_parameter('clock',0.0 if calm else v.clock)
  node.material.set_shader_parameter('harm',harm)
  node.material.set_shader_parameter('light',light)
 shoulders.material.set_shader_parameter('level',v.life_level[1])
 shoulders.material.set_shader_parameter('trail',v.life_trail[1])
 case.visible=lost>0
 for side in range(2):
  var own=light if side==1 else Color(v.room.room_light,1.0-v.table.split[0])
  for node in borders[side]:
   node.material.set_shader_parameter('level',v.life_level[side])
   node.material.set_shader_parameter('trail',v.life_trail[side])
   node.material.set_shader_parameter('beat',beat if side==1 else v.small_beat)
   # Each beat of the great heart runs along the border.
   node.material.set_shader_parameter('wave',9.0 if calm or side==0 else pulse_time*1.7)
   node.material.set_shader_parameter('call',v.calling[side])
   node.material.set_shader_parameter('danger',1.0 if v.game.rules.players[side].health in range(1,11) else 0.0)
   node.material.set_shader_parameter('clock',0.0 if calm else v.clock)
   node.material.set_shader_parameter('light',own)
 material.set_shader_parameter('swell',swell)
 material.set_shader_parameter('pivot',pivot)
 # A still stone is not drawn again.
 var key='%s %s'%[box,lost]
 var moving=not calm and (jolt>0 or gone.any(func(value):return value>0.0 and value<1.0))
 if moving or key!=shown:
  shown='' if moving else key
  queue_redraw()

func _draw() -> void:
 if built=='':return
 drawings+=1
 var points=PackedVector2Array()
 var colors=PackedColorArray()
 var spots=PackedVector2Array()
 var harm=missing()/float(SHARDS)
 var core=place(Vector2(MID,328))
 # Whole, the stone has no seams: the first wound cracks it.
 var cracked=maxf(clampf(harm*5.0,0.0,1.0),jolt*float(missing()>0))
 # The ones in flight are drawn over the ones still in place.
 for flying in [false,true]:
  for i in range(SHARDS):
   var left: float=gone[i]
   if left>=1.0 or (left>0.0)!=flying:continue
   var shard: Dictionary=shards[i]
   var home=place(shard.at)
   var out=(home-core).normalized()
   var shift: Vector2=out*(harm*1.6+jolt*(3+5*shard.shade)*float(missing()>0))*size
   var turn: float=shard.spin*(harm*0.020+jolt*0.05*float(missing()>0))
   var wide=Vector2.ONE
   var glow=jolt*0.10
   var alpha=1.0
   if flying:
    # It tumbles in depth: it grows towards the player and shows its thin side.
    shift+=out*left*110*size+Vector2(shard.spin*46*left,-60*left+400*left*left)*size
    turn+=shard.spin*left*4.5
    wide=Vector2(cos(left*(5.0+4.0*shard.shade)),1.0)*(1.0+0.35*left)
    glow+=(1-left)*0.45+0.25*absf(sin(left*9.0+shard.shade*6.0))
    alpha=1.0-smoothstep(0.60,1.0,left)
   var where=Transform2D(turn,wide*size,0,home+shift)
   for part in shard.pieces:
    var centre=centre_of(part)
    var rim=Color(0,cracked,glow,alpha)
    var heart=Color(1,cracked,glow,alpha)
    for j in range(part.size()):
     for point in [part[j],part[(j+1)%part.size()],centre]:
      points.append(where*(point-shard.at))
      spots.append(spot(point))
     colors.append_array([rim,rim,heart])
 if not points.is_empty():
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),PackedInt32Array(range(points.size())),points,colors,spots,PackedInt32Array(),PackedFloat32Array(),STONE.get_rid())
