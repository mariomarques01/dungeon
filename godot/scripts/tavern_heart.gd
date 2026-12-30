extends Node2D
# The great heart of the rival: one polished ruby in a golden frame, beating over the whole
# free cloth. It holds one shard for each point of life: every wound breaks shards away,
# opening the glowing chamber behind them, and healing brings them back.
const SHARDS=30
const FALL=1.05
const RETURN=0.45
var v
var box=Rect2()
var outline=PackedVector2Array()
# Each shard: its pieces, centre, way out and shade. The last of the list is the first to fall.
var shards=[]
# 0 is in place, 1 is gone.
var gone=[]
var jolt=0.0
var shown=''
# Heart beat from 0 to 1, shared with the small heart that shows the number.
var beat=0.0
var pulse_time=0.0
var chamber: MeshInstance2D
var frame: MeshInstance2D
var jewels: Node2D
var vines: MeshInstance2D
# The eye of each golden curl.
var eyes=[]
const RADII=96
const SURFACE="""
shader_type canvas_item;
render_mode unshaded;
uniform float radii[96];
uniform float beat=0.0;
uniform float heat=0.0;
uniform float call=0.0;
uniform float clock=0.0;
uniform float harm=0.0;
varying vec4 info;
void vertex(){ info=COLOR; }
// 0 in the middle of the heart, 1 on its rim.
float depth_at(vec2 p){
 float turn=fract(atan(p.y,p.x)/6.2831853+1.0)*96.0;
 int i=int(floor(turn))%96;
 return length(p)/mix(radii[i],radii[(i+1)%96],fract(turn));
}
float dome(vec2 p){ float r=min(depth_at(p),1.0);return sqrt(1.0-r*r*r*r)*0.30; }
"""

# Three small rubies hold the frame.
class Jewels extends Node2D:
 var heart: WeakRef
 func _draw() -> void:
  var h=heart.get_ref()
  if h==null or h.outline.is_empty():return
  var previous=h.v.canvas
  h.v.canvas=self
  var unit: float=h.box.size.y/280.0
  for place in [[48,17.0],[18,13.0],[78,13.0]]:h.v.life_jewel(h.outline[place[0]],place[1]*unit,Color.WHITE)
  for eye in h.eyes:h.v.life_jewel(eye,6.5*unit,Color.WHITE)
  h.v.canvas=previous

