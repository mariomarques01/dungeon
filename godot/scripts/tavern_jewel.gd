extends RefCounted
# The cutter of the great heart: builds its ruby, frame and wings as light 3D meshes, and the
# one shader that lights them. The light is worked out in the shader, so no lamp is needed.
const LIGHT="""
shader_type spatial;
render_mode unshaded,cull_disabled,shadows_disabled,ambient_light_disabled,fog_disabled;
// Place and size of each shard, and its turn: only the ruby uses them.
uniform vec4 place[30];
uniform vec4 turn[30];
uniform bool cut_stone=false;
uniform vec3 room=vec3(1.0);
uniform float beat=0.0;
uniform float call=0.0;
uniform float heat=0.0;
uniform float blow=0.0;
uniform float harm=0.0;
uniform float clock=0.0;
varying vec3 facing;
varying vec3 world;
// x: 0 ruby, 1 gold, 2 empty case. y: light that reaches it. z: broken face. w: how deep the stone is.
varying vec4 kind;
varying vec2 inside;
varying vec3 facet_edge;
// A number from 0 to 1, the same over one facet.
varying float chance;
vec3 spin(vec4 q,vec3 p){ return p+2.0*cross(q.xyz,cross(q.xyz,p)+q.w*p); }
void vertex(){
 vec3 n=NORMAL;
 if(cut_stone){
  int i=int(UV2.x+0.5);
  VERTEX=spin(turn[i],VERTEX*place[i].w)+place[i].xyz;
  n=spin(turn[i],n);
 }
 facing=(MODEL_MATRIX*vec4(n,0.0)).xyz;
 world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 kind=vec4(COLOR.r*2.0,COLOR.g,COLOR.b,UV2.y);
 inside=UV;
 facet_edge=CUSTOM0.xyz;
 chance=COLOR.a;
}
float lamp(vec3 ray,vec3 at,float narrow){ return exp((dot(ray,at)-1.0)*narrow); }
// What the jewel mirrors: the dark hall, two torches, the bright sky of the table and the river below.
vec3 hall(vec3 ray){
 vec3 c=mix(vec3(0.05,0.02,0.05),vec3(0.36,0.25,0.27),smoothstep(-0.7,0.9,ray.y));
 c+=vec3(1.0,0.74,0.46)*(1.7*lamp(ray,vec3(-0.560,0.660,0.500),16.0)+1.2*lamp(ray,vec3(0.640,0.560,0.526),20.0));
 c+=vec3(1.0,0.93,0.86)*0.75*smoothstep(0.50,0.72,ray.y)*smoothstep(0.05,0.45,ray.z)*(1.0-smoothstep(0.55,0.90,abs(ray.x)));
 c+=vec3(0.95,0.45,0.30)*0.40*lamp(ray,vec3(0.0,-0.780,0.626),7.0);
 return c;
}
void fragment(){
 vec3 eye=normalize(CAMERA_POSITION_WORLD-world);
 vec3 n=normalize(facing);
 if(dot(n,eye)<0.0)n=-n;
 float rim=1.0-clamp(dot(n,eye),0.0,1.0);
 vec3 mirror=reflect(-eye,n);
 vec3 c;
 if(kind.x<0.5){
  // The ray enters the stone, meets the facets of its back and leaves again.
  vec3 ray=refract(-eye,n,0.60);
  vec2 deep=inside+ray.xy/max(0.25,-ray.z)*0.34*kind.w;
  float side=floor(atan(deep.x,-deep.y)/6.2831853*12.0);
  float angle=(side+0.5)/12.0*6.2831853;
  // Under the table the back is seen as a star; under each facet of the rim, as one flat tone.
  vec3 back=normalize(mix(vec3(-n.xy*1.25,0.70),vec3(sin(angle)*0.50,-cos(angle)*0.50,0.72),kind.w));
  float own=mix(chance,fract(side*0.382+0.1),kind.w);
  // Each facet catches the torches at its own moment while the jewel moves.
  float twinkle=0.5+0.5*sin(own*6.2831853*3.0+n.x*7.0+n.y*6.0);
  float lit=clamp(dot(n,vec3(-0.35,0.72,0.60)),0.0,1.0);
  float light=dot(hall(reflect(ray,back)),vec3(0.40,0.40,0.20))*0.45+0.85*lit*lit*lit*(0.25+1.05*twinkle*twinkle)+0.13*twinkle;
  // Little light stays wine red, much light turns to a clear crimson.
  c=mix(vec3(0.20,0.004,0.030),vec3(0.86,0.030,0.075),smoothstep(0.04,0.72,light));
  c=mix(c,vec3(1.0,0.36,0.30),smoothstep(0.85,1.9,light)*0.75);
  c*=0.80+0.30*lit;
  // Polished edges between the facets.
  vec3 near=facet_edge/max(fwidth(facet_edge),vec3(0.00001));
  c+=vec3(1.0,0.42,0.38)*(1.0-smoothstep(0.2,1.5,min(near.x,min(near.y,near.z))))*(0.04+0.20*lit)*(0.4+0.6*twinkle);
  // The heart of light swells at each beat.
  float core=exp(-dot(inside-vec2(0.0,-0.04),inside-vec2(0.0,-0.04))*9.0);
  c+=vec3(0.62,0.045,0.040)*core*(0.22+0.60*beat);
  c+=hall(mirror)*vec3(1.0,0.80,0.80)*(0.12+0.88*pow(rim,4.0))*1.05;
  c=mix(c,mix(vec3(0.42,0.0,0.03),vec3(1.0,0.26,0.20),clamp(lit*0.9+rim*0.5,0.0,1.0)),kind.z*0.8);
  float wave=pow(0.5+0.5*sin(length(inside)*12.0-clock*5.0),4.0)*call;
  c+=mix(vec3(0.55,0.28,0.07),vec3(0.75,0.22,0.06),heat)*wave*0.55;
  // The wings lose their light with the life.
  if(!cut_stone)c*=1.0-0.50*harm;
  c+=vec3(1.0,0.42,0.26)*blow*0.20;
 }else if(kind.x<1.5){
  vec3 seen=hall(mirror);
  float light=dot(seen,vec3(0.40,0.40,0.20));
  c=mix(vec3(0.27,0.095,0.025),vec3(0.90,0.52,0.13),smoothstep(0.05,0.36,light));
  c=mix(c,vec3(1.0,0.92,0.62),smoothstep(0.36,0.95,light));
  c+=vec3(0.45,0.10,0.05)*rim*rim*0.35*(1.0+beat);
  c+=vec3(1.0,0.62,0.20)*call*(0.16+0.16*sin(clock*5.0))+vec3(1.0,0.5,0.3)*blow*0.25;
 }else{
  // The empty case: dark walls around the embers of the lost life.
  float far=length(inside*vec2(1.0,1.15));
  float smoke=0.5+0.5*sin(inside.x*17.0+sin(inside.y*14.0+clock*0.7)*1.8+clock*0.5)*sin(inside.y*19.0-clock*0.9+inside.x*6.0);
  float ember=exp(-far*far*5.5)*(1.0-0.85*smoothstep(0.95,1.0,harm));
  c=mix(vec3(0.13,0.010,0.040),vec3(0.62,0.040,0.055),ember*(0.55+0.45*smoke+0.5*beat));
  c+=vec3(1.0,0.26,0.08)*ember*ember*(0.12+0.38*beat);
  c+=hall(mirror)*vec3(0.42,0.10,0.12)*0.8;
 }
 c*=kind.y*room;
 // Bright light folds softly instead of burning to white.
 c=c/(1.0+max(max(c.r,max(c.g,c.b))-0.82,0.0)*0.55);
 ALBEDO=clamp(c,0.0,1.0);
}
"""

