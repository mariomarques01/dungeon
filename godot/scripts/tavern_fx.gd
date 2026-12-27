extends RefCounted

const STATUS_COLORS={
 &"shield":Color('ffe49a'),
 &"frozen":Color('aeedff'),
 &"poison":Color('b5e86c'),
 &"lifesteal":Color('ffa3c0'),
}
# Resolution-independent, antialiased effects. No additional texture downloads.
var view_ref: WeakRef
var v:
 get:return view_ref.get_ref()
var c: CanvasItem
var halo=GradientTexture2D.new()
func _init(view) -> void:
 view_ref=weakref(view)
 halo.width=32
 halo.height=32
 halo.fill=GradientTexture2D.FILL_RADIAL
 halo.fill_from=Vector2(0.5,0.5)
 halo.fill_to=Vector2(1,0.5)
 var gradient=Gradient.new()
 gradient.offsets=PackedFloat32Array([0,0.22,0.45,1])
 gradient.colors=PackedColorArray([Color.WHITE,Color(1,1,1,0.8),Color(1,1,1,0.15),Color.TRANSPARENT])
 halo.gradient=gradient
func glow(at: Vector2,radius: float,color: Color,alpha=1.0) -> void:
 if radius<0.1 or alpha<0.002:return
 c.draw_texture_rect(halo,Rect2(at-Vector2.ONE*radius*2,Vector2.ONE*radius*4),false,Color(color.lightened(0.22),alpha))
func beam(a: Vector2,b: Vector2,color: Color,width=3.0,alpha=1.0) -> void:
 c.draw_line(a,b,Color(color,alpha*0.1),width*6,true)
 c.draw_line(a,b,Color(color,alpha*0.4),width*2.4,true)
 c.draw_line(a,b,Color(color.lightened(0.7),alpha),width,true)
func ring(at: Vector2,radius: float,color: Color,alpha=1.0,rotation=0.0) -> void:
 if radius<0.1 or alpha<0.002:return
 c.draw_arc(at,radius,0,TAU,72,Color(color,alpha*0.22),9,true)
 c.draw_arc(at,radius,0,TAU,72,Color(color,alpha),1.6,true)
 for i in range(8):
  var p=at+Vector2.from_angle(rotation+i*TAU/8)*radius
  var d=Vector2.from_angle(rotation+i*TAU/8+0.7)*5
  beam(p-d,p+d,color,1,alpha)

func shard(at: Vector2,angle: float,length: float,color: Color,alpha=1.0) -> void:
 # Subpixel shards collapse at canvas coordinates; omit their invisible tail.
 if length<1.0 or alpha<0.002:return
 var direction=Vector2.from_angle(angle);var across=direction.orthogonal()
 var polygon=PackedVector2Array([at-direction*length*0.6,at+across*length*0.17,at+direction*length,at-across*length*0.17])
 c.draw_colored_polygon(polygon,Color(color,alpha*0.7))
 beam(at-direction*length*0.4,at+direction*length*0.8,color,1.1,alpha)

func ranged(id: String) -> bool:
 return id in ['apprentice','archmage','drake','dragon','demon','firelord','frostling','wyrm','necro','dryad','familiar','phoenix']

func trail() -> void:
 c=v.canvas
 var points=v.pointer_trail
 for i in range(1,points.size()):
  var a=points[i-1];var b=points[i]
  var alpha=clampf(1.0-float(b.age)/0.4,0,1)*0.65
  var color=v.element_color(v.game.cards[b.id].element)
  beam(a.position,b.position,color,2+alpha*3,alpha)
  if i%3==0:shard(b.position+Vector2(sin(i*3+v.clock)*14,0),-PI/2,8,color,alpha)

func event(p: Dictionary) -> void:
 c=v.canvas
 match str(p.kind):
  'shield_break':shield_crack(p.position,p.bubble_radius,p.age)
  'heal','buff':
   if p.has('drain_origin'):life_thread(p.drain_origin,p.position,p.age)

func frozen(unit: Dictionary) -> bool:
 return unit.frozen>0 or unit.get('frozen_lock',false)

func unit_statuses(unit: Dictionary) -> Array[StringName]:
 var icons: Array[StringName]=[]
 if unit.shield:icons.append(&"shield")
 if frozen(unit):icons.append(&"frozen")
 if 'poison' in unit.keywords:icons.append(&"poison")
 if 'lifesteal' in unit.keywords:icons.append(&"lifesteal")
 return icons

func status(unit: Dictionary,rect: Rect2,ice_growth: float) -> void:
 c=v.canvas
 var icons=unit_statuses(unit)
 if icons.is_empty():return
 var motion=not v.game.reduced_motion
 if unit.shield:
  divine_bubble(rect.get_center(),rect.size/2+Vector2.ONE*7,1.0)
 if frozen(unit):grow_ice(rect,ice_growth if motion else 1.0)
 if motion and 'poison' in unit.keywords:poison_drops(rect,int(unit.uid))