func _init(view) -> void:
 v=view
 chamber=layer("""
void fragment(){
 vec2 p=UV;
 float r=depth_at(p);
 // Depth of the empty case: dark walls, a warm heart of light and slow smoke.
 float light=exp(-dot(p*vec2(0.9,1.2),p*vec2(0.9,1.2))*4.5);
 float smoke=0.5+0.5*sin(p.x*13.0+sin(p.y*11.0+clock*0.7)*1.8+clock*0.5)*sin(p.y*15.0-clock*0.9+p.x*5.0);
 vec3 c=mix(vec3(0.085,0.008,0.030),vec3(0.50,0.030,0.060),light*(0.75+0.30*smoke+0.45*beat));
 c+=vec3(1.0,0.22,0.08)*light*light*(0.10+0.28*beat);
 // The frame throws its shadow inside, stronger from above.
 c*=1.0-0.75*smoothstep(0.70,1.0,r)*(p.y<0.0?1.0:0.65);
 c+=vec3(0.65,0.10,0.08)*smoothstep(0.90,1.0,r)*smoothstep(0.0,0.4,p.y)*0.35;
 COLOR=vec4(c,1.0);
}
""")
 chamber.show_behind_parent=true
 add_child(chamber)
 material=surface("""
void fragment(){
 vec2 p=UV;
 float r=depth_at(p);
 float e=0.012;
 float h=dome(p);
 vec3 n=normalize(vec3((h-dome(p+vec2(e,0.0)))/e,(h-dome(p+vec2(0.0,e)))/e,1.0));
 vec3 lamp=normalize(vec3(-0.45,-0.75,0.62));
 float lit=dot(n,lamp);
 // Light gathers in the lower half of a ruby, opposite to the lamp.
 float inside=exp(-dot(p-vec2(0.03,0.16),p-vec2(0.03,0.16))*8.0);
 vec3 c=mix(vec3(0.17,0.0,0.030),vec3(0.66,0.012,0.060),clamp(lit*0.75+0.25,0.0,1.0));
 c+=vec3(0.40,0.035,0.030)*inside*(0.60+0.50*beat);
 // The cut belt around the flat table of the gem.
 float turn=atan(p.y,p.x)/6.2831853*18.0;
 float side=(floor(turn)+0.5)/18.0*6.2831853;
 float face=dot(vec2(cos(side),sin(side)),vec2(-0.45,-0.85));
 float belt=smoothstep(0.735,0.745,r);
 c=mix(c,c*(1.0+face*0.42)+vec3(0.55,0.10,0.10)*max(face,0.0)*0.38,belt);
 float ridge=max(1.0-smoothstep(0.0,0.012,abs(r-0.74)),belt*(1.0-smoothstep(0.0,0.035,abs(fract(turn+0.5)-0.5))));
 c+=vec3(1.0,0.38,0.34)*ridge*0.30;
 // Broad facets deep in the stone.
 float star=abs(fract(turn*0.5+r*0.55)-0.5)*2.0;
 c*=0.84+0.34*star*(1.0-belt)*smoothstep(0.08,0.5,r);
 // Two polished reflections on the lobes and a rim light below.
 vec2 g=(vec2(abs(p.x),p.y)-vec2(0.36,-0.27))*mat2(vec2(0.94,-0.34),vec2(0.34,0.94));
 float gloss=exp(-g.x*g.x*42.0-g.y*g.y*330.0)*(p.x<0.0?0.95:0.60);
 c+=vec3(1.0,0.72,0.68)*gloss;
 c+=vec3(1.0,0.30,0.20)*smoothstep(0.86,1.0,r)*max(p.y,0.0)*0.8;
 // Waves of light while the table can be struck.
 float wave=pow(0.5+0.5*sin(r*9.0-clock*5.0),4.0)*call;
 c+=mix(vec3(0.60,0.32,0.08),vec3(0.75,0.22,0.06),heat)*wave*0.75;
 c*=1.0+0.16*beat;
 // Broken edges: only wounded glass shows them.
 float gap=info.r/max(fwidth(info.r),0.00001);
 float edge=1.0-smoothstep(0.6,2.6,gap);
 float facet=1.0-smoothstep(2.0,8.0,gap);
 c=mix(c,vec3(0.16,0.0,0.02),facet*info.g*0.42);
 c=mix(c,vec3(1.0,0.60,0.50),edge*info.g*0.72);
 c+=vec3(1.0,0.50,0.22)*info.b;
 COLOR=vec4(c,info.a);
}
""")
 frame=layer("""
void fragment(){
 // x runs along the frame, y across it: 0 inside, 1 outside.
 float y=UV.y;
 vec2 out_=normalize(info.rg*2.0-1.0);
 float big=clamp((y-0.30)/0.62,0.0,1.0);
 float slope=0.0;
 vec3 c=vec3(0.10,0.035,0.015);
 float a=1.0;
 if(y>0.30 && y<0.92){
  // The broad moulding, twisted like a cord.
  float twist=sin(UV.x*0.36+big*3.2);
  slope=(big*2.0-1.0)*0.95;
  float lit=dot(out_*slope,vec2(-0.45,-0.89));
  float v=0.50+0.52*lit+0.15*twist*(1.0-abs(slope));
  c=mix(vec3(0.27,0.10,0.02),vec3(0.86,0.50,0.13),smoothstep(0.05,0.62,v));
  c=mix(c,vec3(1.0,0.91,0.60),smoothstep(0.62,1.02,v));
  c*=0.70+0.30*smoothstep(0.0,0.16,big)*(1.0-smoothstep(0.86,1.0,big));
  // One glint runs around the gold.
  float glint=exp(-pow((fract(UV.x/900.0-clock*0.16)-0.5)*22.0,2.0));
  c+=vec3(1.0,0.86,0.55)*glint*0.38*(1.0-abs(slope));
 }else if(y<=0.26 && y>0.02){
  // A row of beads against the ruby.
  vec2 b=vec2((fract(UV.x/7.0)-0.5)*2.0,(y-0.14)/0.12);
  float round_=1.0-dot(b,b);
  if(round_>0.0){
   vec2 along=vec2(-out_.y,out_.x);
   float lit=dot(along*b.x+out_*b.y,vec2(-0.45,-0.89));
   c=mix(vec3(0.45,0.20,0.04),vec3(1.0,0.86,0.48),clamp(0.5+lit*0.7,0.0,1.0));
  }
 }
 c*=1.0+0.18*beat+0.25*call;
 a=smoothstep(1.0,0.95,y)*smoothstep(0.0,0.03,y);
 COLOR=vec4(c,a);
}
""")
 add_child(frame)
 vines=MeshInstance2D.new()
 vines.material=frame.material
 vines.show_behind_parent=true
 add_child(vines)
 move_child(vines,0)
 jewels=Jewels.new()
 jewels.heart=weakref(self)
 add_child(jewels)
 gone.resize(SHARDS)
 gone.fill(0.0)

