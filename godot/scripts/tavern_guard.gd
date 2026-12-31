extends RefCounted
# The defence by touch: one shield of blue steel, the same over a creature, over the heart
# of the player and on the fixed button. A contour closes on it until the blow lands.
const OUTLINE=[Vector2(0,-0.50),Vector2(0.10,-0.455),Vector2(0.26,-0.425),Vector2(0.40,-0.44),Vector2(0.50,-0.475),Vector2(0.50,-0.22),Vector2(0.485,-0.02),Vector2(0.44,0.14),Vector2(0.36,0.27),Vector2(0.23,0.39),Vector2(0.10,0.46),Vector2(0,0.50)]
const PROPORTION=0.86
const STEEL=[Color('0b1430'),Color('7f9cd0'),Color('e9f3ff'),Color('3d5f9e'),Color('14244c')]
const GILT=[Color('3a2206'),Color('d99a34'),Color('fff3c0'),Color('b06f1c'),Color('4a2c08')]
const RIM=[1.07,1.0,0.93,0.86,0.80]
const BLUE=Color('58b4ff')
const GOLD=Color('ffd968')
const RISE=0.20
const HIT_SECONDS=0.55
const LOWER_SECONDS=0.30
# How much bigger than the shield the contour begins.
const APPROACH=0.95
const HERO_APPROACH=0.60
var v
var points=PackedVector2Array()
# Shields held by a blow or lowered: {target,kind,age,...}. Each one keeps its last place.
var leaving=[]
var raised_age=INF
var denied_age=INF
var ready_age=INF
var was_ready=true

func _init(view) -> void:
 v=view
 for point in OUTLINE:points.append(point)
 for i in range(OUTLINE.size()-2,0,-1):points.append(Vector2(-OUTLINE[i].x,OUTLINE[i].y))

func clear() -> void:
 leaving.clear()
 raised_age=INF
 denied_age=INF
 ready_age=INF
 was_ready=true

func advance(delta: float) -> void:
 raised_age+=delta
 denied_age+=delta
 ready_age+=delta
 for record in leaving:record.age+=delta
 leaving=leaving.filter(func(record):return record.age<(HIT_SECONDS if record.kind=='hit' else LOWER_SECONDS))
 var ready: bool=v.game.guard_left<=0
 if ready and not was_ready:ready_age=0.0
 was_ready=ready

func raise() -> void:raised_age=0.0

func deny() -> void:denied_age=0.0

func lower(target: Dictionary) -> void:leaving.append({'target':target.duplicate(),'kind':'lower','age':0.0,'at':centre(target),'high':height(target)})

func hit(target: Dictionary,way: Vector2,perfect: bool) -> void:
 leaving.append({'target':target.duplicate(),'kind':'hit','age':0.0,'at':centre(target),'high':height(target),'way':way,'perfect':perfect})

# ------------------------------------------------------------------ places
func centre(target: Dictionary) -> Vector2:
 if target.get('hero',false):return v.layout.life[0]
 return v.bounds_of(target).get_center()

func height(target: Dictionary) -> float:
 if target.get('hero',false):return v.layout.life_scale[0]*(178.0 if v.game.portrait else 168.0)
 var slot: Vector2=v.bounds_of(target).size
 return minf(slot.x*0.80/PROPORTION,slot.y*0.94)

func shield_rect(target: Dictionary) -> Rect2:
 var high=height(target)
 var size=Vector2(high*PROPORTION,high)
 return Rect2(centre(target)-size/2,size)

func touch_area(target: Dictionary) -> Rect2:
 return v.bounds_of(target).merge(shield_rect(target)).grow(20)

func button_rect() -> Rect2:
 var w: float=v.layout.w
 var h: float=v.layout.h
 var side=82.0 if v.game.portrait else 98.0
 var at=Vector2(w*0.381,h*0.700)
 if not v.game.portrait:
  # Left of a full hand, whatever the shape of the screen.
  var card=minf(w*0.19,h*0.1273)
  at=Vector2(minf(w*0.262,w*0.5-card*2.56-side*0.5-14.0),h*0.822)
 return Rect2(at-Vector2.ONE*side/2,Vector2.ONE*side)

