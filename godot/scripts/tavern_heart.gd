extends Node2D
# The great heart of the rival, sewn over the whole free cloth. It is made of one shard for
# each point of life: every wound tears its shards away and healing brings them back.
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

func _init(view) -> void:
 v=view
 gone.resize(SHARDS)
 gone.fill(0.0)

func reset() -> void:
 gone.fill(0.0)
 jolt=0.0

func missing() -> int:
 return SHARDS-clampi(int(v.game.rules.players[1].health),0,SHARDS)

# The same heart as the threads of the cloth: a square on its corner and two discs.
static func heart_line(area: Rect2) -> PackedVector2Array:
 var half=PackedVector2Array([Vector2.ZERO])
 for i in range(19):half.append(Vector2(0.25,0.75)+Vector2.from_angle(-PI/4+PI*i/18)*0.35355)
 var line=PackedVector2Array(half)
 for i in range(half.size()-2,0,-1):line.append(Vector2(-half[i].x,half[i].y))
 for i in range(line.size()):
  line[i]=Vector2(area.get_center().x+line[i].x/1.2071*area.size.x,area.end.y-line[i].y/1.10355*area.size.y)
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
 for round_index in range(5):
  cells=[]
  for i in range(SHARDS):
   var cell=PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
   for j in range(SHARDS):
    if i!=j:cell=cut(cell,(seeds[i]+seeds[j])/2,seeds[j]-seeds[i])
   var pieces=Geometry2D.intersect_polygons(cell,outline)
   cells.append(pieces)
   var middle=Vector2.ZERO
   var weight=0.0
   for piece in pieces:
    var share=area_of(piece)
    middle+=centre_of(piece)*share
    weight+=share
   if weight>0:seeds[i]=middle/weight
 shards=[]
 # The heart is eaten from the rim to the middle of the cloth.
 var core=area.position+area.size*Vector2(0.5,0.66)
 for i in range(SHARDS):
  var away: Vector2=(seeds[i]-core)/area.size
  shards.append({'pieces':cells[i],'at':seeds[i],'away':away,'order':away.length()+random.randf()*0.16,'shade':random.randf(),'spin':random.randf_range(-1,1)})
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
 # A still heart is not drawn again.
 var key='%s %s %s'%[box,lost,calling if calm else 0.0]
 var moving=not calm and (calling>0 or jolt>0 or gone.any(func(value):return value>0.0 and value<1.0))
 if moving or key!=shown:
  shown='' if moving else key
  queue_redraw()

func _draw() -> void:
 if shards.is_empty():return
 var unit=box.size.y/280.0
 var calm: bool=v.game.reduced_motion
 var calling: float=v.calling[1]
 var ring=outline.duplicate()
 ring.append(outline[0])
 ring.append(outline[1])
 # The socket that the shards leave behind.
 draw_polyline(ring,Color(0.05,0.01,0.03,0.55),17*unit,true)
 draw_colored_polygon(outline,Color(0.075,0.015,0.045,0.93))
 var points=PackedVector2Array()
 var colors=PackedColorArray()
 var harm=missing()/float(SHARDS)
 var core=box.position+box.size*Vector2(0.5,0.45)
 var tint=Color('ffc23d').lerp(Color('ff7a3c'),v.call_heat)
 # The ones in flight are drawn over the ones still in place.
 for flying in [false,true]:
  for i in range(SHARDS):
   var left: float=gone[i]
   if left>=1.0 or (left>0.0)!=flying:continue
   var shard: Dictionary=shards[i]
   var out: Vector2=(shard.at-core).normalized()
   var spread=harm*5.0*unit+jolt*(5+6*shard.shade)*unit
   var shift: Vector2=out*spread
   var turn: float=shard.spin*(harm*0.07+jolt*0.10)
   var size=1.0-0.02-harm*0.03
   var glow=jolt*0.35
   if calling>0:
    var wave=0.5 if calm else 0.5+0.5*sin((shard.at-core).length()/unit*0.045-v.clock*5.0)
    size+=calling*(wave-0.5)*0.09
    shift+=out*calling*(wave-0.5)*7*unit
    glow+=calling*pow(wave,3)*0.55
   var alpha=1.0
   if flying:
    shift+=out*left*95*unit+Vector2(shard.spin*40*left,-70*left+330*left*left)*unit
    turn+=shard.spin*left*4.5
    size*=1.0-0.45*left
    glow+=(1-left)*0.6
    alpha=1.0-smoothstep(0.55,1.0,left)
   var height: float=(shard.at.y-box.position.y)/box.size.y
   var face=Color('d80f2c').lerp(Color('7a0420'),height*0.75).lerp(Color('ff3b3b'),shard.shade*0.22).lerp(Color('5c0620'),(1-shard.shade)*0.22).lerp(tint,clampf(glow,0,0.8))
   for piece in shard.pieces:
    var frame=Transform2D(turn,Vector2.ONE*size,0,shard.at+shift)
    var centre=centre_of(piece)
    for j in range(piece.size()):
     var a: Vector2=piece[j]
     var b: Vector2=piece[(j+1)%piece.size()]
     var inner_a=a.lerp(centre,0.24)
     var inner_b=b.lerp(centre,0.24)
     var normal=((a+b)/2-centre).normalized()
     # Cut like the ruby above it: each edge takes the light from the upper left.
     var light=normal.dot(Vector2(-0.55,-0.83))
     var edge=face.lerp(Color('ff9a7a'),light*0.62) if light>0 else face.darkened(-light*0.55)
     var top=face.lerp(Color('ff5a4a'),0.04+0.14*clampf(-normal.y,0,1))
     var placed=[a,b,inner_b,a,inner_b,inner_a,inner_a,inner_b,centre]
     for n in range(9):
      points.append(frame*(placed[n]-shard.at))
      colors.append(Color(edge if n<6 else top,alpha))
 if not points.is_empty():
  RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),PackedInt32Array(range(points.size())),points,colors)
 # The golden rim holds what is left.
 for band in [[9.0,Color('4a2208')],[6.5,Color('b8701e')],[3.2,Color('ffd878')]]:
  draw_polyline(ring,band[1].lerp(Color('fff3c4'),calling*0.25),band[0]*unit,true)