func surface(code: String) -> ShaderMaterial:
 var result=ShaderMaterial.new()
 result.shader=Shader.new()
 result.shader.code=SURFACE+code
 return result

func layer(code: String) -> MeshInstance2D:
 var node=MeshInstance2D.new()
 node.material=surface(code)
 return node

# Place in the stone, measured from its middle in heights of the heart.
func spot(point: Vector2) -> Vector2:
 return (point-middle())/box.size.y

func middle() -> Vector2:
 return box.position+box.size*Vector2(0.5,0.45)

func mesh_of(points: PackedVector2Array,spots: PackedVector2Array,colors: PackedColorArray,indices: PackedInt32Array) -> ArrayMesh:
 var data=[]
 data.resize(Mesh.ARRAY_MAX)
 data[Mesh.ARRAY_VERTEX]=points
 data[Mesh.ARRAY_TEX_UV]=spots
 data[Mesh.ARRAY_COLOR]=colors
 data[Mesh.ARRAY_INDEX]=indices
 var mesh=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
 return mesh

# The still parts are built once: only their light changes.
func build_case() -> void:
 var count=outline.size()
 var radii=PackedFloat32Array()
 for i in range(RADII):
  var ray=Vector2.from_angle(TAU*i/RADII)
  var best=0.5
  for j in range(count):
   var hit=Geometry2D.segment_intersects_segment(Vector2.ZERO,ray*4,spot(outline[j]),spot(outline[(j+1)%count]))
   if hit!=null:best=hit.length()
  radii.append(best)
 for node in [self,chamber,frame]:node.material.set_shader_parameter('radii',radii)
 var points=PackedVector2Array([middle()])
 var spots=PackedVector2Array([Vector2.ZERO])
 var colors=PackedColorArray([Color.WHITE])
 var indices=PackedInt32Array()
 for i in range(count):
  points.append(outline[i])
  spots.append(spot(outline[i]))
  colors.append(Color.WHITE)
  indices.append_array([0,1+i,1+(i+1)%count])
 chamber.mesh=mesh_of(points,spots,colors,indices)
 # The frame: a strip along the outline, with its corners mitred.
 var unit=box.size.y/280.0
 points=PackedVector2Array();spots=PackedVector2Array();colors=PackedColorArray();indices=PackedInt32Array()
 var run=0.0
 for i in range(count):
  var a=outline[i]
  var b=outline[(i+1)%count]
  if a.distance_to(b)<0.01:continue
  var ends=[]
  for k in [i,(i+1)%count]:
   var before=(outline[k]-outline[(k-1+count)%count]).normalized()
   var after=(outline[(k+1)%count]-outline[k]).normalized()
   var normal=(before.orthogonal()+after.orthogonal()).normalized()
   ends.append(normal/maxf(0.42,normal.dot(after.orthogonal())))
  var flat=(b-a).normalized().orthogonal()
  var tone=Color(flat.x*0.5+0.5,flat.y*0.5+0.5,0)
  var length=a.distance_to(b)/unit
  var first=points.size()
  points.append_array([a-ends[0]*7*unit,b-ends[1]*7*unit,b+ends[1]*13*unit,a+ends[0]*13*unit])
  spots.append_array([Vector2(run,0),Vector2(run+length,0),Vector2(run+length,1),Vector2(run,1)])
  for k in range(4):colors.append(tone)
  indices.append_array([first,first+1,first+2,first,first+2,first+3])
  run+=length
 frame.mesh=mesh_of(points,spots,colors,indices)
 build_vines(unit)
 jewels.queue_redraw()