# ------------------------------------------------------------------ drawing
# look: glass, alpha, gilt (0 steel, 1 gold), light and level (how full the glass is).
func shield(at: Vector2,high: float,look: Dictionary) -> void:
 var alpha: float=look.get('alpha',1.0)
 if alpha<0.01:return
 var size=Vector2(high*PROPORTION,high)
 var gilt: float=look.get('gilt',0.0)
 var light: float=look.get('light',1.0)
 var glass: float=look.get('glass',0.3)
 var places=PackedVector2Array();var colors=PackedColorArray();var indices=PackedInt32Array()
 var count=points.size()
 # The glass, cut in facets like the other gems of the game.
 var deep=Color('0d3f9c').lerp(Color('8a5a10'),gilt)
 var clear_=Color('9fd8ff').lerp(Color('ffeaa6'),gilt)
 for i in range(count):
  var a=points[i];var b=points[(i+1)%count]
  var lit=smoothstep(-0.9,0.9,(a+b).normalized().dot(Vector2(-0.55,-0.83)))
  var tone=deep.lerp(clear_,lit)
  tone=Color(tone.r*light,tone.g*light,tone.b*light,glass*alpha)
  var first=places.size()
  for point in [Vector2(0,-0.04),a*RIM[4],b*RIM[4]]:
   places.append(at+point*size);colors.append(tone)
  indices.append_array([first,first+1,first+2])
 # The metal: bands from the outer shadow to the inner shadow, lit from above.
 var start=places.size()
 var bands=RIM.size()
 for i in range(count):
  var lit=smoothstep(-0.7,0.8,points[i].normalized().dot(Vector2(-0.45,-0.89)))
  for n in range(bands):
   var tone=STEEL[n].lerp(GILT[n],gilt)
   var turned=STEEL[bands-1-n].lerp(GILT[bands-1-n],gilt)
   tone=turned.lerp(tone,0.35+0.65*lit)
   places.append(at+points[i]*size*RIM[n]);colors.append(Color(tone.r*light,tone.g*light,tone.b*light,alpha))
 for i in range(count):
  for n in range(bands-1):
   var a=start+i*bands+n
   var b=start+((i+1)%count)*bands+n
   indices.append_array([a,a+1,b,a+1,b+1,b])
 RenderingServer.canvas_item_add_triangle_array(v.canvas.get_canvas_item(),indices,places,colors)

func contour(at: Vector2,high: float,grown: float,color: Color,width: float,share=1.0) -> void:
 var size=Vector2(high*PROPORTION,high)*grown
 var line=PackedVector2Array()
 for point in points:line.append(at+point*size)
 line.append(line[0])
 if share<0.999:
  # Reduced motion: the contour stays in place and its line runs out.
  var last=share*points.size()
  var part=line.slice(0,int(last)+1)
  part.append(line[int(last)].lerp(line[mini(int(last)+1,line.size()-1)],fposmod(last,1.0)))
  line=part
 v.canvas.draw_polyline(line,Color(0.02,0.04,0.12,color.a*0.75),width+5.0,true)
 v.canvas.draw_polyline(line,color,width,true)

func paint() -> void:
 paint_button()
 for blow in v.game.incoming_blows():
  if not blow.target.get('hero',false) and not v.unit_views.has(int(blow.target.uid)):continue
  if blow.has('guard'):held(blow)
  elif v.game.can_guard(blow):invitation(blow)
 for record in leaving:leave(record)

# The shield asks for the touch.
func invitation(blow: Dictionary) -> void:
 var still: bool=v.game.reduced_motion
 var left: float=v.game.blow_left(blow)
 var total: float=maxf(blow.get('total',v.game.INTENT_SECONDS+v.game.ATTACK_IMPACT),0.1)
 var share=clampf(left/total,0,1)
 var now: bool=v.game.perfect_moment(blow)
 var at=centre(blow.target)
 var high=height(blow.target)
 var seen=clampf((1.0-share)*total/0.12,0,1)*clampf(left/0.07,0,1)
 if still:seen=1.0
 var hero: bool=blow.target.get('hero',false)
 var beat=0.5 if still else 0.5+0.5*sin(v.clock*9.0)
 var tone=GOLD if now else Color('bfe6ff')
 var grown=1.0 if still else 1.0+0.035*beat
 shield(at,high*grown,{'glass':0.07+0.08*beat,'alpha':seen,'gilt':0.85 if now else 0.0,'light':1.0+0.18*beat})
 contour(at,high,1.24 if still else 1.09+(HERO_APPROACH if hero else APPROACH)*share,Color(tone,seen),4.0,maxf(share,0.03) if still else 1.0)
 # Under the number of the heart, and across the chest of a creature.
 word('TOQUE',at+Vector2(0,high*(0.19 if hero else 0.06)),high*grown,Color(Color('fff3c0') if now else Color.WHITE,seen),0.86 if hero else 0.98)

