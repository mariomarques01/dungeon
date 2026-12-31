extends RefCounted
# The weight of the cards. Each creature hangs from a spring in its slot: blows push and
# turn it, a landing makes its neighbours hop, and its shadow tells how high it is.
const STIFF=210.0
const DAMP=15.0
const MAX_TILT=0.16
const LANDING_SECONDS=0.42
const RIM_SECONDS=0.70
var v
var springs={}
# Slots that light up for a moment when a creature takes them.
var rims=[]

func _init(view) -> void:
 v=view

func clear() -> void:
 springs.clear()
 rims.clear()

func spring(uid: int) -> Dictionary:
 if not springs.has(uid):springs[uid]={'off':Vector2.ZERO,'speed':Vector2.ZERO,'tilt':0.0,'spin':0.0}
 return springs[uid]

# A blow on one creature: thrown along it and turned to the side it came from.
func kick(uid: int,way: Vector2,amount: int) -> void:
 if v.game.reduced_motion:return
 var record=spring(uid)
 var side=signf(way.x) if absf(way.x)>0.12 else (1.0 if uid%2==0 else -1.0)
 record.spin+=side*clampf(0.9+amount*0.32,0.9,3.4)

# Weight falling on the table: the closer the neighbour, the higher it hops.
func pound(at: Vector2,power: float,but=-1) -> void:
 if v.game.reduced_motion:return
 var reach: float=v.layout.w*0.46
 for uid in v.unit_views:
  if uid==but:continue
  var gap: Vector2=v.unit_views[uid].rect.get_center()-at
  var near=1.0-gap.length()/reach
  if near<=0:continue
  var record=spring(uid)
  record.speed+=Vector2(signf(gap.x)*70*near,-230*near)*power
  record.spin+=signf(gap.x)*1.5*near*power

func light(rect: Rect2,color: Color) -> void:
 if v.game.reduced_motion:return
 rims.append({'rect':rect,'color':color,'age':0.0})
 if rims.size()>3:rims.pop_front()

func advance(delta: float) -> void:
 if v.game.reduced_motion:
  clear()
  return
 for rim in rims:rim.age+=delta
 rims=rims.filter(func(rim):return rim.age<RIM_SECONDS)
 # Short steps keep the spring steady when a frame is long.
 var left=minf(delta,0.1)
 while left>0:
  var step=minf(left,1.0/90)
  left-=step
  for uid in springs:
   var record=springs[uid]
   record.speed+=(-record.off*STIFF-record.speed*DAMP)*step
   record.off+=record.speed*step
   record.spin+=(-record.tilt*STIFF-record.spin*DAMP*0.8)*step
   record.tilt=clampf(record.tilt+record.spin*step,-MAX_TILT,MAX_TILT)
 for uid in springs.keys():
  var record=springs[uid]
  if not v.unit_views.has(uid) or (record.off.length()<0.05 and record.speed.length()<0.5 and absf(record.tilt)<0.0005 and absf(record.spin)<0.01):springs.erase(uid)

func offset(uid: int) -> Vector2:
 return springs[uid].off if springs.has(uid) else Vector2.ZERO

func tilt(uid: int) -> float:
 return springs[uid].tilt if springs.has(uid) else 0.0

# The card already fell on its slot: the creature starts from that size, flattens and settles.
func landing(rect: Rect2,age: float,summoned: bool) -> Rect2:
 var t=clampf(age/LANDING_SECONDS,0,1)
 if summoned:
  # Nobody threw this one: it rises from the table.
  var factor=lerpf(0.30,1.0,ease(t,0.30))+0.10*sin(PI*t)
  rect=Rect2(rect.get_center()-rect.size*factor/2,rect.size*factor)
 return v.stretch(rect,-0.24*cos(t*TAU*1.25)*pow(1.0-t,1.6))

func paint_shadow(canvas: CanvasItem,info: Dictionary) -> void:
 var rect: Rect2=info.get('draw_rect',info.rect)
 var height: float=clampf(info.get('height',0.0)-offset(info.uid).y/60.0,0.0,1.0)
 var spread=6+4*roundi(height*5)
 var key=['shadow',spread]
 if not v.styles.has(key):
  var made=StyleBoxFlat.new()
  var ink=Color(0.03,0.0,0.03,lerpf(0.50,0.24,height))
  made.bg_color=ink
  made.shadow_color=ink
  made.shadow_size=spread
  made.set_corner_radius_all(int(v.card_radius(info.rect)))
  v.styles[key]=made
 # The lamps hang above the rival, so shadows fall towards the player.
 var fallen=Rect2(rect.position+Vector2(3+10*height,7+34*height),rect.size).grow(-2-6*height)
 canvas.draw_style_box(v.styles[key],fallen)

func paint_rims(canvas: CanvasItem) -> void:
 for rim in rims:
  var t: float=rim.age/RIM_SECONDS
  var radius=int(v.card_radius(rim.rect))
  for band in range(3):
   canvas.draw_style_box(v.style(Color.TRANSPARENT,Color(rim.color,snappedf((1-t)*(0.85-band*0.26),0.05)),radius+band*4,4),rim.rect.grow(2+band*4+14*t))