const RUBY=0.0
const GOLD=0.5
const CASE=1.0

# Triangles waiting to become one mesh.
class Soup:
 var points=PackedVector3Array()
 var normals=PackedVector3Array()
 var spots=PackedVector2Array()
 var extra=PackedVector2Array()
 var colors=PackedColorArray()
 # How far each corner is from the three edges of its facet: 1 means no polished edge.
 var edges=PackedFloat32Array()
 func corner(at: Vector3,normal: Vector3,spot: Vector2,tone: Color,more: Vector2,edge=Vector3.ONE) -> void:
  edges.append_array([edge.x,edge.y,edge.z]);points.append(at);normals.append(normal);spots.append(spot);colors.append(tone);extra.append(more)
 # One flat facet: the normal always looks to the given side.
 func facet(a: Vector3,b: Vector3,c: Vector3,spots_: Array,tone: Color,more: Vector2,towards: Vector3,near=[Vector3.ONE,Vector3.ONE,Vector3.ONE]) -> void:
  var normal=(b-a).cross(c-a)
  if normal.length_squared()<1e-14:return
  normal=normal.normalized()
  if normal.dot(towards)<0:normal=-normal
  corner(a,normal,spots_[0],tone,more,near[0]);corner(b,normal,spots_[1],tone,more,near[1]);corner(c,normal,spots_[2],tone,more,near[2])
 func mesh() -> ArrayMesh:
  var data=[]
  data.resize(Mesh.ARRAY_MAX)
  data[Mesh.ARRAY_VERTEX]=points
  data[Mesh.ARRAY_NORMAL]=normals
  data[Mesh.ARRAY_TEX_UV]=spots
  data[Mesh.ARRAY_TEX_UV2]=extra
  data[Mesh.ARRAY_COLOR]=colors
  data[Mesh.ARRAY_CUSTOM0]=edges
  var result=ArrayMesh.new()
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},Mesh.ARRAY_CUSTOM_RGB_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
  return result