func divine_bubble(at: Vector2,radii: Vector2,alpha: float) -> void:
 var color: Color=STATUS_COLORS[&"shield"]
 var outline=PackedVector2Array()
 for i in range(40):outline.append(at+Vector2.from_angle(i*TAU/40)*radii)
 c.draw_colored_polygon(outline,Color(color,0.09*alpha))
 outline.append(outline[0])
 c.draw_polyline(outline,Color(color,0.78*alpha),2,true)
 var shine=PackedVector2Array()
 for i in range(9):shine.append(at+Vector2.from_angle(-2.75+i*0.11)*radii*0.9)
 c.draw_polyline(shine,Color('fff4cf',0.86*alpha),3,true)

func shield_crack(at: Vector2,radii: Vector2,age: float) -> void:
 var t=clampf(age/0.58,0,1)
 if t>=1:return
 if t<0.27:
  divine_bubble(at,radii,1-t)
  var crack=PackedVector2Array()
  for point in [Vector2(-0.86,-0.53),Vector2(-0.35,-0.38),Vector2(-0.46,-0.06),Vector2(0.08,0.08),Vector2(0.23,0.54),Vector2(0.60,0.8)]:
   crack.append(at+point*radii)
  c.draw_polyline(crack,Color('4b3327'),4,true)
  c.draw_polyline(crack,Color('fff5ce'),1.5,true)
  c.draw_line(crack[3],at+radii*Vector2(0.63,-0.35),Color('fff5ce'),2,true)
  return
 var drift=smoothstep(0.27,1.0,t)
 for i in range(8):
  var angle=i*TAU/8
  var middle=Vector2.from_angle(angle+0.28)
  var offset=middle*drift*45+Vector2.DOWN*drift*drift*22
  var end_a=at+offset+Vector2.from_angle(angle)*radii
  var end_b=at+offset+Vector2.from_angle(angle+0.56)*radii
  var tip=at+offset+middle*radii*0.67
  var alpha=1-drift
  c.draw_colored_polygon(PackedVector2Array([end_a,tip,end_b]),Color(1,0.84,0.48,alpha*0.33))
  c.draw_polyline(PackedVector2Array([end_a,tip,end_b]),Color(1,0.94,0.70,alpha),2,true)

func grow_ice(rect: Rect2,amount: float) -> void:
 var color: Color=STATUS_COLORS[&"frozen"]
 var ice=Rect2(rect.position+Vector2(0,rect.size.y*(1-amount)*0.92),Vector2(rect.size.x,rect.size.y*(0.08+0.92*amount)))
 c.draw_rect(ice,Color(color,0.14))
 var bottom=rect.position.y+rect.size.y*0.84
 for i in range(5):
  var at=Vector2(rect.position.x+rect.size.x*(0.12+i*0.19),bottom)
  shard(at,-PI/2+(i-2)*0.09,rect.size.y*(0.19+i%3*0.065)*amount,color,0.8)

func poison_drops(rect: Rect2,uid: int) -> void:
 for i in range(3):
  var phase=fposmod(v.clock*1.14+i/3.0+uid*0.17,1.0)
  var side=1 if i==1 else -1
  var at=rect.get_center()+Vector2(rect.size.x*(0.5+0.08*phase)*side,rect.size.y*(phase*0.70-0.33))
  var alpha=sin(phase*PI)
  var tint=Color(STATUS_COLORS[&"poison"],alpha)
  c.draw_colored_polygon(PackedVector2Array([at+Vector2(0,-8),at+Vector2(3,1),at+Vector2(-3,1)]),tint)
  c.draw_circle(at,3,tint,true,-1,true)

func armor_plates(at: Vector2,armor: int) -> void:
 c=v.canvas
 var count=mini(armor,6)
 for i in range(count):
  var offset=i-(count-1)/2.0
  var center=at+Vector2(offset*14,-30+absf(offset)*2)
  var plate=PackedVector2Array([center+Vector2(-8,-6),center+Vector2(8,-6),center+Vector2(6,4),center+Vector2(0,8),center+Vector2(-6,4),center+Vector2(-8,-6)])
  c.draw_colored_polygon(plate.slice(0,5),Color('5c7992'))
  c.draw_polyline(plate,Color('e3edf2'),1.5,true)
  c.draw_circle(center,1.5,Color('d0ac67'))

func life_thread(origin: Vector2,destination: Vector2,age: float) -> void:
 var progress=clampf(age/0.80,0,1)
 if progress>=1:return
 var bend=(destination-origin).normalized().orthogonal()*38
 var head=clampf(progress*1.7,0,1)
 var tail=smoothstep(0.32,1.0,progress)
 var alpha=1-smoothstep(0.67,1.0,progress)
 var points=PackedVector2Array()
 for i in range(17):
  var t=lerpf(tail,head,i/16.0)
  points.append(origin.lerp(destination,t)+bend*sin(t*PI))
 if head-tail>0.01:
  c.draw_polyline(points,Color(0.85,0.24,0.48,alpha*0.45),12,true)
  c.draw_polyline(points,Color(1,0.72,0.82,alpha),3,true)
 glow(points[-1],10,STATUS_COLORS[&"lifesteal"],alpha)

func environment() -> void:
 c=v.canvas
 # Coloured light left on the table by the last impacts.
 for effect in v.scenery:
  var fade=1.0-float(effect.age)/2.4
  glow(effect.position+Vector2(0,30),150,v.element_color(effect.element),fade*0.22)
