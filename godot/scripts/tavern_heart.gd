extends Node2D
# The great heart of the rival: a cut ruby in a golden frame, with wings that reach both sides
# of the arena. It is a real 3D piece, seen by its own small camera. It holds one shard for each
# point of life: every wound breaks shards away, opening the glowing case behind them, and
# healing brings them back. tavern_jewel.gd builds the meshes.
const Jewel=preload('res://scripts/tavern_jewel.gd')
const SHARDS=30
const FALL=1.05
const RETURN=0.45
# Width of the heart for each unit of height: it never stretches.
const SHAPE=1.18
# Pictures per second: at rest, and while something happens to it.
const SLOW=20.0
const FAST=40.0
# The picture never has more points than this, on any screen.
const MAX_WIDTH=1280.0
# The camera stands this many heights of the picture away.
const DISTANCE=2.6
var v
var box=Rect2()
# In heights of the heart, from its middle, with y upwards.
var outline=PackedVector2Array()
# Each shard: its pieces, middle, order and chance. The last of the list is the first to fall.
var shards=[]
# 0 is in place, 1 is gone.
var gone=[]
var jolt=0.0
# Heart beat from 0 to 1, shared with the border of life and the cloth.
var beat=0.0
var pulse_time=0.0
var swing=0.0
var knock=Vector2.ZERO
var shown=''
var waiting=0.0
# How many pictures were asked of the camera: a still heart asks for none.
var pictures=0
var built=''
var window=Rect2()
var lens: SubViewport
var eye: Camera3D
var heart: Node3D
var ruby: MeshInstance3D
var wings=[]
var skins=[]

func _init(view) -> void:
 v=view
 lens=SubViewport.new()
 lens.own_world_3d=true
 lens.transparent_bg=true
 lens.msaa_3d=Viewport.MSAA_4X
 lens.gui_disable_input=true
 lens.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(lens)
 eye=Camera3D.new()
 eye.keep_aspect=Camera3D.KEEP_HEIGHT
 eye.fov=rad_to_deg(2.0*atan(0.5/DISTANCE))
 lens.add_child(eye)
 heart=Node3D.new()
 lens.add_child(heart)
 var shader=Shader.new()
 shader.code=Jewel.LIGHT
 var stone=Jewel.skin(shader)
 stone.set_shader_parameter('cut_stone',true)
 var metal=Jewel.skin(shader)
 skins=[stone,metal]
 build()
 ruby=piece(ruby_mesh(),stone,heart)
 # The shards fly far from where the mesh was built.
 ruby.custom_aabb=AABB(Vector3.ONE*-3,Vector3.ONE*6)
 # The stone is drawn before the case that it hides.
 ruby.sorting_offset=1000.0
 piece(Jewel.frame(heart_line(128)),metal,heart)
 for side in range(2):wings.append(piece(null,metal,lens))
 material=ShaderMaterial.new()
 material.shader=Shader.new()
 # The picture comes with its colours already multiplied by its cover. Its shadow falls on the cloth.
 material.shader.code="""
shader_type canvas_item;
render_mode unshaded,blend_premul_alpha;
uniform vec2 drop=vec2(0.0);
uniform float seen=1.0;
void fragment(){
 vec4 c=texture(TEXTURE,UV);
 float shade=0.0;
 if(c.a<0.99){
  for(int i=0;i<3;i++)shade+=texture(TEXTURE,UV-drop*(0.50+0.45*float(i))+vec2(drop.y*0.18*float(i%2*2-1),0.0)).a;
  shade*=0.17;
 }
 COLOR=vec4(c.rgb,c.a+(1.0-c.a)*shade)*seen;
}
"""
 gone.resize(SHARDS)
 gone.fill(0.0)

func piece(mesh: Mesh,skin: Material,parent: Node) -> MeshInstance3D:
 var node=MeshInstance3D.new()
 node.mesh=mesh
 node.material_override=skin
 node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node)
 return node