# The word lies on a ribbon across the shield, readable over any art.
func word(value: String,at: Vector2,high: float,color: Color,wide: float) -> void:
 var size=Vector2(high*PROPORTION*wide,maxf(high*0.235,26.0))
 var ribbon=Rect2(at-Vector2(size.x/2,0),size)
 v.canvas.draw_style_box(v.style(Color(0.05,0.10,0.26,snappedf(0.92*color.a,0.1)),Color(color,snappedf(color.a,0.1)),7,2),ribbon)
 v.outlined(value,ribbon.grow_individual(-6,-1,-6,-1),int(size.y*0.86),color)

# Up and locked: it does not move again until the blow meets it.
func held(blow: Dictionary) -> void:
 var still: bool=v.game.reduced_motion
 var u=1.0 if still else clampf(raised_age/RISE,0,1)
 var high=height(blow.target)*(1.0+0.10*u+0.34*sin(u*PI))
 var gilt=1.0 if blow.get('perfect',false) else 0.0
 shield(centre(blow.target),high,{'glass':0.30+0.40*(1.0-u),'gilt':gilt,'light':1.12+0.6*(1.0-u)})
 if u<1:contour(centre(blow.target),high,1.10+0.55*u,Color(GOLD if gilt>0 else BLUE.lightened(0.4),1.0-u),5.0)

func leave(record: Dictionary) -> void:
 var still: bool=v.game.reduced_motion
 if record.kind=='lower':
  var gone=clampf(record.age/LOWER_SECONDS,0,1)
  shield(record.at+Vector2(0,0.0 if still else 16.0*gone),record.high*(1.0 if still else 1.1-0.25*gone),{'glass':0.3,'alpha':1.0-gone})
  return
 var u=clampf(record.age/HIT_SECONDS,0,1)
 var push=0.0 if still else sin(PI*pow(u,0.40))*20.0
 var fade=1.0-smoothstep(0.55,1.0,u)
 var gilt=1.0 if record.perfect else 0.0
 var flash=0.0 if still else 1.0-smoothstep(0.0,0.35,u)
 shield(record.at+record.way*push,record.high*1.10,{'glass':0.40,'alpha':fade,'gilt':gilt,'light':1.1+0.9*flash})
 if not still:
  contour(record.at,record.high,1.12+0.75*sqrt(u),Color(GOLD if gilt>0 else Color('bfe6ff'),(1.0-u)*0.9),5.0*(1.0-u)+1.0)
  if record.perfect:contour(record.at,record.high,1.12+1.25*sqrt(u),Color(GOLD,(1.0-u)*0.6),4.0*(1.0-u)+1.0)

# The fixed button beside the heart: full when it is ready, filling while it recharges.
func paint_button() -> void:
 var game=v.game
 var still: bool=game.reduced_motion
 var rect=button_rect()
 var at=rect.get_center()
 var side=rect.size.x
 var ready: bool=game.guard_left<=0
 var threat: bool=ready and game.incoming_blows().any(func(blow):return game.can_guard(blow))
 if denied_age<0.30 and not still:at.x+=sin(denied_age*62.0)*7.0*(1.0-denied_age/0.30)
 var beat=0.5 if still else 0.5+0.5*sin(v.clock*9.0)
 var pop=0.0 if still else 0.22*pow(1.0-clampf(ready_age/0.35,0,1),2)
 var high=side*0.80*(1.0+pop+(0.10*beat if threat and not still else 0.0))
 v.canvas.draw_circle(at,side*0.50,Color(0.04,0.05,0.12,0.88),true,-1,true)
 v.canvas.draw_arc(at,side*0.49,0,TAU,48,BLUE.lightened(0.45) if threat else Color('d6b36a') if ready else Color('5b6480'),4.0 if threat else 2.5,true)
 if threat:
  for band in range(2):v.canvas.draw_arc(at,side*0.54+band*4.0,0,TAU,48,Color(BLUE,0.35+0.35*beat-band*0.2),4.0,true)
 if ready:shield(at,high,{'glass':1.0,'light':1.15 if threat else 1.0})
 else:
  shield(at,high,{'glass':0.55,'light':0.42})
  var filled=clampf(1.0-game.guard_left/game.Rules.GUARD_SECONDS,0,1)
  fill(at,high*0.80,filled)
  v.outlined(str(ceili(game.guard_left)),Rect2(at-Vector2(side*0.3,side*0.26),Vector2(side*0.6,side*0.46)),int(side*0.38),Color('e8f3ff'))
 v.outlined('DEFESA',Rect2(rect.position.x-12,rect.end.y-9,side+24,20),17,v.GOLD if ready else Color('aab3c8'))