static func skin(shader: Shader) -> ShaderMaterial:
 var result=ShaderMaterial.new()
 result.shader=shader
 return result

# A tube of gold with any profile: rings of points and normals, joined one to the next.
static func sweep(soup: Soup,rings: Array,closed: bool,tone: Color) -> void:
 var count=rings.size()
 for i in range(count if closed else count-1):
  var a: Dictionary=rings[i]
  var b: Dictionary=rings[(i+1)%count]
  var wide: int=a.points.size()
  for k in range(wide):
   var next=(k+1)%wide
   for pick in [[a,k],[b,k],[b,next],[a,k],[b,next],[a,next]]:
    soup.corner(pick[0].points[pick[1]],pick[0].normals[pick[1]],Vector2.ZERO,tone,Vector2.ZERO)

static func bead(soup: Soup,at: Vector3,size: Vector3,tone: Color,more=Vector2.ZERO) -> void:
 var spot=func(i,j):
  var up=PI*i/6.0
  var around=TAU*j/10.0
  return Vector3(sin(up)*cos(around),cos(up),sin(up)*sin(around))
 for i in range(6):
  for j in range(10):
   for pick in [[i,j],[i+1,j],[i+1,j+1],[i,j],[i+1,j+1],[i,j+1]]:
    var way: Vector3=spot.call(pick[0],pick[1])
    soup.corner(at+way*size,(way/size).normalized(),Vector2(way.x,way.y)*0.3,tone,more)