func reset() -> void:
 gone.fill(0.0)
 jolt=0.0
 knock=Vector2.ZERO

func missing() -> int:
 return SHARDS-clampi(int(v.game.rules.players[1].health),0,SHARDS)

# Full lobes and curved sides down to the tip, with points at equal distances.
static func heart_line(count: int) -> PackedVector2Array:
 var line=PackedVector2Array()
 for i in range(count*8+1):
  var t=TAU*i/(count*8.0)
  line.append(Vector2(16*pow(sin(t),3)/32.0*SHAPE,(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t)+3.1)/28.9))
 var result=PackedVector2Array()
 for i in range(count):result.append(Jewel.along_line(line,i/float(count)))
 return result

# The cut of the stone: a flat table in the middle and three rings of facets down to the rim.
# Every facet is a triangle: its three corners and their heights.
func facets() -> Array:
 var count=outline.size()
 var rings=[]
 for level in [[1.0,0.045,0.0],[0.85,0.150,0.5],[0.66,0.222,0.0],[0.47,0.262,0.5]]:
  var ring=[]
  for i in range(count):
   var at=outline[i].lerp(outline[(i+1)%count],level[2])*level[0]
   ring.append(Vector3(at.x,at.y,level[1]))
  rings.append({'points':ring,'half':level[2]>0})
 var result=[]
 for level in range(3):
  var low: Dictionary=rings[level]
  var high: Dictionary=rings[level+1]
  for i in range(count):
   var next=(i+1)%count
   if low.half:
    result.append([low.points[i],low.points[next],high.points[next]])
    result.append([low.points[i],high.points[next],high.points[i]])
   else:
    result.append([low.points[i],low.points[next],high.points[i]])
    result.append([low.points[next],high.points[next],high.points[i]])
 for i in range(count):result.append([rings[3].points[i],rings[3].points[(i+1)%count],Vector3(0,0,0.262)])
 return result

# The stone is broken into cells once: it only grows and shrinks with the screen.
func build() -> void:
 outline=heart_line(20)
 var area=Rect2(-SHAPE/2,-0.6,SHAPE,1.2)
 var random=RandomNumberGenerator.new()
 random.seed=1977
 var seeds=[]
 while seeds.size()<SHARDS:
  var point=area.position+Vector2(random.randf(),random.randf())*area.size
  if Geometry2D.is_point_in_polygon(point,outline):seeds.append(point)
 var cells=[]
 var whole=[]
 # A few rounds spread the seeds, so no shard is a crumb.
 for round_index in range(3):
  cells=[]
  whole=[]
  # The seeds move together after the cut, so neighbours share the same edges.
  var moved=seeds.duplicate()
  for i in range(SHARDS):
   var cell=PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
   for j in range(SHARDS):
    if i!=j:cell=cut(cell,(seeds[i]+seeds[j])/2,seeds[j]-seeds[i])
   whole.append(cell)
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
 for i in range(SHARDS):
  shards.append({'pieces':cells[i],'cell':whole[i],'at':seeds[i],'order':seeds[i].length()+random.randf()*0.16,'shade':random.randf(),'spin':random.randf_range(-1,1)})
 shards.sort_custom(func(a,b):return a.order<b.order)