func fill(at: Vector2,high: float,share: float) -> void:
 if share<0.02:return
 var size=Vector2(high*PROPORTION,high)
 var body=PackedVector2Array()
 for point in points:body.append(at+point*size)
 var top=at.y+size.y*(0.5-share)
 for part in Geometry2D.intersect_polygons(body,PackedVector2Array([Vector2(at.x-size.x,top),Vector2(at.x+size.x,top),Vector2(at.x+size.x,at.y+size.y),Vector2(at.x-size.x,at.y+size.y)])):
  if part.size()>2:v.canvas.draw_colored_polygon(part,Color('3f8fe8',0.90))
 var reach=0.0
 for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([Vector2(at.x-size.x,top),Vector2(at.x+size.x,top)]),body):v.canvas.draw_polyline(part,Color('bfe6ff'),2.5,true)

# ------------------------------------------------------------------ the threat
# One line from who attacks to who receives, and one badge with what it costs.
func paint_threat() -> void:
 for blow in v.game.incoming_blows():
  var flying: bool=blow.has('age')
  if not v.unit_views.has(int(blow.uid)) or (not blow.target.get('hero',false) and not v.unit_views.has(int(blow.target.uid))):continue
  var guarded: bool=blow.has('guard')
  var spot=badge_spot(blow.target)
  if not flying:
   var source: Rect2=v.unit_views[int(blow.uid)].get('draw_rect',v.unit_views[int(blow.uid)].rect)
   mark_attacker(source)
   strike_line(source,spot,blow)
   if not guarded and not v.game.can_guard(blow) and blow.target.has('uid'):
    # No shield to offer: a plain red frame still tells who receives.
    var bounds: Rect2=v.bounds_of(blow.target)
    v.canvas.draw_style_box(v.style(Color.TRANSPARENT,Color('ff4a35'),int(v.card_radius(bounds))+4,4),bounds.grow(5))
  var loss=v.loss_on(1,{'kind':'unit','uid':blow.uid,'guard':blow.get('guard',0)},blow.target)
  if not loss.is_empty():badge(spot,loss,guarded)

func badge_spot(target: Dictionary) -> Vector2:
 if target.get('hero',false):return Vector2(centre(target).x,shield_rect(target).position.y-2)
 var bounds: Rect2=v.bounds_of(target)
 return Vector2(bounds.get_center().x,bounds.position.y-22)

func mark_attacker(rect: Rect2) -> void:
 for band in range(3):v.canvas.draw_style_box(v.style(Color.TRANSPARENT,Color(Color('ff4a35'),0.90-band*0.28),int(v.card_radius(rect))+3+band*4,4),rect.grow(4+band*4))

func strike_line(source: Rect2,spot: Vector2,blow: Dictionary) -> void:
 var from=Vector2(source.get_center().x,source.end.y-6)
 var tip=spot-(spot-from).normalized()*20.0
 var passed=maxf(0.0,blow.get('total',INF)-v.game.blow_left(blow))
 var grown=1.0 if v.game.reduced_motion else smoothstep(0.0,0.30,passed)
 tip=from.lerp(tip,maxf(grown,0.12))
 var way=(tip-from).normalized()
 var across=way.orthogonal()
 var length=from.distance_to(tip)
 var head=minf(30.0,length*0.5)
 var neck=tip-way*head
 for layer in [[4.0,Color(0.12,0.01,0.02,0.75),Color(0.12,0.01,0.02,0.0)],[0.0,Color('ff4630'),Color(Color('ff4630'),0.15)]]:
  var grow: float=layer[0]
  v.canvas.draw_polygon(PackedVector2Array([from-across*(3+grow),neck-across*(8+grow),neck+across*(8+grow),from+across*(3+grow)]),PackedColorArray([layer[2],layer[1],layer[1],layer[2]]))
  v.canvas.draw_colored_polygon(PackedVector2Array([tip+way*grow*1.5,neck-way*grow-across*(20+grow*1.6),neck-way*grow+across*(20+grow*1.6)]),layer[1])