# One feather: a long cut stone in a golden edge. `long` runs from the root to the tip.
static func feather(soup: Soup,root: Vector3,long: Vector3,wide: float,edge: float,lean: float,bend: float,stone: Color,metal: Color) -> void:
 var length=long.length()
 var along=long/length
 var across=along.cross(Vector3.BACK).normalized()
 var up=across.cross(along).normalized()
 across=across.rotated(along,lean);up=up.rotated(along,lean)
 var steps=[0.0,0.40,0.74,0.90,1.0]
 var widths=[0.36,0.86,1.0,0.70,0.0]
 var place=func(s: float,x: float,z: float):return root+along*(s*length)+across*(x+bend*length*(s*s))+up*z
 for i in range(steps.size()-1):
  var s0: float=steps[i]
  var s1: float=steps[i+1]
  for way in [1.0,-1.0]:
   # The golden edge, rounded by two slopes.
   var g0: float=widths[i]*wide+edge
   var g1: float=widths[i+1]*wide+edge*(1.0 if i<steps.size()-2 else 0.0)
   var long1=s1*(1.0 if i<steps.size()-2 else 1.0+edge*1.6/length)
   for slope in [[0.0,-1.0,-edge*0.9,edge*0.55],[-1.0,-1.9,edge*0.55,-edge*0.2]]:
    var a=place.call(s0,(g0+slope[0]*edge*0.75)*way,slope[2])
    var b=place.call(long1,maxf(0,g1+slope[0]*edge*0.75)*way,slope[2])
    var c=place.call(long1,maxf(0,g1+slope[1]*edge*0.75)*way,slope[3])
    var d=place.call(s0,maxf(0,g0+slope[1]*edge*0.75)*way,slope[3])
    soup.facet(a,b,c,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],metal,Vector2.ZERO,up)
    soup.facet(a,c,d,[Vector2.ZERO,Vector2.ZERO,Vector2.ZERO],metal,Vector2.ZERO,up)
   # The stone: a steep bevel and a gentle slope up to the ridge.
   var w0: float=widths[i]*wide
   var w1: float=widths[i+1]*wide
   for slope in [[1.0,0.62,0.0,0.30],[0.62,0.0,0.30,0.44]]:
    var spot=func(s,x):return Vector2(x/wide*0.22,0.45-s*0.9)
    var a=place.call(s0,w0*slope[0]*way,wide*slope[2])
    var b=place.call(s1,w1*slope[0]*way,wide*slope[2])
    var c=place.call(s1,w1*slope[1]*way,wide*slope[3]*(1.0 if w1>0 else 0.0))
    var d=place.call(s0,w0*slope[1]*way,wide*slope[3])
    var spots=[spot.call(s0,w0*slope[0]*way),spot.call(s1,w1*slope[0]*way),spot.call(s1,w1*slope[1]*way),spot.call(s0,w0*slope[1]*way)]
    var tone=Color(stone,fposmod(stone.g*7.0+(0.31 if i==steps.size()-2 else 0.0)+slope[0]*0.7+way*0.13,1.0))
    var far=Vector3(1,1,1)
    soup.facet(a,b,c,[spots[0],spots[1],spots[2]],tone,Vector2.ZERO,up,[far,far,Vector3(1,0,1)])
    soup.facet(a,c,d,[spots[0],spots[2],spots[3]],tone,Vector2.ZERO,up,[far,Vector3(1,0,1),Vector3(1,0,1)])

# A wing between the heart and the border of the arena. `arm` is its upper line and `floor_line`
# where the feathers end, both from the heart outwards. `spread` is the share of the arm that holds
# feathers: short, they open like a fan; long, they lie one after the other.
static func wing(arm: PackedVector2Array,floor_line: PackedVector2Array,unit: float,spread: float) -> ArrayMesh:
 var soup=Soup.new()
 var way=signf(arm[-1].x-arm[0].x)
 var reach=length_of(arm)
 var count=clampi(roundi(reach/(42.0*unit)),6,12)
 # Long feathers sweep outwards: each one leaves the arm well before the place where it ends.
 # What lies on top is drawn first, so what it hides costs nothing.
 for row in [1,0]:
  for i in range(count):
   var t=i/float(count-1)
   var root=along_line(arm,spread*pow(t,1.1))
   var tip=along_line(floor_line,lerpf(0.12,1.0,pow(t,0.85)))
   var stone=lerpf(0.80,0.62,t)
   var high=-5.0-i*1.8
   if row==1:
    # A short, brighter row covers the roots.
    root=along_line(arm,minf(0.80,spread*1.25)*t)
    tip=root.lerp(along_line(floor_line,lerpf(0.10,1.0,pow(t,0.85))),0.50)
    stone=lerpf(1.0,0.84,t)
    high=4.0-i*0.7
   var from=Vector3(root.x,root.y,high*unit)
   var long=Vector3(tip.x,tip.y,(high+3.0)*unit)-from
   # As wide as the space to the next one, so the wing has no holes.
   var gap=minf(length_of(floor_line)/count*(0.46 if row==0 else 0.36),long.length()*0.24)
   feather(soup,from,long,gap,(3.0 if row==0 else 2.4)*unit,-0.22*way,0.07*way,Color(RUBY,minf(1.0,stone),0),Color(GOLD,minf(1.0,stone+0.22),0))
 var rings=[]
 for i in range(33):
  var t=i/32.0
  var at=along_line(arm,t)
  var forward=(along_line(arm,minf(1,t+0.02))-along_line(arm,maxf(0,t-0.02))).normalized()
  var normal=forward.orthogonal()
  var size=lerpf(11.0,5.0,t)*unit
  var points=PackedVector3Array()
  var normals=PackedVector3Array()
  for k in range(9):
   var angle=TAU*k/9.0
   var out=Vector3(normal.x*cos(angle),normal.y*cos(angle),sin(angle))
   points.append(Vector3(at.x,at.y,5.0*unit)+out*size)
   normals.append(out)
  rings.append({'points':points,'normals':normals})
 sweep(soup,rings,false,Color(GOLD,1.0,0))
 var last=arm[-1]
 bead(soup,Vector3(last.x,last.y,6*unit),Vector3.ONE*7.0*unit,Color(GOLD,1.0,0))
 return soup.mesh()