func ruby_mesh() -> ArrayMesh:
 var soup=Jewel.Soup.new()
 var cuts=facets()
 var bottom=-0.05
 for index in range(SHARDS):
  var shard: Dictionary=shards[index]
  var pivot=Vector3(shard.at.x,shard.at.y,0.08)
  var bounds=bounds_of(shard.cell)
  for corners in cuts:
   var more=Vector2(index,1.0 if corners[2]==Vector3(0,0,0.262) else 0.0)
   var flat=PackedVector2Array(corners.map(func(point):return Vector2(point.x,point.y)))
   if not bounds.intersects(bounds_of(flat)):continue
   var part=flat
   # The cell is convex: its own edges cut the facet.
   var middle: Vector2=shard.at
   for i in range(shard.cell.size()):
    var a: Vector2=shard.cell[i]
    var side=(shard.cell[(i+1)%shard.cell.size()]-a).orthogonal()
    if side.dot(middle-a)>0:side=-side
    part=cut(part,a,side)
    if part.size()<3:break
   if part.size()<3 or area_of(part)<0.000004:continue
   var chance=fposmod(flat[0].x*12.99+flat[1].y*78.2+flat[2].x*41.0,1.0)
   var plane=Plane(corners[0],corners[1],corners[2])
   var lifted=[]
   for point in part:lifted.append(lift(plane,point))
   for i in range(1,part.size()-1):
    var near=[0,i,i+1].map(func(k):return Vector3.ONE if more.y>0 else Geometry3D.get_triangle_barycentric_coords(Vector3(part[k].x,part[k].y,0),Vector3(flat[0].x,flat[0].y,0),Vector3(flat[1].x,flat[1].y,0),Vector3(flat[2].x,flat[2].y,0)))
    soup.facet(lifted[0]-pivot,lifted[i]-pivot,lifted[i+1]-pivot,[part[0],part[i],part[i+1]],Color(Jewel.RUBY,1.0,0,chance),more,Vector3.BACK,near)
   # Where the facet ends with the shard, a wall goes down to its back.
   for i in range(part.size()):
    var a=part[i]
    var b=part[(i+1)%part.size()]
    if a.distance_to(b)<0.0005 or not on_line(shard.cell,(a+b)/2) and not on_line(outline,(a+b)/2):continue
    var c=lifted[i]-pivot
    var d=lifted[(i+1)%part.size()]-pivot
    var e=Vector3(b.x,b.y,bottom)-pivot
    var f=Vector3(a.x,a.y,bottom)-pivot
    var out=Vector3((a+b).x/2-middle.x,(a+b).y/2-middle.y,0)
    soup.facet(c,d,e,[a,b,b],Color(Jewel.RUBY,0.9,1.0),more,out)
    soup.facet(c,e,f,[a,b,a],Color(Jewel.RUBY,0.9,1.0),more,out)
  for part in shard.pieces:
   var more=Vector2(index,0.0)
   var order=Geometry2D.triangulate_polygon(part)
   for i in range(0,order.size(),3):
    var spots=[part[order[i]],part[order[i+1]],part[order[i+2]]]
    var back=spots.map(func(point):return Vector3(point.x,point.y,bottom)-pivot)
    soup.facet(back[0],back[1],back[2],spots,Color(Jewel.RUBY,0.7,0.6),more,Vector3.FORWARD)
 return soup.mesh()

static func lift(plane: Plane,point: Vector2) -> Vector3:
 return Vector3(point.x,point.y,(plane.d-plane.normal.x*point.x-plane.normal.y*point.y)/plane.normal.z)

static func bounds_of(line: PackedVector2Array) -> Rect2:
 var result=Rect2(line[0],Vector2.ZERO)
 for point in line:result=result.expand(point)
 return result

static func on_line(line: PackedVector2Array,point: Vector2) -> bool:
 for i in range(line.size()):
  if Geometry2D.get_closest_point_to_segment(point,line[i],line[(i+1)%line.size()]).distance_squared_to(point)<0.0000002:return true
 return false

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

# From the place on the screen to the world of the camera, where one unit is one point.
func world(point: Vector2) -> Vector2:
 return Vector2(point.x-window.get_center().x,window.get_center().y-point.y)