# Pieces of what will be lost: [icon, number]. Armour and life are told apart by the icon.
func pieces(loss: Dictionary) -> Array:
 var value: String=loss.text
 var marker: String=loss.get('marker','')
 if not marker.is_empty():value=value.left(-2)
 if value.begins_with('ESCUDO'):return [['shield','0']]
 var list=[]
 for part in value.split(' · '):
  if part.ends_with(' ARM'):list.append(['plate',part.left(-4)])
  else:list.append(['heart' if part.ends_with(' PV') else '',part.trim_suffix(' PV')+marker])
 return list

func badge(at: Vector2,loss: Dictionary,guarded: bool) -> void:
 var list=pieces(loss)
 var tall=38.0
 var letters=27
 var width=16.0
 var font=v.game.title_font
 var skull=34.0 if loss.get('lethal',false) else 0.0
 width+=skull
 for piece in list:width+=font.get_string_size(piece[1],HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x+6+(32.0 if not piece[0].is_empty() else 0.0)
 width=maxf(width,56)
 var rect=Rect2(at-Vector2(width/2,tall/2),Vector2(width,tall))
 var safe=guarded or list[0][1]=='−0'
 v.canvas.draw_style_box(v.style(Color('16325f') if safe else Color('8e1120'),Color('bfe6ff') if safe else Color('ffd0a8'),int(tall/2),3),rect)
 var x=rect.position.x+8
 if skull>0:
  v.paint_skull(Vector2(x+skull/2-2,at.y),skull)
  x+=skull
 for piece in list:
  if not piece[0].is_empty():
   v.ui_icon(piece[0],Vector2(x+15,at.y),34)
   x+=32
  var wide: float=font.get_string_size(piece[1],HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x+6
  if list.size()==1 and piece[0].is_empty():wide=rect.end.x-8-x
  v.outlined(piece[1],Rect2(x,rect.position.y,wide,tall),letters,Color.WHITE)
  x+=wide

# ------------------------------------------------------------------ armour of the table
# A breastplate: extra life, never confused with the two shields.
const CHEST=[Vector2(-0.17,-0.40),Vector2(-0.36,-0.44),Vector2(-0.47,-0.26),Vector2(-0.38,-0.06),Vector2(-0.37,0.14),Vector2(-0.30,0.36),Vector2(0,0.47),Vector2(0.30,0.36),Vector2(0.37,0.14),Vector2(0.38,-0.06),Vector2(0.47,-0.26),Vector2(0.36,-0.44),Vector2(0.17,-0.40),Vector2(0.09,-0.29),Vector2(0,-0.26),Vector2(-0.09,-0.29)]

func plate(at: Vector2,size: float,tint: Color) -> void:
 var around=PackedVector2Array()
 for point in CHEST:around.append(at+point*size)
 var closed=around.duplicate();closed.append(around[0])
 v.canvas.draw_polyline(closed,Color(0.09,0.06,0.09,tint.a),maxf(4.0,size*0.11),true)
 v.canvas.draw_colored_polygon(around,Color('56637a')*tint)
 # Each half has its own light, so the ridge in the middle stands out.
 var left=PackedVector2Array([around[14],around[15],around[0],around[1],around[2],around[3],around[4],around[5],around[6]])
 v.canvas.draw_colored_polygon(left,Color('8494ac')*tint)
 for side in [-1.0,1.0]:
  v.canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(side*0.03,-0.14)*size,at+Vector2(side*0.29,-0.20)*size,at+Vector2(side*0.31,0.02)*size,at+Vector2(side*0.04,0.10)*size]),(Color('b4c3d8') if side<0 else Color('6f7e97'))*tint)
  v.canvas.draw_polyline(PackedVector2Array([at+Vector2(side*0.02,0.22)*size,at+Vector2(side*0.33,0.15)*size]),Color('2c3548')*tint,maxf(1.5,size*0.03),true)
 v.canvas.draw_polyline(closed,Color('e0a648')*tint,maxf(2.0,size*0.05),true)