# Golden curls that grow from the sides of the frame over the free cloth.
func build_vines(unit: float) -> void:
 var points=PackedVector2Array();var spots=PackedVector2Array();var colors=PackedColorArray();var indices=PackedInt32Array()
 eyes=[]
 for way in [1.0,-1.0]:
  # Root on the frame, bend, eye of the curl, its first radius, turns and thickness.
  for curl in [[34,Vector2(46,30),Vector2(92,-14),30.0,1.55,1.0,7.0],[39,Vector2(34,26),Vector2(74,20),17.0,-1.45,1.0,5.0]]:
   var root: Vector2=outline[curl[0]]
   if (root.x-middle().x)*way<0:root=outline[96-curl[0]]
   var eye: Vector2=root+Vector2(curl[2].x*way,curl[2].y)*unit
   var turns: float=curl[4]
   var line=PackedVector2Array()
   # The spiral starts below the eye and closes on it.
   var start=PI/2
   var entry=eye+Vector2(cos(start)*way,sin(start))*curl[3]*unit
   var bend=Vector2(root.x+curl[1].x*0.5*way*unit,entry.y+(4 if turns>0 else -2)*unit)
   for i in range(10):line.append(root.lerp(bend,i/10.0).lerp(bend.lerp(entry,i/10.0),i/10.0))
   for i in range(40):
    var t=i/39.0
    var angle=start-TAU*absf(turns)*t
    line.append(eye+Vector2(cos(angle)*way,sin(angle))*curl[3]*unit*lerpf(1.0,0.22,t))
   eyes.append(eye)
   var run=0.0
   for i in range(line.size()):
    var normal=(line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized().orthogonal()
    var wide: float=curl[6]*unit*lerpf(1.0,0.34,i/float(line.size()-1))
    if i>0:run+=line[i].distance_to(line[i-1])/unit
    points.append_array([line[i]-normal*wide,line[i]+normal*wide])
    spots.append_array([Vector2(run,0.27),Vector2(run,0.98)])
    for k in range(2):colors.append(Color(normal.x*0.5+0.5,normal.y*0.5+0.5,0))
    if i>0:
     var n=points.size()
     indices.append_array([n-4,n-3,n-2,n-3,n-1,n-2])
 vines.mesh=mesh_of(points,spots,colors,indices)

func reset() -> void:
 gone.fill(0.0)
 jolt=0.0

func missing() -> int:
 return SHARDS-clampi(int(v.game.rules.players[1].health),0,SHARDS)

# Full lobes and curved sides down to the tip.
static func heart_line(area: Rect2) -> PackedVector2Array:
 var line=PackedVector2Array()
 var low=Vector2(INF,INF)
 var high=-low
 for i in range(96):
  var t=TAU*i/96.0
  var point=Vector2(16*pow(sin(t),3),-(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t)))
  line.append(point)
  low=low.min(point)
  high=high.max(point)
 for i in range(line.size()):line[i]=area.position+(line[i]-low)/(high-low)*area.size
 return line