# What depends on the screen: the window of the camera, the size of the heart and the wings.
func fit() -> void:
 var screen=Vector2(v.layout.w,v.layout.h)
 box=v.layout.great_heart
 window=Rect2(0,0,screen.x,screen.y*0.345)
 eye.position=Vector3(0,0,window.size.y*DISTANCE)
 eye.near=window.size.y
 eye.far=window.size.y*4
 var middle=world(box.position+box.size*Vector2(0.5,0.45))
 heart.position=Vector3(middle.x,middle.y,0)
 heart.scale=Vector3.ONE*box.size.y
 var unit=clampf(v.layout.life_scale[1],0.5,1.1)*1.15
 for side in range(2):
  var way=1.0 if side==0 else -1.0
  var border: PackedVector2Array=v.life_border(1,side).points
  var arm=PackedVector2Array([Vector2(screen.x/2+box.size.x*0.40*way,box.position.y+box.size.y*0.42)])
  # The arm follows the border from below, so the life is seen being born from the wing.
  var normals: PackedVector2Array=v.life_border(1,side).normals
  for i in range(border.size()):
   if border[i].y>screen.y*0.222:break
   arm.append(border[i]+(normals[i] if normals[i].y>0 else -normals[i])*14*unit)
  var last=arm[-1]
  # Short feathers by the heart, long ones in the middle: the outline of an open wing.
  var foot=PackedVector2Array()
  # Upright there is no room to sweep: the wing opens like a fan from its shoulder.
  var open=[[0.0,0.226],[0.24,0.246],[0.50,0.2525],[0.74,0.2525],[0.90,0.250],[1.0,0.236]] if v.game.portrait else [[0.0,0.188],[0.16,0.214],[0.42,0.232],[0.72,0.237],[0.90,0.236],[1.0,0.230]]
  for place in open:
   foot.append(Vector2(lerpf(screen.x/2+box.size.x*(0.30 if v.game.portrait else 0.40)*way,last.x+4*unit*way,place[0]),screen.y*place[1]))
  for line in [arm,foot]:
   for i in range(line.size()):line[i]=world(line[i])
  # The wing turns around its shoulder.
  var hinge: Vector2=arm[0]
  for line in [arm,foot]:
   for i in range(line.size()):line[i]-=hinge
  wings[side].mesh=Jewel.wing(arm,foot,unit,0.36 if v.game.portrait else 0.68)
  wings[side].position=Vector3(hinge.x,hinge.y,-box.size.y*0.13)
 material.set_shader_parameter('drop',Vector2(0.0,9.0*unit/window.size.y))

func advance(delta: float) -> void:
 visible=v.game.screen=='battle' and v.layout.has('great_heart')
 if not visible:return
 var density: float=v.game.art_layer.scale.x if v.game.art_layer else 1.0
 var key='%s %.3f'%[v.game.logical_size,density]
 if built!=key:
  built=key
  shown=''
  fit()
  lens.size=Vector2i((window.size*minf(density,MAX_WIDTH/window.size.x)).ceil())
  queue_redraw()
 var calm: bool=v.game.reduced_motion
 var lost=missing()
 var flying=false
 for i in range(SHARDS):
  var wanted=1.0 if i>=SHARDS-lost else 0.0
  if gone[i]==0.0 and wanted==1.0:
   if jolt<0.5:knock=Vector2(randf_range(-1,1),-1.0)
   jolt=1.0
  # Shards of the same blow leave one after the other.
  var pace=1.0/FALL if wanted==1.0 else -1.0/RETURN
  gone[i]=wanted if calm else clampf(gone[i]+delta*pace*(0.75+0.5*shards[i].shade),0.0,1.0)
  flying=flying or gone[i]>0.0 and gone[i]<1.0
 jolt=0.0 if calm else maxf(0.0,jolt-delta*1.9)
 var calling: float=v.calling[1]
 var harm=lost/float(SHARDS)
 # Two knocks and a rest, faster when the life is short.
 pulse_time=fposmod(pulse_time+delta/lerpf(1.25,0.68,harm),1.0)
 beat=0.0 if calm or lost==SHARDS else minf(1.0,exp(-pow((pulse_time-0.12)/0.055,2))+0.62*exp(-pow((pulse_time-0.34)/0.070,2)))
 swing=0.0 if calm else fposmod(swing+delta,TAU*20.0)
 material.set_shader_parameter('seen',1.0-v.table.split[1])
 # A new picture only when it is due; a still heart keeps the last one.
 var state='%d %.2f %.2f %s'%[lost,calling,v.call_heat,v.room.room_light]
 waiting+=delta
 var due=1.0/(FAST if flying or jolt>0 or beat>0.08 or calling>0 else SLOW)
 if shown!='' and (state==shown if calm else waiting<due-0.004):return
 shown=state
 waiting=0.0
 pictures+=1
 pose(harm,calling,calm)
 lens.render_target_update_mode=SubViewport.UPDATE_ONCE