static func length_of(line: PackedVector2Array) -> float:
 var total=0.0
 for i in range(1,line.size()):total+=line[i-1].distance_to(line[i])
 return total

static func along_line(line: PackedVector2Array,share: float) -> Vector2:
 var left=length_of(line)*clampf(share,0,1)
 for i in range(1,line.size()):
  var piece=line[i-1].distance_to(line[i])
  if left<=piece and piece>0:return line[i-1].lerp(line[i],left/piece)
  left-=piece
 return line[-1]

# The frame that holds the ruby, and the empty case behind it. `line` goes around the stone.
static func frame(line: PackedVector2Array) -> ArrayMesh:
 var soup=Soup.new()
 var count=line.size()
 # Across the frame (0 is the rim of the stone) and in depth, with the way each corner looks.
 var profile=[Vector2(0.052,-0.17),Vector2(0.066,-0.10),Vector2(0.066,0.030),Vector2(0.052,0.066),Vector2(0.030,0.082),Vector2(0.006,0.072),Vector2(-0.012,0.042),Vector2(-0.012,-0.17)]
 var looks=[Vector2(0.9,-0.4),Vector2(1,-0.1),Vector2(1,0.25),Vector2(0.75,0.7),Vector2(0,1),Vector2(-0.72,0.7),Vector2(-1,0.2),Vector2(-1,0)]
 var rings=[]
 for i in range(count):
  var before=(line[i]-line[(i-1+count)%count]).normalized()
  var after=(line[(i+1)%count]-line[i]).normalized()
  # The line runs clockwise from the dip: its left side is always the outer one.
  var normal=-(before.orthogonal()+after.orthogonal()).normalized()
  var stretch=1.0/maxf(0.55,absf(normal.dot(after.orthogonal())))
  var points=PackedVector3Array()
  var normals=PackedVector3Array()
  for k in range(profile.size()):
   var at=line[i]+normal*profile[k].x*stretch
   points.append(Vector3(at.x,at.y,profile[k].y))
   normals.append(Vector3(normal.x*looks[k].x,normal.y*looks[k].x,looks[k].y).normalized())
  rings.append({'points':points,'normals':normals})
 sweep(soup,rings,true,Color(GOLD,1.0,0))
 # A small ruby closes the dip, where both lobes meet.
 var dip=line[0]
 bead(soup,Vector3(dip.x,dip.y+0.012,0.060),Vector3(0.046,0.052,0.040),Color(GOLD,1.0,0))
 bead(soup,Vector3(dip.x,dip.y+0.012,0.082),Vector3(0.028,0.033,0.034),Color(RUBY,1.0,0,0.3))
 # The case: a bowl of dark ruby.
 for i in range(count):
  var a=line[i]
  var b=line[(i+1)%count]
  for level in range(3):
   var near=1.0-level/3.0
   var far=1.0-(level+1)/3.0
   var deep=func(share):return -0.06-0.11*(1.0-share*share)
   var corners=[Vector3(a.x*near,a.y*near,deep.call(near)),Vector3(b.x*near,b.y*near,deep.call(near)),Vector3(b.x*far,b.y*far,deep.call(far)),Vector3(a.x*far,a.y*far,deep.call(far))]
   for pick in [0,1,2,0,2,3]:
    var at: Vector3=corners[pick]
    soup.corner(at,Vector3(-at.x*0.9,-at.y*0.9,1).normalized(),Vector2(at.x,at.y),Color(CASE,1.0 if pick>1 or level>0 else 0.45,0),Vector2.ZERO)
 return soup.mesh()