func build(area: Rect2) -> void:
 box=area
 outline=heart_line(area)
 var random=RandomNumberGenerator.new()
 random.seed=1977
 var seeds=[]
 while seeds.size()<SHARDS:
  var point=area.position+Vector2(random.randf(),random.randf())*area.size
  if Geometry2D.is_point_in_polygon(point,outline):seeds.append(point)
 var cells=[]
 # A few rounds spread the seeds, so no shard is a crumb.
 for round_index in range(2):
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
   for piece in pieces:
    var share=area_of(piece)
    middle_sum+=centre_of(piece)*share
    weight+=share
   if weight>0:moved[i]=middle_sum/weight
  seeds=moved
 shards=[]
 # The heart is eaten from the rim to the middle of the cloth.
 var core=area.position+area.size*Vector2(0.5,0.66)
 for i in range(SHARDS):
  var away: Vector2=(seeds[i]-core)/area.size
  shards.append({'pieces':cells[i],'at':seeds[i],'away':away,'order':away.length()+random.randf()*0.34,'shade':random.randf(),'spin':random.randf_range(-1,1)})
 shards.sort_custom(func(a,b):return a.order<b.order)
 build_case()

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
 if box!=v.layout.great_heart:build(v.layout.great_heart)
 var calm: bool=v.game.reduced_motion
 var lost=missing()
 for i in range(SHARDS):
  var wanted=1.0 if i>=SHARDS-lost else 0.0
  if gone[i]==0.0 and wanted==1.0:jolt=1.0
  # Shards of the same blow leave one after the other.
  var pace=1.0/FALL if wanted==1.0 else -1.0/RETURN
  gone[i]=wanted if calm else clampf(gone[i]+delta*pace*(0.75+0.5*shards[i].shade),0.0,1.0)
 jolt=0.0 if calm else maxf(0.0,jolt-delta*2.8)
 modulate=Color(v.room.room_light,1.0-v.table.split[1])
 var calling: float=v.calling[1]
 var harm=lost/float(SHARDS)
 # Two knocks and a rest, faster when the life is short.
 pulse_time=fposmod(pulse_time+delta/lerpf(1.25,0.68,harm),1.0)
 beat=0.0 if calm else minf(1.0,exp(-pow((pulse_time-0.12)/0.055,2))+0.62*exp(-pow((pulse_time-0.34)/0.070,2)))
 # The whole heart swells from its middle; the shards are not drawn again for it.
 var size=1.0+beat*(0.032+0.020*calling)+jolt*0.02
 scale=Vector2.ONE*size
 position=middle()*(1.0-size)
 for node in [self,chamber,frame]:
  node.material.set_shader_parameter('beat',beat)
  node.material.set_shader_parameter('call',calling)
  node.material.set_shader_parameter('heat',v.call_heat)
  node.material.set_shader_parameter('clock',0.0 if calm else v.clock)
 # A still heart is not drawn again.
 var key='%s %s'%[box,lost]
 var moving=not calm and (jolt>0 or gone.any(func(value):return value>0.0 and value<1.0))
 if moving or key!=shown:
  shown='' if moving else key
  queue_redraw()

func _draw() -> void:
 if shards.is_empty():return
 var unit=box.size.y/280.0
 var points=PackedVector2Array()
 var colors=PackedColorArray()
 var spots=PackedVector2Array()
 var harm=missing()/float(SHARDS)
 var core=middle()
 # Whole, the stone has no seams: the first wound cracks it.
 var cracked=clampf(harm*5.0,0.0,1.0)
 cracked=maxf(cracked,jolt)
 # The ones in flight are drawn over the ones still in place.
 for flying in [false,true]:
  for i in range(SHARDS):
   var left: float=gone[i]
   if left>=1.0 or (left>0.0)!=flying:continue
   var shard: Dictionary=shards[i]
   var out: Vector2=(shard.at-core).normalized()
   var shift: Vector2=out*(harm*2.2+jolt*(3+5*shard.shade))*unit
   var turn: float=shard.spin*(harm*0.035+jolt*0.07)
   var size=1.0-harm*0.012
   var glow=jolt*0.10
   var alpha=1.0
   if flying:
    shift+=out*left*95*unit+Vector2(shard.spin*40*left,-70*left+330*left*left)*unit
    turn+=shard.spin*left*4.5
    size*=1.0-0.45*left
    glow+=(1-left)*0.35
    alpha=1.0-smoothstep(0.55,1.0,left)
   var place=Transform2D(turn,Vector2.ONE*size,0,shard.at+shift)
   for piece in shard.pieces:
    var centre=centre_of(piece)
    var rim=Color(0,cracked,glow,alpha)
    var heart=Color(1,cracked,glow,alpha)
    for j in range(piece.size()):
     var a: Vector2=piece[j]
     var b: Vector2=piece[(j+1)%piece.size()]
     for point in [a,b,centre]:
      points.append(place*(point-shard.at))
      spots.append(spot(point))
     colors.append_array([rim,rim,heart])
 if not points.is_empty():
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),PackedInt32Array(range(points.size())),points,colors,spots)