# Everything the camera sees in this picture.
func pose(harm: float,calling: float,calm: bool) -> void:
 # It sways slowly, so its sides and the run of the light are seen; a blow throws it back.
 var kick=jolt*jolt*sin(jolt*16.0)
 var yaw=-0.16 if calm else 0.30*sin(swing*0.85)+kick*0.30*knock.x
 var pitch=-0.10 if calm else -0.06+0.09*sin(swing*0.62+1.0)+kick*0.26*knock.y
 heart.rotation=Vector3(pitch,yaw,0.0 if calm else 0.02*sin(swing*0.5)+kick*0.05*knock.x)
 heart.scale=Vector3.ONE*box.size.y*(1.0+beat*(0.040+0.020*calling)-jolt*jolt*0.05)
 for side in range(2):
  var way=1.0 if side==0 else -1.0
  wings[side].rotation=Vector3(0.0 if calm else 0.05*sin(swing*0.62)-beat*0.05,way*(0.0 if calm else 0.03*sin(swing*0.85*1.0)+beat*0.03-kick*0.08),0)
 var places=PackedVector4Array()
 var turns=PackedVector4Array()
 # Whole, the stone has no seams: the first wound opens them.
 for i in range(SHARDS):
  var shard: Dictionary=shards[i]
  var left: float=gone[i]
  var out: Vector2=shard.at.normalized()
  var at=Vector3(shard.at.x,shard.at.y,0.08)+Vector3(out.x,out.y,0.3)*(minf(harm*3.0,1.0)*0.006+jolt*(0.010+0.018*shard.shade)*minf(harm*20.0,1.0))
  var axis=Vector3(-out.y,out.x,shard.spin).normalized()
  var angle: float=shard.spin*(minf(harm*4.0,1.0)*0.045+jolt*0.05)
  var size=1.0
  if left>0:
   # Out of its place, towards who plays, and down.
   at+=Vector3(out.x*0.75*left,out.y*0.22*left+0.20*left-1.70*left*left,0.95*sqrt(left)*left)
   angle+=(3.0+3.5*shard.shade)*left*(1.0 if shard.spin>0 else -1.0)
   size=1.0-smoothstep(0.45,1.0,left)
  places.append(Vector4(at.x,at.y,at.z,size))
  var spun=Quaternion(axis,angle)
  turns.append(Vector4(spun.x,spun.y,spun.z,spun.w))
 skins[0].set_shader_parameter('place',places)
 skins[0].set_shader_parameter('turn',turns)
 var light: Color=v.room.room_light
 for skin in skins:
  skin.set_shader_parameter('room',Vector3(light.r,light.g,light.b))
  skin.set_shader_parameter('harm',harm)
  skin.set_shader_parameter('beat',beat)
  skin.set_shader_parameter('call',calling)
  skin.set_shader_parameter('heat',v.call_heat)
  skin.set_shader_parameter('blow',jolt*jolt)
  skin.set_shader_parameter('clock',0.0 if calm else v.clock)

func _draw() -> void:
 if window.has_area():draw_texture_rect(lens.get_texture(),window,false)
