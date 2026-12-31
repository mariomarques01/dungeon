extends RefCounted
# What each card does on screen. The element gives colour and matter; the ability
# gives the shape: a bite closes jaws, a breath is a cone, roots rise from the floor.
# Built only from the pooled quads and particles of tavern_vfx.gd.

const Vfx=preload("res://scripts/tavern_vfx.gd")
const Recipes=preload("res://scripts/tavern_recipes.gd")
enum {JAWS=20,CONE,SPIKES,PILLAR,BLADE,TETHER,WINGS,TORNADO,SPLASH,FLAMES,ORB,SPIRIT,WALL,SKULL,ROOTS,DOME,SHOCK,CLASH,CLEAVE,AXE}

# move: how the body travels. tone: palette. guard: what rises when it is attacked.
const BOOK={
 'ember_spark':{'move':'hop','tone':'fire','guard':'fire'},
 'stoneguard':{'move':'slam','tone':'moss','guard':'stone'},
 'wolf':{'move':'pounce','tone':'nature','guard':'beast'},
 'apprentice':{'move':'cast','tone':'arcane','guard':'ward'},
 'drake':{'move':'breath','tone':'fire','guard':'fire'},
 'dryad':{'move':'cast','tone':'nature','guard':'wood'},
 'panther':{'move':'vanish','tone':'dark','guard':'shadow'},
 'beetle':{'move':'charge','tone':'gold','guard':'metal'},
 'firelord':{'move':'slam','tone':'fire','guard':'fire'},
 'frostling':{'move':'cast','tone':'ice','guard':'ice'},
 'treant':{'move':'root','tone':'nature','guard':'wood'},
 'knight':{'move':'cast','tone':'gold','guard':'metal'},
 'necro':{'move':'cast','tone':'dark','guard':'shadow'},
 'gryphon':{'move':'dive','tone':'lightning','guard':'feather'},
 'golem':{'move':'slam','tone':'earth','guard':'stone'},
 'familiar':{'move':'pounce','tone':'arcane','guard':'ward'},
 'serpent':{'move':'bite','tone':'venom','guard':'venom'},
 'dragon':{'move':'breath','tone':'amber','guard':'scale'},
 'archmage':{'move':'cast','tone':'star','guard':'ward'},
 'demon':{'move':'slam','tone':'fire','guard':'fire'},
 'phoenix':{'move':'dive','tone':'holyfire','guard':'feather'},
 'wyrm':{'move':'breath','tone':'ice','guard':'ice'},
 'token_skeleton':{'move':'charge','tone':'bone','guard':'bone'},
 'token_wolf':{'move':'pounce','tone':'spirit','guard':'spirit'},
 'token_pebble':{'move':'hop','tone':'earth','guard':'stone'},
 'saboteur':{'move':'hop','tone':'lightning','guard':'metal'},
 'sentinel':{'move':'charge','tone':'ice','guard':'metal'},
 'warlord':{'move':'slam','tone':'bite','guard':'beast'},
}
var engine_ref: WeakRef
var x: Vfx:
 get:return engine_ref.get_ref()
var v:
 get:return x.v

func _init(engine) -> void:
 engine_ref=weakref(engine)

static func sheet(id: String) -> Dictionary:
 return BOOK.get(id,{'move':'pounce','tone':'arcane','guard':'ward'})

func tint(tone: String,level=1) -> Color:
 return Vfx.PALETTES[tone][level]

func unit_size() -> Vector2:
 return v.layout.slot_sizes[0]

# The creature's own portrait as a translucent apparition.
func spirit(id: String,at: Vector2,size: float,seconds: float,tone: String,options: Dictionary={}) -> void:
 var record=options.duplicate()
 record.merge({'card':id,'under':not options.has('follow')})
 x.quad(SPIRIT,at,Vector2.ONE*size,seconds,tone,record)

func beam(kind: int,from: Vector2,to: Vector2,thickness: float,seconds: float,tone: String,options: Dictionary={}) -> void:
 var path=to-from
 var record=options.duplicate()
 record.merge({'rotation':path.angle()})
 # The bolt runs along its height, every other strand along its width.
 var bolt=kind==Vfx.BOLT
 if bolt:record.rotation=path.angle()-PI/2
 var reach=maxf(60,path.length())
 x.quad(kind,from+path/2,Vector2(thickness,reach) if bolt else Vector2(reach,thickness),seconds,tone,record)

func row_center(side: int) -> Vector2:
 return Vector2(v.layout.w/2,v.layout.player_row if side==0 else v.layout.enemy_row)

# ------------------------------------------------------------------ the card in the hand
# A little of the ability escapes from the card: [sprite, tone, rise].
const LEAK={
 'ember_spark':[Vfx.STREAK,'fire',-230],'stoneguard':[Vfx.ROCK,'moss',190],'wolf':[Vfx.STAR,'spirit',-70],'apprentice':[Vfx.RUNE,'arcane',-120],
 'drake':[Vfx.EMBER,'fire',-190],'dryad':[Vfx.LEAF,'blossom',-60],'panther':[Vfx.SMOKE,'dark',-90],'beetle':[Vfx.PLATE,'gold',170],
 'firelord':[Vfx.EMBER,'fire',-230],'frostling':[Vfx.SHARD,'ice',120],'treant':[Vfx.LEAF,'nature',80],'knight':[Vfx.STAR,'gold',-130],
 'necro':[Vfx.SKULL,'dark',-120],'gryphon':[Vfx.FEATHER,'steel',70],'golem':[Vfx.ROCK,'earth',240],'familiar':[Vfx.STAR,'arcane',-50],
 'serpent':[Vfx.DROP,'venom',300],'dragon':[Vfx.EMBER,'amber',-230],'archmage':[Vfx.STAR,'star',-110],'demon':[Vfx.EMBER,'fire',-260],
 'phoenix':[Vfx.FEATHER,'holyfire',-60],'wyrm':[Vfx.SHARD,'ice',90],
 'saboteur':[Vfx.PLATE,'lightning',260],'sentinel':[Vfx.DROP,'ice',240],'warlord':[Vfx.EMBER,'bite',-170],
 'fireball':[Vfx.EMBER,'fire',-230],'meteor':[Vfx.EMBER,'fire',-200],'bolt':[Vfx.STREAK,'lightning',0],'tide':[Vfx.DROP,'tide',220],
 'healing':[Vfx.CROSS,'heal',-150],'frost':[Vfx.SHARD,'ice',110],'blizzard':[Vfx.SHARD,'ice',60],'barrier':[Vfx.STAR,'gold',-60],
 'missiles':[Vfx.STREAK,'arcane',-90],'wisdom':[Vfx.RUNE,'arcane',-120],'roots':[Vfx.LEAF,'nature',90],'blessing':[Vfx.FEATHER,'gold',-60],
 'vortex':[Vfx.SMOKE,'dark',-40],'pack':[Vfx.STAR,'spirit',-80],'rune_blade':[Vfx.ROCK,'ruin',-90],'crystal':[Vfx.SHARD,'ice',-90],
}

func leak(id: String,rect: Rect2,count: int) -> void:
 if not LEAK.has(id):return
 var kind: int=LEAK[id][0]
 var color=tint(LEAK[id][1])
 color=Color(color.lightened(0.25),0.85)
 if kind==Vfx.SMOKE:color=Color(tint(LEAK[id][1],2).lightened(0.10),0.50)
 # From the picture, not from the text: the rule stays readable.
 var window=Rect2(rect.position+rect.size*Vector2(0.14,0.10),rect.size*Vector2(0.72,0.38))
 x.emit(kind,window.get_center(),color,count,{'speed':95,'gravity':Vector2(0,LEAK[id][2]),'scale':(0.42 if kind!=Vfx.SMOKE else 1.3)*clampf(rect.size.x/200.0,0.5,1.2),'life':0.95,'radius':window.size.x*0.42})

# The picture steps out of the card on its way to the board, and the ability seal lights up.
func emerge(id: String,card: Node2D,action: Dictionary) -> void:
 var tone: String=LEAK[id][1] if LEAK.has(id) else 'arcane'
 var minion=v.game.cards[id].kind=='minion'
 spirit(id,card.position,270,0.95,tone,{'follow':card,'offset':Vector2(0,-74),'rise':-46.0,'grow':0.42,'opacity':0.85,'action_end':action,'delay':0.05})
 x.quad(Vfx.FLARE,card.position,Vector2.ONE*150,0.55,tone,{'follow':card,'offset':Vector2(0,150),'opacity':0.75,'action_end':action,'delay':0.04 if minion else 0.0})

# ------------------------------------------------------------------ body motion
# u: 0 at the gesture, 1 at the contact, up to 2 while returning.
func pose(id: String,rect: Rect2,action: Dictionary,time: float) -> Dictionary:
 var move: String=sheet(id).move
 var impact: float=action.impact
 var u=clampf(time/impact,0,2)
 var home=rect.get_center()
 var target: Vector2=action.destination
 var direction: Vector2=(target-action.origin).normalized()
 var gap=target-direction*rect.size.y*0.42
 var back=1.0-smoothstep(1.18,1.9,u)
 var alpha=1.0
 var scale=1.0
 var at=home
 match move:
  'pounce','hop':
   # Crouch, leap in an arc and fall on the target.
   var leap=clampf((u-0.30)/0.70,0,1)
   leap*=leap
   at=home.lerp(gap,leap if u<=1 else back)
   if u<=1:at.y-=sin(leap*PI)*(120 if move=='pounce' else 170)
   at-=direction*22*smoothstep(0,0.28,u)*(1-smoothstep(0.28,0.5,u))
   scale=1.0+0.18*sin(leap*PI) if u<=1 else 1.0
  'charge','bite':
   # Long recoil, then a straight dash. A bite strikes later and faster.
   var dash=pow(clampf((u-(0.55 if move=='charge' else 0.72))/(0.45 if move=='charge' else 0.28),0,1),2)
   at=home.lerp(gap,dash if u<=1 else back)
   at-=direction*(46 if move=='charge' else 30)*smoothstep(0,0.5,u)*(1-dash)
   if move=='bite' and u<0.72:at.x+=sin(u*22)*9
  'slam':
   # Rises above the target, hangs and drops with all its weight.
   var rise=smoothstep(0.08,0.62,u)
   var fall=pow(clampf((u-0.72)/0.28,0,1),3)
   var above=target-Vector2(0,rect.size.y*1.05)
   if u<=1:
    at=home.lerp(above,rise).lerp(gap,fall)
    scale=1.0+0.38*rise*(1-fall)
   else:at=home.lerp(gap,back)
  'dive':
   # Climbs out over the board and stoops down on the prey.
   var climb=smoothstep(0,0.48,u)
   var stoop=pow(clampf((u-0.52)/0.48,0,1),2)
   var sky=home.lerp(target,0.35)-Vector2(direction.y*150+90,rect.size.y*1.5)
   if u<=1:
    at=home.lerp(sky,climb).lerp(gap,stoop)
    scale=1.0+0.30*climb*(1-stoop)
   else:at=home.lerp(gap,back)
  'vanish':
   # Dissolves, reappears behind the prey and returns through the shadow.
   var behind=target+direction*rect.size.y*0.30
   if u<0.62:
    alpha=1.0-smoothstep(0.10,0.42,u)
    at=home
   elif u<=1.35:
    alpha=smoothstep(0.66,0.90,u)
    at=(behind-direction*40*(1-clampf((u-0.7)/0.3,0,1)))
   else:
    alpha=clampf(absf(u-1.55)/0.2,0,1)
    at=behind if u<1.55 else home
  'breath':
   # Inhales leaning back and holds its ground while breathing.
   var inhale=smoothstep(0,0.62,u)*(1-smoothstep(0.70,0.92,u))
   var push=smoothstep(0.78,1.0,u)*(1-smoothstep(1.35,1.9,u))
   at=home-direction*30*inhale+direction*34*push
   scale=1.0+0.16*inhale+0.05*push
  'root':
   var press=smoothstep(0.1,0.7,u)*(1-smoothstep(1.1,1.7,u))
   at=home+Vector2(sin(u*40)*3*press,10*press)
  _:
   # Casters float up and thrust towards the target at the release.
   var lift=smoothstep(0,0.55,u)*(1-smoothstep(1.2,1.9,u))
   at=home-Vector2(0,26*lift)+direction*26*sin(PI*clampf((u-0.7)/0.6,0,1))
   scale=1.0+0.08*lift
 # The gait of the card on top of the common path; nothing is left of it on the contact.
 var gait: Array=Recipes.GAIT.get(id,[0,0,0,0,0])
 var swing=sin(PI*clampf(u,0,1))
 at.y-=gait[0]*swing
 at-=direction*gait[1]*sin(PI*clampf(u/0.55,0,1))
 at+=direction.orthogonal()*gait[2]*swing
 at.x+=sin(u*34)*gait[4]*clampf(1.0-u,0,1)*smoothstep(0,0.2,u)
 scale+=gait[3]*swing
 return {'at':at,'scale':scale,'alpha':alpha}

# ------------------------------------------------------------------ attack
# Wind-up: from the gesture to the contact.
func attack(action: Dictionary) -> void:
 var id: String=action.id
 var from: Vector2=action.origin
 var to: Vector2=action.destination
 var hit: float=action.impact
 var tone: String=sheet(id).tone
 var way=(to-from).normalized()
 var size=unit_size()
 if sheet(id).move in ['charge','bite','dive'] and not v.stage.strained():
  # Afterimages along the last stretch of the run.
  for i in range(3):spirit(id,from.lerp(to,0.30+0.20*i),size.y*(0.95+0.08*i),0.24,tone,{'delay':hit*(0.74+0.08*i),'opacity':0.45})
 accent('attack',id,from,way)
 match id:
  'ember_spark':
   x.emit(Vfx.STREAK,from,tint('fire'),12,{'speed':240,'life':0.35,'scale':0.6})
   x.comet('fire',action,from,to,95,{'arc':150.0,'begin':0.10})
  'token_pebble':x.emit(Vfx.ROCK,from,Color(0.8,0.7,0.58),6,{'speed':190,'scale':0.35})
  'wolf','token_wolf':
   x.emit(Vfx.SMOKE,from+Vector2(0,size.y*0.4),Color(0.5,0.42,0.32,0.5),5,{'speed':120,'scale':1.0,'gravity':Vector2(0,-30),'life':0.5})
   spirit(id,from,size.x*2.1,hit+0.16,'spirit',{'from':from,'to':to,'arc':110.0,'grow':0.35})
  'panther':
   x.quad(Vfx.VORTEX,from,Vector2.ONE*size.y*1.3,0.55,'dark')
   x.emit(Vfx.SMOKE,from,Color(0.20,0.06,0.33,0.75),10,{'speed':130,'scale':1.7,'gravity':Vector2(0,-70),'life':0.7})
   x.quad(Vfx.VORTEX,to+way*size.y*0.3,Vector2.ONE*size.y*1.1,0.50,'dark',{'delay':hit*0.45})
  'beetle':
   x.emit(Vfx.STREAK,from-way*30,tint('gold'),16,{'speed':420,'direction':-way,'spread':24.0,'gravity':Vector2.ZERO,'life':0.4,'delay':hit*0.5})
   x.quad(Vfx.FLARE,from+way*size.y*0.35,Vector2.ONE*150,hit,'gold')
  'knight':
   # A sword of light forms above the target and falls on the contact.
   x.quad(PILLAR,to-Vector2(0,150),Vector2(260,560),0.75,'gold',{'opacity':0.42})
   x.quad(BLADE,to,Vector2(190,430),hit+0.34,'gold',{'from':to-Vector2(0,430),'to':to-Vector2(0,120),'fall':hit})
  'demon':
   x.quad(Vfx.CIRCLE,to,Vector2.ONE*300,hit+0.4,'fire',{'ground':true})
   x.quad(BLADE,to,Vector2(260,560),hit+0.36,'fire',{'from':to-Vector2(0,560),'to':to-Vector2(0,150),'fall':hit})
   x.emit(Vfx.EMBER,to,tint('fire'),16,{'speed':210,'gravity':Vector2(0,-420),'radius':90.0,'life':0.6})
  'golem','stoneguard':
   # The shadow under the falling body announces the weight.
   x.quad(Vfx.CIRCLE,to,Vector2(260,200),hit,'earth',{'ground':true})
   x.emit(Vfx.ROCK,from+Vector2(0,size.y*0.4),Color(0.72,0.64,0.55),10,{'speed':260,'direction':Vector2.UP,'spread':40.0,'gravity':Vector2(0,900),'scale':0.4,'radius':46.0})
  'firelord':
   x.emit(Vfx.EMBER,from,tint('fire'),20,{'speed':240,'gravity':Vector2(0,-300),'scale':0.5})
   x.quad(Vfx.CRACKS,to,Vector2.ONE*260,hit+0.7,'fire',{'ground':true})
  'treant':
   # The ground opens in a line from the tree to the victim.
   for i in range(4):
    x.quad(ROOTS,from.lerp(to,0.25+i*0.18)+Vector2(0,10),Vector2(150,140+i*20),0.62,'nature',{'delay':hit*(0.2+i*0.17)})
  'dryad':
   beam(TETHER,from,to,120,hit+0.42,'nature')
  'gryphon':
   x.quad(WINGS,from,Vector2(size.x*3.2,size.y*1.7),hit*1.1,'lightning')
   x.emit(Vfx.FEATHER,from,Color('ffe3ac'),12,{'speed':230,'gravity':Vector2(0,120),'scale':0.5,'life':1.0})
  'phoenix':
   x.quad(WINGS,from,Vector2(size.x*3.8,size.y*2.1),hit*1.2,'holyfire',{'from':from,'to':to,'arc':230.0})
   x.emit(Vfx.FEATHER,from,Color('ffc66e'),14,{'speed':210,'gravity':Vector2(0,60),'scale':0.5,'life':1.0})
  'serpent':
   x.emit(Vfx.DROP,from+way*40,tint('venom'),10,{'speed':170,'direction':way,'spread':50.0,'gravity':Vector2(0,480),'scale':0.40})
  'drake':
   x.quad(ORB,from+way*size.y*0.30,Vector2.ONE*120,hit,'fire')
   beam(CONE,from+way*size.y*0.25,to+way*30,190,0.52,'fire',{'delay':hit*0.72})
  'dragon','wyrm':
   # A head of flame or frost rises behind the dragon and breathes over the victim.
   var width=430.0 if id=='dragon' else 400.0
   spirit(id,from,size.y*2.3,hit+0.75,tone,{'grow':0.18})
   x.quad(ORB,from+way*size.y*0.35,Vector2.ONE*190,hit,tone)
   beam(CONE,from+way*size.y*0.20,to+way*size.y*0.55,width,0.85,tone,{'delay':hit*0.72})
   x.emit(Vfx.EMBER if id=='dragon' else Vfx.SHARD,from+way*50,tint(tone),30,{'speed':900,'direction':way,'spread':22.0,'gravity':Vector2.ZERO,'life':0.55,'scale':0.6,'delay':hit*0.75})
  'frostling':
   x.quad(ORB,from-Vector2(0,60),Vector2.ONE*120,hit*0.7,'ice')
   for i in [-1,0,1]:x.comet('ice',action,from+Vector2(i*46,-60),to+Vector2(i*12,0),110,{'arc':20.0,'begin':0.12+0.03*absf(i)})
  'necro':
   x.quad(Vfx.CIRCLE,from,Vector2.ONE*230,hit+0.2,'dark')
   x.quad(SKULL,from,Vector2.ONE*170,hit+0.10,'dark',{'from':from-Vector2(0,40),'to':to,'arc':70.0,'grow':0.6})
  'apprentice':
   x.quad(Vfx.CIRCLE,from,Vector2.ONE*200,hit+0.15,'arcane')
   x.comet('arcane',action,from,to,130,{'arc':60.0,'begin':0.12})
   x.emit(Vfx.RUNE,from,tint('arcane'),8,{'speed':140,'gravity':Vector2(0,-160),'scale':0.45})
  'archmage':
   # Three stars converge from the sky.
   x.quad(Vfx.CIRCLE,to-Vector2(0,210),Vector2(330,130),hit+0.35,'star')
   for i in [-1,0,1]:x.comet('star',action,to+Vector2(i*150,-330-absf(i)*50),to+Vector2(i*10,0),130,{'arc':0.0,'begin':0.08+0.04*(i+1)})
  'familiar':
   x.quad(TORNADO,from,Vector2(150,210),hit,'arcane')
  'token_skeleton':x.emit(Vfx.BONE,from,Color('f1e7cf'),5,{'speed':130,'scale':0.32})
  'saboteur':
   # A bomb with a lit fuse is thrown ahead of the goblin.
   x.quad(ORB,from,Vector2.ONE*90,hit+0.04,'lightning',{'from':from,'to':to,'arc':190.0})
   x.emit(Vfx.PLATE,from,tint('gold'),6,{'speed':210,'gravity':Vector2(0,700),'scale':0.30})
  'sentinel':
   # The shield goes in front and pushes a wave.
   x.quad(Vfx.SHIELD,from,Vector2.ONE*230,hit+0.10,'ice',{'from':from+way*40,'to':to-way*40})
   x.quad(SPLASH,from.lerp(to,0.55),Vector2(260,170),0.60,'ice',{'delay':hit*0.55,'ground':true})
  'warlord':
   # The axe turns over the head before the fall.
   x.quad(AXE,from-Vector2(0,90),Vector2.ONE*250,hit+0.05,'steel',{'from':from-Vector2(0,60),'to':to-Vector2(0,130),'rotation':0.5})
   x.emit(Vfx.SMOKE,from,Color(0.50,0.16,0.10,0.55),6,{'speed':150,'scale':1.4,'gravity':Vector2(0,-60)})

# Contact. main is false for victims reached by the ability instead of the blow.
func strike(action: Dictionary,at: Vector2,amount: int) -> void:
 var id: String=action.id
 var way: Vector2=(action.destination-action.origin).normalized()
 var level=Vfx.tier(amount)
 var tone: String=sheet(id).tone
 var power=0.85+0.18*level
 var turn=way.angle()+PI/2
 var size=unit_size()
 accent('strike',id,at,way)
 match id:
  'wolf','token_wolf':
   x.quad(JAWS,at,Vector2.ONE*270*power,0.46,'bite' if id=='wolf' else 'spirit')
   x.quad(Vfx.CLAWS,at,Vector2.ONE*250*power,0.50,'bite' if id=='wolf' else 'spirit',{'delay':0.10,'rotation':0.25})
   x.emit(Vfx.DROP,at,Color('d0162c') if id=='wolf' else tint('spirit'),9,{'speed':300,'gravity':Vector2(0,760),'scale':0.30})
  'panther':
   x.quad(Vfx.CLAWS,at,Vector2.ONE*300*power,0.50,'dark')
   x.quad(Vfx.CLAWS,at,Vector2.ONE*300*power,0.50,'dark',{'delay':0.07,'rotation':PI/2})
   x.emit(Vfx.SMOKE,at,Color(0.22,0.06,0.36,0.7),9,{'speed':190,'scale':1.7,'gravity':Vector2(0,-40)})
  'serpent':
   x.quad(JAWS,at,Vector2.ONE*280*power,0.44,'venom')
   x.quad(SPLASH,at,Vector2.ONE*320*power,0.85,'venom',{'delay':0.08})
   x.emit(Vfx.DROP,at,tint('venom'),18,{'speed':360,'gravity':Vector2(0,820),'scale':0.42,'life':0.8})
   x.emit(Vfx.SKULL,at,tint('venom',0),4,{'speed':90,'gravity':Vector2(0,-190),'scale':0.55,'life':1.0,'delay':0.12})
  'knight':
   x.quad(Vfx.RAYS,at,Vector2.ONE*360*power,0.60,'gold')
   x.quad(Vfx.CRACKS,at,Vector2.ONE*280,1.3,'gold',{'ground':true})
   x.emit(Vfx.STREAK,at,tint('gold',0),20,{'speed':620,'life':0.40,'scale':0.75})
  'demon':
   for i in [-1,0,1]:x.quad(FLAMES,at+Vector2(i*85,-50),Vector2(160,300-absf(i)*70),0.80,'fire',{'delay':0.05+0.06*absf(i)})
   x.quad(Vfx.FIRE,at,Vector2.ONE*420,0.85,'fire')
   x.quad(Vfx.CRACKS,at,Vector2.ONE*460,2.0,'fire',{'ground':true})
   x.emit(Vfx.SKULL,at,tint('fire'),5,{'speed':210,'gravity':Vector2(0,-260),'scale':0.65,'life':1.0})
  'golem','stoneguard':
   var big=id=='golem'
   x.quad(Vfx.DUST,at+Vector2(0,30),Vector2(520,330) if big else Vector2(320,210),0.80,'earth')
   x.quad(Vfx.CRACKS,at,Vector2.ONE*(520 if big else 300),2.0,'earth',{'ground':true})
   x.quad(Vfx.RING,at,Vector2(620,380) if big else Vector2(330,210),0.48,'earth')
   x.quad(SPIKES,at+Vector2(0,20),Vector2(300,150) if big else Vector2(190,95),0.80,'earth',{'delay':0.03})
   x.emit(Vfx.ROCK,at,Color(0.80,0.69,0.55),26 if big else 14,{'speed':620 if big else 400,'direction':Vector2.UP,'spread':80.0,'gravity':Vector2(0,1200),'scale':0.62,'life':0.85})
   if not big:x.emit(Vfx.LEAF,at,tint('nature'),10,{'speed':240,'gravity':Vector2(0,180),'scale':0.4})
  'firelord':
   # The floor erupts below the victim.
   x.quad(FLAMES,at-Vector2(0,90),Vector2(300,440),0.90,'fire')
   x.quad(Vfx.FIRE,at,Vector2.ONE*330,0.7,'fire')
   x.emit(Vfx.EMBER,at,tint('fire'),30,{'speed':620,'direction':Vector2.UP,'spread':32.0,'gravity':Vector2(0,620),'scale':0.65,'life':0.9})
  'ember_spark','drake','dragon':
   x.quad(Vfx.FIRE,at,Vector2.ONE*(150+70*level),0.45+0.1*level,'amber' if id=='dragon' else 'fire')
   x.emit(Vfx.EMBER,at,tint('fire'),10+6*level,{'speed':300,'gravity':Vector2(0,-160),'scale':0.5,'life':0.8})
   if id!='ember_spark':x.quad(FLAMES,at-Vector2(0,30),Vector2(230,230) if id=='drake' else Vector2(380,320),0.95,tone,{'delay':0.06})
   if id=='dragon':x.quad(Vfx.CRACKS,at,Vector2.ONE*430,2.0,'fire',{'ground':true})
  'wyrm','frostling':
   x.quad(SPIKES,at-Vector2(0,20),Vector2(330,300) if id=='wyrm' else Vector2(210,220),1.05,'ice')
   x.quad(Vfx.ICE,at,Vector2.ONE*(380 if id=='wyrm' else 250),0.75,'ice')
   x.emit(Vfx.SHARD,at,tint('ice'),24 if id=='wyrm' else 14,{'speed':460,'gravity':Vector2(0,700),'scale':0.60})
  'treant':
   x.quad(ROOTS,at-Vector2(0,60),Vector2(320,370),1.15,'nature')
   x.quad(Vfx.DUST,at+Vector2(0,60),Vector2(330,170),0.65,'earth')
   x.emit(Vfx.LEAF,at,tint('nature'),18,{'speed':300,'gravity':Vector2(0,220),'scale':0.45,'life':1.0})
  'dryad':
   x.quad(Vfx.SLASH,at,Vector2.ONE*250,0.40,'nature',{'rotation':turn-0.7})
   x.quad(Vfx.BLOOM,at,Vector2.ONE*230,0.75,'blossom')
   x.emit(Vfx.LEAF,at,tint('blossom'),14,{'speed':240,'gravity':Vector2(0,150),'scale':0.38,'life':1.0})
  'gryphon':
   x.quad(Vfx.CLAWS,at,Vector2.ONE*280*power,0.45,'steel',{'rotation':turn})
   x.quad(Vfx.BOLT,at-Vector2(0,250),Vector2(230,540),0.44,'lightning')
   x.quad(Vfx.ARCANE,at,Vector2.ONE*300,0.55,'lightning')
   x.emit(Vfx.FEATHER,at,Color('ffe3ac'),12,{'speed':280,'gravity':Vector2(0,140),'scale':0.5,'life':1.1})
  'phoenix':
   x.quad(Vfx.FIRE,at,Vector2.ONE*390,0.70,'holyfire')
   x.quad(WINGS,at,Vector2(430,300),0.65,'holyfire')
   x.emit(Vfx.FEATHER,at,Color('ffcf7d'),18,{'speed':320,'gravity':Vector2(0,70),'scale':0.5,'life':1.1})
  'beetle':
   # The horn throws the victim up in a fan of sparks.
   x.quad(Vfx.SLASH,at,Vector2.ONE*310,0.40,'gold',{'rotation':turn})
   x.quad(Vfx.FLARE,at,Vector2.ONE*330,0.28,'gold')
   x.emit(Vfx.STREAK,at,tint('gold',0),24,{'speed':760,'direction':way,'spread':42.0,'gravity':Vector2(0,500),'life':0.45,'scale':0.8})
   x.emit(Vfx.PLATE,at,tint('gold'),6,{'speed':330,'gravity':Vector2(0,900),'scale':0.36})
  'necro':
   x.quad(Vfx.VORTEX,at,Vector2.ONE*330,0.75,'dark')
   x.emit(Vfx.SKULL,at,tint('dark',0),7,{'speed':170,'gravity':Vector2(0,-240),'scale':0.6,'life':1.0})
   beam(TETHER,at,action.origin,80,0.6,'dark',{'delay':0.05})
  'apprentice','archmage':
   var star=id=='archmage'
   for i in range(3 if star else 1):x.quad(Vfx.ARCANE,at+Vector2((i-1)*46 if star else 0,-absf(i-1)*20 if star else 0),Vector2.ONE*(260 if star else 240),0.55,tone,{'delay':0.07*i})
   x.emit(Vfx.RUNE,at,tint(tone),12 if star else 8,{'speed':260,'gravity':Vector2(0,-80),'scale':0.5,'life':0.9})
   if star:x.quad(PILLAR,at-Vector2(0,190),Vector2(170,560),0.60,'star')
  'familiar':
   # Two blades of wind, one after the other.
   x.quad(Vfx.SLASH,at,Vector2.ONE*280,0.36,'arcane',{'rotation':-0.8})
   x.quad(Vfx.SLASH,at,Vector2.ONE*280,0.36,'arcane',{'rotation':0.8+PI,'delay':0.10})
   x.emit(Vfx.STAR,at,tint('arcane'),10,{'speed':260,'gravity':Vector2.ZERO,'scale':0.4})
  'token_skeleton':
   x.quad(Vfx.SLASH,at,Vector2.ONE*230,0.36,'steel',{'rotation':turn-0.6})
   x.emit(Vfx.BONE,at,Color('f1e7cf'),7,{'speed':260,'gravity':Vector2(0,800),'scale':0.36})
  'saboteur':
   x.quad(Vfx.FIRE,at,Vector2.ONE*230*power,0.42,'lightning')
   x.quad(Vfx.BOLT,at-Vector2(60,70),Vector2(120,260),0.34,'lightning',{'rotation':-0.9})
   x.quad(Vfx.BOLT,at-Vector2(-60,70),Vector2(120,260),0.34,'lightning',{'rotation':0.9,'delay':0.05})
   x.emit(Vfx.PLATE,at,tint('gold'),12,{'speed':420,'gravity':Vector2(0,900),'scale':0.34})
  'sentinel':
   x.quad(Vfx.SHIELD,at-way*size.y*0.25,Vector2.ONE*300*power,0.45,'gold')
   x.quad(SPLASH,at,Vector2.ONE*340*power,0.80,'ice',{'delay':0.05})
   x.emit(Vfx.DROP,at,tint('ice'),20,{'speed':420,'direction':way,'spread':60.0,'gravity':Vector2(0,820),'scale':0.42})
  'warlord':
   x.quad(AXE,at-Vector2(0,50),Vector2.ONE*360*power,0.55,'steel',{'rotation':0.35})
   x.quad(Vfx.SLASH,at,Vector2.ONE*360*power,0.42,'bite',{'rotation':turn-0.5})
   x.quad(Vfx.CRACKS,at,Vector2.ONE*340,1.6,'earth',{'ground':true})
   x.emit(Vfx.DROP,at,Color('d0162c'),12,{'speed':380,'gravity':Vector2(0,820),'scale':0.34})
  _:
   x.quad(Vfx.DUST,at,Vector2.ONE*220,0.55,'earth')
   x.emit(Vfx.ROCK,at,Color(0.80,0.69,0.55),9,{'speed':300,'gravity':Vector2(0,900),'scale':0.4})
 if level>=2:x.quad(Vfx.RING,at,Vector2.ONE*(230+80*level),0.32+0.06*level,tone)
 # The pressure of the blow leaves through the back of the victim.
 if not v.stage.strained():x.quad(SHOCK,at+way*30,Vector2.ONE*(230+75*level),0.30+0.05*level,tone,{'rotation':way.angle(),'mode':index_of(id)})
 if id=='panther' and not str(action.get('defender','')).is_empty():
  # The answer of the prey only cuts smoke.
  x.quad(Vfx.SLASH,at-way*size.y*0.5,Vector2.ONE*190,0.34,'steel',{'rotation':turn+0.6,'delay':0.12,'opacity':0.45})
  spirit(id,at+way*size.y*0.35,size.y*1.1,0.42,'dark',{'from':at+way*size.y*0.35,'to':at+way*size.y*0.35+Vector2(90,-30),'delay':0.10})
 x.shake(level)
 if level>=3:x.flash(tint(tone).lerp(Color.WHITE,0.35),0.18 if level==3 else 0.34)

# ------------------------------------------------------------------ defence
# Rises before the blow, on the side it comes from.
# The part of a moment that belongs to one card alone.
func accent(moment: String,id: String,at: Vector2,way=Vector2.UP) -> void:
 cook(Recipes.ACCENT[moment].get(id,[]),id,at,way)

func brace(id: String,rect: Rect2,way: Vector2,delay: float,shielded=false) -> void:
 if shielded and Recipes.DOME_DRAWING.has(id):dome(rect.get_center(),rect.size.y*1.75,0.55,id,0,way,delay*0.4)
 cook(Recipes.GUARD.get(id,[]),id,rect.get_center()-way*rect.size.y*0.36,way,delay)

# Plays a recipe of tavern_recipes.gd around a point.
func cook(recipe: Array,id: String,at: Vector2,way: Vector2,delay=0.0,longer=0.0) -> void:
 var unit=clampf(unit_size().y,130.0,190.0)
 var own: String=sheet(id).tone
 for step in recipe:
  if step[0] is String:
   var how: Dictionary=step[5]
   var options={'speed':float(step[3]),'gravity':Vector2(0,how.get('fall',380.0)),'scale':how.get('size',0.44),'life':how.get('life',0.75),'delay':delay}
   match how.get('to',''):
    'up':options.merge({'direction':Vector2.UP,'spread':58.0})
    'way':options.merge({'direction':way,'spread':44.0})
    'back':options.merge({'direction':-way,'spread':50.0})
    'in':options.merge({'speed':-float(step[3]),'gravity':Vector2.ZERO,'radius':105.0,'life':0.42},true)
   var color=tint(step[4])
   if step[1]==Vfx.SMOKE:color=Color(tint(step[4],2),0.65)
   x.emit(step[1],at,color,step[2],options)
   continue
  var set_: Dictionary=step[6]
  var offset=Vector2(step[1],step[2])*unit
  var turn=float(set_.get('turn',0.0))
  if set_.get('way',false):
   offset=way*step[1]*unit+way.orthogonal()*step[2]*unit
   turn+=way.angle()
  var record={'rotation':turn,'delay':delay+float(set_.get('delay',0.0)),'ground':set_.get('ground',false)}
  if set_.has('rise'):record.merge({'from':at+offset,'to':at+offset-Vector2(0,unit*set_.rise)})
  if set_.get('art',false):record.card=id
  if set_.has('mode'):record.mode=set_.mode
  if step[0]==SHOCK or step[0]==CLASH:record.mode=index_of(id)
  x.quad(step[0],at+offset,Vector2(step[3],step[4])*unit,step[5]+longer,set_.get('tone',own),record)

func index_of(id: String) -> int:
 return maxi(0,BOOK.keys().find(id))

# state 0 assembles, 1 holds a blow, 2 shatters. way is the direction of the blow.
# The plates are drawn after the creature; the hero has its own hexagons.
func dome(at: Vector2,size: float,seconds: float,id: String,state: int,way=Vector2.RIGHT,delay=0.0) -> void:
 x.quad(DOME,at,Vector2.ONE*size,seconds,Recipes.DOME_TONE.get(id,'gold'),{'mode':state+10*int(Recipes.DOME_DRAWING.get(id,0)),'rotation':way.angle() if state>0 else 0.0,'delay':delay})

# The armour of the hero looks like what gave it.
func arm_hero(id: String,at: Vector2) -> void:
 var look: Array=Recipes.ARMOR.get(id,Recipes.ARMOR.power)
 x.quad(DOME,at,Vector2.ONE*270,0.90,look[1],{'mode':10*int(look[0])})
 x.emit(look[2],at,tint(look[1],0),10,{'speed':180,'gravity':Vector2(0,look[3]),'scale':0.40,'radius':40.0})

func raise_dome(id: String,at: Vector2,delay=0.0) -> void:
 dome(at,unit_size().y*1.9,0.95,id,0,Vector2.RIGHT,delay)
 x.emit(Recipes.DOME_PIECES.get(id,Vfx.STAR),at,tint(Recipes.DOME_TONE.get(id,'gold'),0),9,{'speed':-170,'gravity':Vector2.ZERO,'radius':95.0,'scale':0.38,'life':0.5,'delay':delay})

func shatter(id: String,at: Vector2,way: Vector2) -> void:
 # A shield received from the knight breaks as the knight's own.
 var maker=id if Recipes.DOME_DRAWING.has(id) else 'knight'
 var tone: String=Recipes.DOME_TONE[maker]
 var out=way if way!=Vector2.ZERO else Vector2.UP
 dome(at,unit_size().y*2.0,0.75,maker,2,out)
 x.quad(Vfx.FLARE,at-out*unit_size().y*0.4,Vector2.ONE*230,0.24,tone)
 x.emit(Recipes.DOME_PIECES[maker],at,tint(tone).lerp(Color.WHITE,0.35),16,{'speed':520,'direction':out,'spread':65.0,'gravity':Vector2(0,760),'scale':0.50,'life':0.80,'radius':44.0})
 x.emit(Vfx.SHARD,at,tint(tone,0),10,{'speed':430,'gravity':Vector2(0,620),'scale':0.46,'life':0.60,'radius':44.0})
 x.shake(2)

# Armour of the hero: it is raised before the blow and rings on the contact.
func guard_hero(at: Vector2,way: Vector2,delay: float) -> void:
 dome(at,310,0.55,'hero',0,way,delay*0.5)
 x.emit(Vfx.PLATE,at,tint('gold'),8,{'speed':-230,'gravity':Vector2.ZERO,'radius':120.0,'scale':0.40,'life':0.30,'delay':delay*0.5})

func deflect(at: Vector2,way: Vector2,broken: bool) -> void:
 var out=way if way!=Vector2.ZERO else Vector2.UP
 dome(at,330,0.70 if broken else 0.60,'hero',2 if broken else 1,out)
 # What armour stops flies back towards the attacker.
 x.emit(Vfx.STREAK,at-out*70,tint('gold',0),16,{'speed':620,'direction':-out,'spread':50.0,'gravity':Vector2(0,420),'life':0.40,'scale':0.75})
 if broken:x.emit(Vfx.PLATE,at,tint('gold'),12,{'speed':430,'direction':out,'spread':80.0,'gravity':Vector2(0,900),'scale':0.42,'life':0.85})
 x.shake(1)

# Elements: an advantage burns through, a resistance is seen holding.
func affinity(event: Dictionary,at: Vector2,victim: String,way: Vector2) -> void:
 if int(event.modifier)<0:
  # The body holds with its own defence.
  cook(Recipes.GUARD.get(victim,[]),victim,at,way if way!=Vector2.ZERO else Vector2.DOWN)
  return
 var tone: String={'fire':'fire','water':'ice','earth':'earth','wind':'lightning','nature':'nature'}.get(event.element,'gold')
 x.quad(Vfx.RAYS,at,Vector2.ONE*330,0.50,tone)
 x.emit(Vfx.STREAK,at+Vector2(0,40),tint(tone,0),12,{'speed':560,'direction':Vector2.UP,'spread':26.0,'gravity':Vector2.ZERO,'scale':0.70,'life':0.42,'radius':40.0})

# Both creatures hit: the weapons meet between the two bodies. Each attacker has its own star.
func clash(id: String,at: Vector2,amount: int) -> void:
 x.quad(CLASH,at,Vector2.ONE*(260+16*mini(amount,9)),0.42,sheet(id).tone,{'mode':index_of(id)})
 x.emit(Vfx.STREAK,at,Color('fff0c0'),14,{'speed':640,'gravity':Vector2(0,700),'life':0.42,'scale':0.62})

# The blow that kills: the attacker's own finish, and the victim leaving as light.
func finish(action: Dictionary,victim: String,at: Vector2) -> void:
 var way: Vector2=(action.destination-action.origin).normalized()
 cook(Recipes.FINISH.get(action.id,[]),action.id,at,way)
 if not v.stage.strained():
  var size=unit_size()
  spirit(victim,at,size.y*1.05,0.90,sheet(victim).tone,{'from':at,'to':at-Vector2(0,size.y*0.75)+way*24,'delay':0.12,'opacity':0.75})
 x.shake(3 if int(v.game.cards[victim].cost)>=5 else 2)

# What flies off the body when it is hit.
func hurt(id: String,at: Vector2,amount: int) -> void:
 var n=5+mini(amount,9)
 match sheet(id).guard:
  'stone':x.emit(Vfx.ROCK,at,Color(0.72,0.66,0.58),n,{'speed':380,'gravity':Vector2(0,1000),'scale':0.45})
  'wood':x.emit(Vfx.LEAF,at,tint('nature'),n+3,{'speed':260,'gravity':Vector2(0,260),'scale':0.42})
  'ice':x.emit(Vfx.SHARD,at,tint('ice'),n+2,{'speed':380,'gravity':Vector2(0,800),'scale':0.52})
  'metal','scale':x.emit(Vfx.PLATE,at,tint('gold'),n,{'speed':340,'gravity':Vector2(0,950),'scale':0.36})
  'ward':x.emit(Vfx.RUNE,at,tint('arcane'),n,{'speed':220,'gravity':Vector2(0,-90),'scale':0.42})
  'fire':x.emit(Vfx.EMBER,at,tint('fire'),n+4,{'speed':300,'gravity':Vector2(0,-140),'scale':0.5})
  'shadow':x.emit(Vfx.SMOKE,at,Color(0.22,0.06,0.36,0.65),n,{'speed':170,'gravity':Vector2(0,-50),'scale':1.4})
  'feather':x.emit(Vfx.FEATHER,at,Color('ffdca0'),n+2,{'speed':260,'gravity':Vector2(0,150),'scale':0.46,'life':1.0})
  'venom':x.emit(Vfx.DROP,at,tint('venom'),n+2,{'speed':310,'gravity':Vector2(0,850),'scale':0.38})
  'bone':x.emit(Vfx.BONE,at,Color('f1e7cf'),n,{'speed':280,'gravity':Vector2(0,850),'scale':0.36})
  'beast':x.emit(Vfx.DROP,at,Color('c9182c'),n,{'speed':300,'gravity':Vector2(0,800),'scale':0.26})
  _:x.emit(Vfx.STAR,at,tint('spirit'),n,{'speed':240,'gravity':Vector2.ZERO,'scale':0.40})

# The defender strikes back with its own weapon.
func counter(id: String,at: Vector2,_amount: int,way: Vector2) -> void:
 cook(Recipes.COUNTER.get(id,[]),id,at,way)

# ------------------------------------------------------------------ arrival
# While the card is in the air: the place where it will land gets ready.
func herald(id: String,at: Vector2,impact: float) -> void:
 cook(Recipes.HERALD.get(id,[]),id,at,Vector2.UP,0.0,maxf(0.0,impact-0.42))

func arrive(id: String,at: Vector2) -> void:
 var card: Dictionary=v.game.cards[id]
 var tone: String=sheet(id).tone
 var size=unit_size()
 var heavy=int(card.cost)>=5
 x.quad(Vfx.DUST,at+Vector2(0,size.y*0.35),Vector2(size.x*(3.3 if heavy else 2.2),size.y*0.75),0.60,'earth',{'opacity':0.85})
 accent('arrive',id,at)
 match id:
  'saboteur':
   # Drops from above with a bag of parts and a short circuit.
   x.quad(Vfx.ARCANE,at,Vector2.ONE*260,0.45,'lightning')
   x.emit(Vfx.PLATE,at-Vector2(0,60),tint('gold'),12,{'speed':300,'direction':Vector2.UP,'spread':70.0,'gravity':Vector2(0,900),'scale':0.36})
  'sentinel':
   # A wave breaks on the raised shield.
   x.quad(SPLASH,at+Vector2(0,30),Vector2(size.x*3.4,size.y*1.4),0.95,'ice')
   x.quad(Vfx.SHIELD,at,Vector2.ONE*size.y*1.3,0.85,'gold',{'delay':0.08})
   x.emit(Vfx.DROP,at,tint('ice'),18,{'speed':380,'direction':Vector2.UP,'spread':60.0,'gravity':Vector2(0,850),'scale':0.42})
  'warlord':
   # The axe opens the floor and the war paint burns behind it.
   x.quad(CLEAVE,at,Vector2(size.y*2.2,size.y*0.9),0.50,'bite',{'rotation':-1.1})
   x.quad(Vfx.CRACKS,at,Vector2.ONE*size.y*2.0,1.8,'earth',{'ground':true,'delay':0.10})
   x.emit(Vfx.ROCK,at,Color(0.80,0.69,0.55),16,{'speed':460,'direction':Vector2.UP,'spread':60.0,'gravity':Vector2(0,1100),'scale':0.50})
  'wolf','token_wolf':
   # Howl: rings leave the raised muzzle.
   spirit(id,at-Vector2(0,40),size.y*1.55,0.95,'spirit',{'grow':0.25})
   for i in range(3):x.quad(Vfx.RING,at-Vector2(0,60),Vector2.ONE*(260+90*i),0.55,'spirit' if id=='token_wolf' else 'nature',{'delay':0.13*i})
  'panther':
   x.quad(Vfx.FLARE,at-Vector2(0,30),Vector2.ONE*260,0.45,'dark')
   x.emit(Vfx.SMOKE,at,Color(0.20,0.06,0.33,0.75),14,{'speed':210,'scale':2.0,'gravity':Vector2(0,-60),'life':0.95})
  'ember_spark':
   x.quad(FLAMES,at-Vector2(0,20),Vector2(190,230),0.70,'fire')
   x.emit(Vfx.STREAK,at,tint('fire',0),16,{'speed':420,'life':0.45})
  'stoneguard':
   x.quad(SPIKES,at,Vector2(size.x*1.9,size.y*0.95),0.95,'moss')
   x.emit(Vfx.ROCK,at,Color(0.7,0.68,0.6),12,{'speed':330,'gravity':Vector2(0,1000),'scale':0.45})
   x.emit(Vfx.LEAF,at,tint('nature'),12,{'speed':230,'gravity':Vector2(0,140),'scale':0.4,'life':1.1})
  'beetle':
   x.quad(Vfx.SHIELD,at,Vector2.ONE*size.y*1.35,0.75,'gold')
   x.emit(Vfx.PLATE,at,tint('gold'),10,{'speed':300,'gravity':Vector2(0,800),'scale':0.40})
  'golem':
   x.quad(Vfx.CRACKS,at,Vector2.ONE*560,2.2,'earth',{'ground':true})
   x.quad(SPIKES,at+Vector2(0,20),Vector2(360,170),0.90,'earth')
   x.quad(Vfx.RING,at,Vector2(720,430),0.55,'earth')
   x.emit(Vfx.ROCK,at,Color(0.80,0.69,0.55),28,{'speed':680,'direction':Vector2.UP,'spread':75.0,'gravity':Vector2(0,1300),'scale':0.65,'life':0.95})
  'treant','dryad':
   x.quad(Vfx.BLOOM,at,Vector2.ONE*(420 if id=='treant' else 330),0.95,'nature' if id=='treant' else 'blossom')
   x.emit(Vfx.LEAF,at,tint('nature' if id=='treant' else 'blossom'),22,{'speed':300,'gravity':Vector2(0,110),'scale':0.45,'life':1.3})
  'knight':
   x.quad(Vfx.RAYS,at,Vector2.ONE*420,0.80,'gold')
   x.quad(Vfx.SHIELD,at,Vector2.ONE*290,0.75,'gold')
  'necro':
   x.emit(Vfx.SKULL,at,tint('dark',0),9,{'speed':190,'gravity':Vector2(0,-240),'scale':0.7,'life':1.2})
   x.emit(Vfx.BONE,at,Color('f1e7cf'),12,{'speed':380,'direction':Vector2.UP,'spread':60.0,'gravity':Vector2(0,900),'scale':0.42})
  'gryphon':
   x.quad(WINGS,at,Vector2(size.x*4.0,size.y*2.0),0.85,'steel')
   x.quad(Vfx.BOLT,at-Vector2(0,280),Vector2(250,620),0.46,'lightning')
   x.emit(Vfx.FEATHER,at,Color('ffe3ac'),20,{'speed':330,'gravity':Vector2(0,110),'scale':0.52,'life':1.4})
  'familiar':
   for i in [-1,1]:x.quad(Vfx.SLASH,at,Vector2.ONE*270,0.45,'arcane',{'rotation':i*0.9,'delay':0.08*(i+1)})
   x.emit(Vfx.STAR,at,tint('arcane'),12,{'speed':240,'gravity':Vector2(0,-40),'scale':0.42})
  'serpent':
   x.quad(SPLASH,at+Vector2(0,20),Vector2(400,300),0.95,'venom')
   x.emit(Vfx.DROP,at,tint('venom'),18,{'speed':340,'gravity':Vector2(0,800),'scale':0.42})
  'frostling','wyrm':
   x.quad(SPIKES,at,Vector2(size.x*(3.6 if id=='wyrm' else 2.2),size.y*(1.5 if id=='wyrm' else 1.1)),1.15,'ice')
   x.quad(Vfx.ICE,at,Vector2.ONE*(520 if id=='wyrm' else 310),0.85,'ice')
   x.emit(Vfx.SHARD,at,tint('ice'),18,{'speed':420,'gravity':Vector2(0,640),'scale':0.58})
  'phoenix':
   x.quad(WINGS,at-Vector2(0,20),Vector2(size.x*5.2,size.y*2.6),1.20,'holyfire')
   x.quad(FLAMES,at-Vector2(0,50),Vector2(320,360),1.0,'holyfire')
   x.emit(Vfx.FEATHER,at,Color('ffcf7d'),28,{'speed':380,'gravity':Vector2(0,60),'scale':0.55,'life':1.5})
  'demon':
   x.quad(Vfx.FIRE,at,Vector2.ONE*520,0.95,'fire')
   x.quad(Vfx.CRACKS,at,Vector2.ONE*600,2.4,'fire',{'ground':true})
   x.emit(Vfx.EMBER,at,tint('fire'),34,{'speed':560,'gravity':Vector2(0,-160),'scale':0.65,'life':1.1})
  'firelord','drake','dragon':
   x.quad(Vfx.FIRE,at,Vector2.ONE*(280 if id=='drake' else 420),0.75,tone)
   if id!='firelord':x.quad(WINGS,at,Vector2(size.x*(3.4 if id=='drake' else 5.4),size.y*(1.6 if id=='drake' else 2.5)),0.95,tone)
   x.emit(Vfx.EMBER,at,tint('fire'),20,{'speed':380,'gravity':Vector2(0,-120),'scale':0.55})
  'apprentice','archmage':
   x.quad(Vfx.ARCANE,at,Vector2.ONE*(270 if id=='apprentice' else 440),0.80,tone)
   x.emit(Vfx.RUNE,at,tint(tone),12 if id=='apprentice' else 20,{'speed':230,'gravity':Vector2(0,-110),'scale':0.52,'life':1.1})
   if id=='archmage':x.quad(PILLAR,at-Vector2(0,250),Vector2(260,800),0.95,'star')
  'token_skeleton':x.emit(Vfx.BONE,at+Vector2(0,40),Color('f1e7cf'),9,{'speed':330,'direction':Vector2.UP,'spread':50.0,'gravity':Vector2(0,900),'scale':0.38})
  _:x.quad(Vfx.RING,at,Vector2.ONE*250,0.42,tone)
 if 'shield' in card.keywords:raise_dome(id,at,0.22)
 x.shake(4 if card.get('legendary',false) else 3 if id=='golem' else 2 if heavy else 1)
 if card.get('legendary',false):x.flash(tint(tone).lerp(Color.WHITE,0.4),0.38)

# ------------------------------------------------------------------ abilities
# One call when the ability is announced: the gesture that explains it.
func ability(id: String,at: Vector2,side: int) -> void:
 var foes=row_center(1-side)
 var hero=x.hero_at(side)
 accent('ability',id,at)
 match id:
  'saboteur':
   x.quad(TORNADO,at,Vector2(130,200),0.50,'lightning')
   x.quad(Vfx.BOLT,at-Vector2(0,120),Vector2(150,300),0.40,'lightning')
   x.emit(Vfx.PLATE,at,tint('gold'),8,{'speed':260,'gravity':Vector2(0,700),'scale':0.32})
  'sentinel':
   # One shield for each creature of the row, side by side.
   for unit in v.unit_views.values():
    if unit.side==side:x.quad(Vfx.SHIELD,unit.rect.get_center(),Vector2.ONE*unit_size().y*1.15,0.80,'ice',{'delay':0.05})
   x.quad(SHOCK,at,Vector2.ONE*330,0.50,'ice',{'rotation':-PI/2 if side==0 else PI/2,'mode':index_of(id)})
   beam(TETHER,at,hero,100,0.70,'ice',{'delay':0.10})
  'warlord':
   # The cry leaves in three rings of dust and red light.
   for i in range(3):x.quad(Vfx.RING,at-Vector2(0,30),Vector2.ONE*(260+150*i),0.45+0.08*i,'bite',{'delay':0.08*i})
   x.quad(CONE,at-Vector2(0,120),Vector2(280,230),0.55,'bite',{'rotation':-PI/2})
   x.quad(Vfx.DUST,at+Vector2(0,60),Vector2(520,210),0.70,'earth')
   x.shake(2)
  'ember_spark':x.quad(Vfx.FIRE,at,Vector2.ONE*300,0.60,'fire')
  'stoneguard':
   # The shell breaks and its pieces become the hero's armour.
   x.emit(Vfx.PLATE,at,Color(0.72,0.74,0.62),10,{'speed':300,'gravity':Vector2(0,500),'scale':0.42})
   beam(TETHER,at,hero,90,0.70,'moss',{'delay':0.08})
  'wolf':
   x.quad(FLAMES,at-Vector2(0,30),Vector2(220,260),0.85,'bite')
   spirit(id,at,unit_size().y*1.7,0.85,'bite',{'grow':0.35})
  'drake':x.quad(ORB,at-Vector2(0,30),Vector2.ONE*130,0.25,'fire')
  'dryad':
   beam(TETHER,at,hero,110,0.85,'nature')
   x.quad(Vfx.BLOOM,hero,Vector2.ONE*300,0.95,'blossom',{'delay':0.20})
  'panther':spirit(id,at,unit_size().y*1.5,0.55,'dark',{'grow':0.3})
  'beetle':
   # Rage: the red core shows through the broken shell.
   x.quad(FLAMES,at-Vector2(0,40),Vector2(230,280),1.0,'bite')
   x.quad(Vfx.RING,at,Vector2.ONE*340,0.45,'bite')
   x.quad(SHOCK,at,Vector2.ONE*330,0.45,'bite',{'rotation':-PI/2 if side==0 else PI/2})
   x.emit(Vfx.PLATE,at,tint('gold'),12,{'speed':380,'gravity':Vector2(0,800),'scale':0.42})
  'firelord':
   # Fire runs up through the cracks of the rival's table, further the more it is broken.
   var broken=clampf(v.game.rules.lost_life(1-side)/25.0,0.0,1.0)
   x.quad(Vfx.CRACKS,hero_of(1-side),Vector2(v.layout.w*(0.45+0.5*broken),260),1.7,'fire',{'ground':true})
   for i in range(2+int(broken*5)):
    var across=(i-(1+int(broken*5))/2.0)*v.layout.w*0.13
    x.quad(FLAMES,hero_of(1-side)+Vector2(across,-30-14*(i%2)),Vector2(88,190+50*(i%3)),0.70,'fire',{'delay':0.10+0.05*i})
   x.emit(Vfx.EMBER,hero_of(1-side),tint('fire'),14+int(broken*18),{'speed':330,'direction':Vector2.UP,'spread':34.0,'gravity':Vector2(0,260),'scale':0.5,'life':1.0,'radius':120.0})
  'demon':
   # A tide of fire runs along the whole enemy row.
   for i in range(5):
    x.quad(FLAMES,Vector2(v.layout.slots[1-side][i].get_center().x,foes.y-40),Vector2(230,380),0.95,'fire',{'delay':0.055*i})
  'frostling':
   # A crust of ice rises along the edge of the table and takes part of the blow.
   var edge=hero+Vector2(0,-1 if side==0 else 1)*52
   for i in range(5):x.quad(SPIKES,edge+Vector2((i-2)*v.layout.w*0.115,0),Vector2(120,96-absf(i-2)*14),0.95,'ice',{'delay':0.03*absf(i-2)})
   beam(TETHER,at,hero,60,0.55,'ice')
   x.emit(Vfx.SHARD,edge,tint('ice'),12,{'speed':300,'direction':Vector2(0,-1 if side==0 else 1),'spread':60.0,'gravity':Vector2(0,500),'scale':0.42})
  'wyrm':pass # The frozen victims draw the ice prisons.
  'treant':
   # The roots drink and the bark closes again.
   x.quad(ROOTS,at+Vector2(0,unit_size().y*0.20),Vector2(unit_size().x*2.1,unit_size().y*0.95),1.05,'heal')
   dome(at,unit_size().y*1.7,0.80,'treant',0)
   x.quad(Vfx.BLOOM,at,Vector2.ONE*300,0.95,'nature')
   x.emit(Vfx.CROSS,at,tint('heal'),9,{'speed':110,'gravity':Vector2(0,-240),'scale':0.42,'life':1.0,'radius':44.0})
  'knight':x.quad(Vfx.RAYS,at,Vector2.ONE*330,0.65,'gold')
  'necro':
   # The grave opens and the bones climb out of it.
   x.quad(Vfx.CIRCLE,at,Vector2.ONE*340,1.0,'dark',{'ground':true})
   x.quad(Vfx.VORTEX,at,Vector2.ONE*300,0.75,'dark')
   x.emit(Vfx.BONE,at+Vector2(0,40),Color('f1e7cf'),16,{'speed':430,'direction':Vector2.UP,'spread':50.0,'gravity':Vector2(0,900),'scale':0.45,'delay':0.12})
   x.emit(Vfx.SKULL,at,tint('dark',0),10,{'speed':210,'gravity':Vector2(0,-260),'scale':0.7,'life':1.2})
  'serpent':
   # The venom rises from the fangs as a toxic cloud.
   spirit(id,at,unit_size().y*1.6,0.80,'venom',{'grow':0.3})
   x.quad(Vfx.RING,at,Vector2.ONE*300,0.50,'venom')
   x.emit(Vfx.DROP,at,tint('venom'),14,{'speed':260,'gravity':Vector2(0,-200),'scale':0.42,'life':0.9})
  'familiar':
   # The second gust of the twin winds.
   for i in [-1,1]:x.quad(TORNADO,at+Vector2(i*52,-20),Vector2(130,230),0.70,'arcane',{'delay':0.06*(i+1)})
   x.emit(Vfx.STAR,at,tint('arcane'),12,{'speed':280,'gravity':Vector2(0,-60),'scale':0.42})
  'apprentice':
   # Runes light up around the apprentice and feed the spell.
   x.quad(Vfx.CIRCLE,at,Vector2.ONE*300,0.85,'arcane')
   x.emit(Vfx.RUNE,at,tint('arcane'),12,{'speed':220,'gravity':Vector2(0,-170),'scale':0.52,'life':1.0})
  'gryphon':x.quad(Vfx.DUST,foes-Vector2(0,170),Vector2(v.layout.w*0.9,210),0.85,'dark')
  'golem':pass # Stars and shock wave come with the stun.
  'dragon':
   var far=x.hero_at(1-side)
   var way=(far-at).normalized()
   spirit(id,at,unit_size().y*2.6,1.15,'amber',{'grow':0.2})
   beam(CONE,at+way*40,far+way*80,v.layout.w*1.05,1.10,'amber')
   x.flash(tint('amber'),0.30)
   x.shake(4)
  'archmage':
   var bar: Rect2=v.energy_bar()
   if side==0:beam(TETHER,at,bar.get_center(),70,0.70,'star')
   x.quad(Vfx.ARCANE,at,Vector2.ONE*230,0.55,'star')
  'phoenix':
   x.quad(PILLAR,at-Vector2(0,230),Vector2(260,760),1.1,'holyfire')
   x.quad(WINGS,at,Vector2(560,380),1.1,'holyfire',{'delay':0.10})
   x.emit(Vfx.FEATHER,at,Color('ffcf7d'),22,{'speed':310,'gravity':Vector2(0,-60),'scale':0.55,'life':1.4})

func hero_of(side: int) -> Vector2:
 return x.hero_at(side)

# An effect that an ability caused on somebody.
func size_of_row() -> float:
 return unit_size().x*1.5

func reach(id: String,kind: String,from: Vector2,to: Vector2,amount: int,index: int) -> bool:
 var delay=0.05*index
 match [id,kind]:
  ['saboteur','sap']:
   # The energy leaves the rival in a loose current.
   var source: Vector2=v.energy_bar().get_center() if to.y>from.y else to
   beam(Vfx.BOLT,from,source,120,0.42,'lightning')
   x.quad(Vfx.ARCANE,source,Vector2.ONE*230,0.50,'lightning',{'delay':0.10})
   x.emit(Vfx.STREAK,source,tint('lightning',0),14,{'speed':420,'gravity':Vector2(0,300),'life':0.45,'scale':0.6})
  ['warlord','buff']:
   beam(Vfx.SLASH,from,to,150,0.36,'bite',{'delay':delay})
   x.quad(FLAMES,to-Vector2(0,20),Vector2(size_of_row(),190),0.70,'bite',{'delay':0.08+delay})
   x.emit(Vfx.EMBER,to,tint('bite'),8,{'speed':210,'gravity':Vector2(0,-260),'scale':0.45})
  ['drake','damage'],['ember_spark','damage']:
   beam(CONE if id=='drake' else TETHER,from,to,170 if id=='drake' else 90,0.45,'fire')
   x.quad(Vfx.FIRE,to,Vector2.ONE*240,0.55,'fire',{'delay':0.14})
  ['gryphon','damage']:
   # Lightning jumps from the first victim to the others.
   beam(Vfx.BOLT,from,to,150,0.40,'lightning',{'delay':delay})
   x.quad(Vfx.BOLT,to-Vector2(0,190),Vector2(170,420),0.40,'lightning',{'delay':0.06+delay})
   x.quad(Vfx.ARCANE,to,Vector2.ONE*220,0.45,'lightning',{'delay':0.08+delay})
  ['firelord','damage']:
   x.quad(PILLAR,to-Vector2(0,110),Vector2(170+22*mini(amount,6),420),0.60,'fire',{'delay':0.12})
   x.quad(Vfx.FIRE,to,Vector2.ONE*(210+30*mini(amount,6)),0.60,'fire',{'delay':0.14})
  ['demon','damage'],['dragon','damage']:
   x.quad(Vfx.FIRE,to,Vector2.ONE*320,0.65,'amber' if id=='dragon' else 'fire',{'delay':0.08+delay})
   x.emit(Vfx.EMBER,to,tint('fire'),12,{'speed':300,'gravity':Vector2(0,-200),'scale':0.5,'delay':0.08+delay})
  ['wyrm','freeze']:
   if index==0:x.quad(Vfx.BLIZZARD,Vector2(v.layout.w/2,to.y),Vector2(v.layout.w*1.15,380),1.5,'ice')
   prison(to,0.10+delay)
  ['knight','shield_gain']:
   beam(TETHER,from,to,100,0.60,'gold')
   x.quad(PILLAR,to-Vector2(0,190),Vector2(180,620),0.80,'gold',{'delay':0.12})
   raise_dome('knight',to,0.18)
  ['golem','stun']:
   x.quad(Vfx.RING,to,Vector2(420,250),0.50,'gold')
   x.emit(Vfx.STAR,to-Vector2(0,unit_size().y*0.45),Color('ffe37a'),10,{'speed':150,'gravity':Vector2.ZERO,'scale':0.55,'life':1.1})
  _:return false
 return true

func prison(at: Vector2,delay=0.0) -> void:
 # Crystals climb around the body and lock over it.
 x.quad(SPIKES,at-Vector2(0,unit_size().y*0.12),Vector2(unit_size().x*2.0,unit_size().y*1.55),1.35,'ice',{'delay':delay})
 x.emit(Vfx.SHARD,at,tint('ice'),12,{'speed':240,'gravity':Vector2(0,420),'scale':0.45,'delay':delay+0.1})

# ------------------------------------------------------------------ spells
func spell(action: Dictionary) -> void:
 var id: String=action.id
 var side: int=action.side
 var from: Vector2=action.origin
 var to: Vector2=action.destination
 var hit: float=action.impact
 var foes=row_center(1-side)
 var hero=x.hero_at(side)
 match id:
  'fireball':
   x.quad(ORB,from-Vector2(0,120),Vector2.ONE*170,0.20,'fire')
   x.comet('fire',action,from,to,230,{'arc':150.0,'begin':0.12})
  'meteor':
   for point in x.enemy_points(side):
    x.quad(Vfx.CIRCLE,point,Vector2(210,170),hit,'fire',{'ground':true})
    x.comet('fire',action,point+Vector2(randf_range(150,300),-760),point,260,{'arc':0.0,'begin':0.08+randf()*0.08})
  'bolt':
   x.quad(Vfx.DUST,to-Vector2(0,270),Vector2(330,160),0.75,'dark')
   x.quad(Vfx.FLARE,to-Vector2(0,250),Vector2.ONE*200,hit,'lightning')
   # The bolt sniffs out its prey: a ring of light closes on the target.
   for i in range(2):x.quad(Vfx.RING,to,Vector2.ONE*(330-120*i),hit*0.75,'lightning',{'delay':hit*0.22*i})
  'tide':
   # The river leaves its bed and breaks over the target.
   var bed=Vector2(to.x,v.layout.h*0.452)
   var way=signf(to.y-bed.y)
   for i in range(3):
    var start=bed+Vector2((i-1)*unit_size().x*0.95,0)
    x.quad(SPLASH,to,Vector2(unit_size().x*2.1,unit_size().y*1.1),hit+0.30,'tide',{'from':start,'to':Vector2(start.x,to.y+way*18),'fall':hit})
   x.quad(Vfx.RING,bed,Vector2(v.layout.w*0.8,120),hit+0.2,'tide',{'ground':true})
   x.emit(Vfx.DROP,bed,tint('tide'),20,{'speed':420,'direction':Vector2(0,way),'spread':44.0,'gravity':Vector2(0,300),'scale':0.45,'life':0.8,'radius':110.0})
  'frost':
   x.quad(Vfx.CIRCLE,to,Vector2.ONE*260,hit+0.2,'ice',{'ground':true})
   x.emit(Vfx.SHARD,to,tint('ice'),14,{'speed':-260,'gravity':Vector2.ZERO,'radius':120.0,'life':hit,'scale':0.45})
  'blizzard':x.quad(Vfx.BLIZZARD,foes,Vector2(v.layout.w*1.2,420),1.8,'ice',{'delay':0.05})
  'missiles':
   for i in range(3):x.quad(ORB,from+Vector2((i-1)*75,-130-20*absf(i-1)),Vector2.ONE*110,hit+0.04+i*0.085,'arcane',{'delay':0.05*i})
  'healing':beam(TETHER,from-Vector2(0,60),to,130,hit+0.5,'nature')
  'blessing':
   x.quad(PILLAR,to-Vector2(0,260),Vector2(280,860),1.25,'gold')
   x.quad(WINGS,to-Vector2(0,20),Vector2(560,380),1.05,'gold',{'delay':hit*0.6})
  'roots':
   for i in range(3):x.quad(ROOTS,to+Vector2((i-1)*70,55),Vector2(110,110+30*(i%2)),hit+0.4,'nature',{'delay':0.06*i})
  'pack':
   # The moon rises and two spectral wolves run in.
   x.quad(ORB,row_center(side)-Vector2(0,190),Vector2.ONE*190,hit+0.7,'spirit')
   for i in [-1,1]:spirit('token_wolf',from,220,hit+0.10,'spirit',{'from':from+Vector2(i*160,120),'to':row_center(side)+Vector2(i*75,0),'arc':130.0})
  'barrier':
   # A wall of sunlit stone rises in front of the hero, under a dome of plates.
   var front=Vector2(0,-1 if side==0 else 1)
   x.quad(WALL,hero+front*118,Vector2(430,112),hit+1.05,'gold',{'delay':0.06})
   dome(hero,400,hit+0.95,'hero',0)
   x.quad(Vfx.SHIELD,hero,Vector2.ONE*270,hit+0.45,'gold',{'delay':0.10})
  'vortex':x.quad(Vfx.VORTEX,to,Vector2.ONE*560,1.05,'dark')
  'rune_blade':
   # The shards of the player's own table fly up and forge the blade.
   var worn=clampf(v.game.rules.lost_life(side)/30.0,0.0,1.0)
   x.quad(Vfx.CRACKS,hero,Vector2(260+420*worn,200),hit+0.7,'ruin',{'ground':true})
   for i in range(3+int(worn*5)):
    var shard=hero+Vector2((i-(2+int(worn*5))/2.0)*62,0)
    x.quad(TETHER,shard.lerp(to,0.5),Vector2(shard.distance_to(to),26),hit+0.05,'ruin',{'rotation':(to-shard).angle(),'delay':0.03*i})
   x.emit(Vfx.ROCK,hero,Color('8a5a48'),8+int(worn*16),{'speed':420,'direction':(to-hero).normalized(),'spread':24.0,'gravity':Vector2.ZERO,'scale':0.42,'life':hit+0.1,'radius':90.0})
   x.quad(BLADE,to,Vector2(180+70*worn,420),hit+0.45,'ruin',{'from':to+Vector2(0,150),'to':to-Vector2(0,60),'fall':hit})
  'wisdom':
   spirit(id,hero-Vector2(0,170),330,1.25,'arcane',{'grow':0.15})
   x.emit(Vfx.RUNE,hero-Vector2(0,150),tint('arcane'),12,{'speed':190,'gravity':Vector2(0,-60),'scale':0.55,'life':1.1})
  'crystal':spirit(id,hero-Vector2(0,170),280,hit+0.18,'ice',{'grow':0.2})
  'solar':
   x.quad(Vfx.RAYS,from,Vector2.ONE*680,0.95,'gold')
   x.quad(ORB,from-Vector2(0,150),Vector2.ONE*300,hit,'fire')
   x.comet('fire',action,from-Vector2(0,150),to,360,{'arc':20.0,'begin':0.16})
   x.emit(Vfx.EMBER,from,Color('ffc65c'),24,{'speed':340,'gravity':Vector2(0,-260),'life':0.7})
  'power':x.comet('fire',action,from,to,140,{'arc':60.0,'begin':0.05})
  _:x.quad(Vfx.CIRCLE,to,Vector2.ONE*230,0.8,'earth')

# Effect of a spell on each victim or ally. Returns false when nothing specific exists.
func touch(action: Dictionary,kind: String,at: Vector2,amount: int,index: int) -> bool:
 var id: String=action.get('id','')
 var side: int=action.get('side',0)
 var delay=0.08*index
 match [id,kind]:
  ['bolt','damage'],['bolt','shield_break']:
   # A wounded prey takes a second fork.
   var tall=560.0
   for i in range(3 if amount>=4 else 1):x.quad(Vfx.BOLT,at+Vector2((i-1)*30 if amount>=4 else 0,-tall/2+14),Vector2(260,tall),0.42,'lightning',{'delay':delay+0.09*i})
   x.quad(Vfx.ARCANE,at,Vector2.ONE*300,0.55,'lightning',{'delay':delay})
   x.quad(Vfx.CRACKS,at,Vector2.ONE*300,1.5,'lightning',{'ground':true,'delay':delay})
   x.emit(Vfx.STREAK,at,tint('lightning',0),16,{'speed':560,'life':0.4,'scale':0.75,'delay':delay})
   x.shake(3 if amount>=4 else 2)
   if index==0:x.flash(tint('lightning'),0.34)
  ['tide','damage'],['tide','shield_break']:
   var main=index==0
   x.quad(SPLASH,at,Vector2(unit_size().x*(2.6 if main else 1.7),unit_size().y*(1.5 if main else 1.0)),0.85,'tide',{'delay':delay})
   x.quad(Vfx.RING,at,Vector2(360,230) if main else Vector2(230,150),0.50,'tide',{'delay':delay})
   x.emit(Vfx.DROP,at,tint('tide'),20 if main else 10,{'speed':430,'direction':Vector2.UP,'spread':70.0,'gravity':Vector2(0,1000),'scale':0.40,'life':0.8,'delay':delay})
   if main:x.shake(3)
  ['frost','damage'],['frost','shield_break'],['blizzard','damage'],['blizzard','shield_break']:
   x.quad(Vfx.ICE,at,Vector2.ONE*300,0.75,'ice',{'delay':delay})
   if index==0:x.shake(2)
  ['frost','freeze'],['blizzard','freeze']:prison(at,0.03*index)
  ['missiles','damage'],['missiles','shield_break']:
   var start: Vector2=action.origin+Vector2((index-1)*75,-130-20*absf(index-1))
   var path=at-start
   x.quad(Vfx.COMET,start+path*0.5,Vector2(path.length()*1.15,110),0.20,'arcane',{'rotation':path.angle(),'delay':delay})
   x.quad(Vfx.ARCANE,at,Vector2.ONE*230,0.50,'arcane',{'delay':delay+0.08})
   x.emit(Vfx.SHARD,at,tint('arcane'),9,{'speed':330,'scale':0.45,'delay':delay+0.08})
   x.shake(1)
  ['healing','heal']:
   x.quad(Vfx.BLOOM,at,Vector2.ONE*340,1.10,'blossom')
   x.quad(PILLAR,at-Vector2(0,120),Vector2(190,520),0.95,'nature')
   x.emit(Vfx.LEAF,at,tint('nature'),14,{'speed':200,'gravity':Vector2(0,-150),'scale':0.42,'life':1.2})
   x.emit(Vfx.CROSS,at,tint('heal'),10,{'speed':120,'gravity':Vector2(0,-260),'scale':0.45,'life':1.0,'radius':46.0})
  ['blessing','buff']:
   x.quad(Vfx.RAYS,at,Vector2.ONE*420,0.95,'gold')
   x.emit(Vfx.FEATHER,at-Vector2(0,120),Color('fff3c8'),18,{'speed':170,'gravity':Vector2(0,120),'scale':0.5,'life':1.5,'radius':80.0})
  ['rune_blade','buff']:
   x.quad(FLAMES,at-Vector2(0,40),Vector2(210,230+22*mini(amount,7)),0.80,'ruin')
   x.quad(Vfx.SLASH,at,Vector2.ONE*(230+26*mini(amount,7)),0.45,'ruin',{'rotation':-0.6})
   x.emit(Vfx.ROCK,at,Color('8a5a48'),6+2*mini(amount,7),{'speed':-260,'gravity':Vector2.ZERO,'scale':0.36,'life':0.4,'radius':110.0})
   x.shake(1)
  ['roots','debuff']:
   # Thorns close around the creature and hold it.
   x.quad(ROOTS,at-Vector2(0,20),Vector2(unit_size().x*2.3,unit_size().y*1.45),1.35,'nature')
   x.emit(Vfx.LEAF,at,tint('nature'),16,{'speed':260,'gravity':Vector2(0,200),'scale':0.42})
   x.shake(2)
  ['roots','stun']:x.emit(Vfx.STAR,at-Vector2(0,70),Color('ffe37a'),8,{'speed':130,'gravity':Vector2.ZERO,'scale':0.48,'life':0.9})
  ['barrier','armor']:
   x.quad(Vfx.SHIELD,at,Vector2.ONE*430,1.10,'gold')
   x.quad(Vfx.FLARE,at,Vector2.ONE*380,0.35,'gold')
   x.emit(Vfx.PLATE,at,tint('gold'),10,{'speed':-240,'gravity':Vector2.ZERO,'radius':130.0,'scale':0.42,'life':0.5})
   x.shake(1)
  ['vortex','destroy']:
   x.quad(Vfx.RING,at,Vector2.ONE*560,0.55,'dark',{'delay':0.12})
   x.emit(Vfx.SMOKE,at,Color(0.20,0.06,0.33,0.75),14,{'speed':-190,'gravity':Vector2.ZERO,'radius':150.0,'scale':1.7,'life':0.55})
   x.emit(Vfx.SKULL,at,tint('dark',0),6,{'speed':200,'gravity':Vector2(0,-200),'scale':0.6,'life':1.1,'delay':0.25})
   x.shake(3)
   x.flash(tint('dark',2),0.35)
  ['wisdom','insight']:
   # Light runs from the book to the cards in the hand.
   if side==0:
    for hand in v.hand_views:
     beam(TETHER,at-Vector2(0,120),hand.base_rect.get_center(),80,0.70,'arcane',{'delay':0.05*hand.index})
  ['crystal','mana'],['archmage','mana']:
   x.emit(Vfx.SHARD,at-Vector2(0,150),tint('ice'),16,{'speed':330,'gravity':Vector2(0,520),'scale':0.5})
   if side==0:beam(TETHER,at-Vector2(0,150),v.energy_bar().get_center(),80,0.65,'ice')
  _:return false
 return true

# ------------------------------------------------------------------ defence and awakenings
# A blow stopped at the exact instant: the star of that very card, and sparks thrown back.
func parry(id: String,at: Vector2,way: Vector2) -> void:
 var out=way if way!=Vector2.ZERO else Vector2.DOWN
 var edge=at-out*unit_size().y*0.42
 if id.is_empty():
  dome(at,360,0.62,'hero',1,out)
  x.quad(Vfx.RAYS,at,Vector2.ONE*420,0.45,'gold')
 else:
  x.quad(CLASH,edge,Vector2.ONE*380,0.50,'gold',{'mode':index_of(id)})
  cook(Recipes.COUNTER.get(id,[]),id,edge,-out)
 x.emit(Vfx.STREAK,edge,Color('fff3b8'),22,{'speed':820,'direction':-out,'spread':46.0,'gravity':Vector2(0,380),'life':0.42,'scale':0.85})
 x.flash(Color('fff0c0'),0.24)
 x.shake(2)

func hasten(at: Vector2,index: int) -> void:
 x.quad(TORNADO,at-Vector2(0,20),Vector2(190,230),0.60,'lightning',{'delay':0.07*index})
 x.emit(Vfx.STREAK,at+Vector2(0,50),tint('lightning',0),12,{'speed':520,'direction':Vector2.UP,'spread':14.0,'gravity':Vector2.ZERO,'scale':0.6,'life':0.45,'radius':46.0,'delay':0.07*index})

# While the ribbon crosses the board the hero gathers its power.
func awaken_herald(key: String,at: Vector2,side: int,seconds: float) -> void:
 match key:
  'elyra':
   x.quad(ORB,at-Vector2(0,40),Vector2.ONE*260,seconds,'holyfire',{'grow':0.6})
   x.emit(Vfx.FEATHER,at,tint('holyfire',0),16,{'speed':-210,'gravity':Vector2.ZERO,'radius':190.0,'life':seconds*0.8,'scale':0.5})
  'brasa':
   # The ground under every creature that will burn is lit beforehand.
   for point in x.enemy_points(side):x.quad(Vfx.CIRCLE,point,Vector2(220,180),seconds,'fire',{'ground':true})
   x.quad(FLAMES,at-Vector2(0,20),Vector2(330,300),seconds,'fire')
   x.emit(Vfx.EMBER,at,tint('fire'),24,{'speed':-260,'gravity':Vector2.ZERO,'radius':220.0,'life':seconds*0.7,'scale':0.5})
  'musgar':
   for i in range(4):x.quad(ROOTS,at+Vector2((i-1.5)*88,54),Vector2(130,150+24*(i%2)),seconds,'nature',{'delay':0.10*i})
   x.emit(Vfx.LEAF,at,tint('nature'),18,{'speed':170,'gravity':Vector2(0,-60),'radius':120.0,'life':seconds*0.8,'scale':0.45})
  'granito':
   x.quad(WALL,at+Vector2(0,40),Vector2(360,170),seconds,'earth',{'mode':1})
   for i in range(3):x.emit(Vfx.ROCK,at+Vector2((i-1)*110,70),Color(0.80,0.70,0.58),9,{'speed':360,'direction':Vector2.UP,'spread':20.0,'gravity':Vector2(0,620),'life':0.9,'scale':0.5,'delay':0.32*i})
  'zefira':
   for way in [-1,1]:x.quad(TORNADO,at+Vector2(way*150,30),Vector2(150,260),seconds,'lightning',{'from':at+Vector2(way*250,30),'to':at+Vector2(way*70,30)})
   x.emit(Vfx.FEATHER,at,Color('dfe6ff'),16,{'speed':260,'gravity':Vector2(120,-60),'radius':150.0,'life':seconds*0.7,'scale':0.46})
  'nevia':
   x.quad(SPIKES,at+Vector2(0,36),Vector2(400,190),seconds,'ice')
   x.quad(Vfx.SHIELD,at,Vector2.ONE*260,seconds,'ice',{'delay':0.2})
   x.emit(Vfx.SHARD,at,tint('ice',0),20,{'speed':-250,'gravity':Vector2.ZERO,'radius':210.0,'life':seconds*0.6,'scale':0.5})
  'malgruk':
   x.quad(Vfx.VORTEX,at,Vector2.ONE*460,seconds,'dark')
   x.emit(Vfx.SKULL,at+Vector2(0,60),tint('bone'),8,{'speed':150,'direction':Vector2.UP,'spread':50.0,'gravity':Vector2(0,-60),'radius':110.0,'life':seconds*0.8,'scale':0.5})

func awaken(key: String,at: Vector2,side: int) -> void:
 var foes=row_center(1-side)
 var own=row_center(side)
 var w: float=v.layout.w
 match key:
  'elyra':
   x.quad(WINGS,at-Vector2(0,30),Vector2(760,470),1.15,'holyfire')
   x.quad(PILLAR,at-Vector2(0,330),Vector2(300,980),1.10,'gold')
   x.emit(Vfx.FEATHER,at-Vector2(0,60),Color('fff1c4'),26,{'speed':430,'gravity':Vector2(0,150),'scale':0.55,'life':1.4,'radius':60.0})
   x.flash(tint('holyfire'),0.30)
   x.shake(2)
  'brasa':
   x.quad(Vfx.FIRE,at,Vector2.ONE*560,0.95,'fire')
   x.quad(CONE,(at+foes)/2,Vector2(at.distance_to(foes)*1.15,w*0.62),0.75,'fire',{'rotation':(foes-at).angle()})
   x.emit(Vfx.EMBER,at,tint('fire',0),34,{'speed':760,'direction':Vector2.DOWN,'spread':62.0,'gravity':Vector2(0,120),'life':1.0,'scale':0.62})
   x.flash(tint('fire'),0.34)
   x.shake(3)
  'musgar':
   x.quad(Vfx.BLOOM,at,Vector2.ONE*560,1.20,'nature')
   for unit in v.unit_views.values():
    if unit.side==side:beam(TETHER,at,unit.rect.get_center(),120,0.95,'nature')
   for i in range(5):x.quad(ROOTS,Vector2(v.layout.slots[side][i].get_center().x,own.y+70),Vector2(120,130),1.0,'moss',{'delay':0.06*i})
   x.emit(Vfx.LEAF,at,tint('nature'),30,{'speed':470,'gravity':Vector2(0,170),'scale':0.52,'life':1.5})
   x.shake(1)
  'granito':
   x.quad(WALL,at+Vector2(0,86 if side==1 else -86),Vector2(w*0.74,140),1.50,'earth')
   x.quad(Vfx.CRACKS,at,Vector2(w*0.8,430),2.6,'earth',{'ground':true})
   x.quad(Vfx.DUST,at+Vector2(0,80),Vector2(w*0.9,300),1.0,'earth')
   x.emit(Vfx.ROCK,at,Color(0.84,0.74,0.60),30,{'speed':620,'gravity':Vector2(0,1000),'scale':0.62,'life':1.0,'radius':120.0})
   x.shake(4)
  'zefira':
   # The hurricane sweeps the row from wall to wall.
   x.quad(TORNADO,own,Vector2(330,470),1.10,'lightning',{'from':Vector2(-60,own.y),'to':Vector2(w+60,own.y)})
   for i in range(3):x.quad(Vfx.SLASH,own+Vector2((i-1)*w*0.28,0),Vector2.ONE*320,0.45,'lightning',{'delay':0.20*i,'rotation':0.5-0.5*i})
   x.quad(Vfx.BOLT,at-Vector2(0,170),Vector2(280,430),0.42,'lightning')
   x.emit(Vfx.STREAK,Vector2(0,own.y),tint('lightning',0),26,{'speed':1100,'direction':Vector2.RIGHT,'spread':12.0,'gravity':Vector2.ZERO,'life':0.8,'scale':0.8,'radius':90.0})
   x.shake(2)
  'nevia':
   x.quad(Vfx.ICE,at,Vector2.ONE*520,0.95,'ice')
   x.quad(Vfx.BLIZZARD,foes,Vector2(w*1.25,430),1.70,'ice')
   x.emit(Vfx.SHARD,at,tint('ice'),26,{'speed':720,'direction':Vector2.DOWN,'spread':70.0,'gravity':Vector2(0,420),'scale':0.62,'life':0.8})
   x.flash(tint('ice'),0.26)
   x.shake(2)
  'malgruk':
   x.quad(SKULL,at,Vector2.ONE*430,1.15,'dark',{'grow':0.45})
   beam(TETHER,x.hero_at(1-side),at,150,1.0,'dark',{'delay':0.08})
   for way in [-1,1]:x.quad(Vfx.CIRCLE,own+Vector2(way*90,0),Vector2(230,190),1.0,'dark',{'ground':true})
   x.emit(Vfx.SMOKE,at,Color(0.20,0.05,0.32,0.75),16,{'speed':320,'gravity':Vector2(0,-40),'scale':2.3,'life':1.2})
   x.shake(3)

# What an awakening or the storm does to each body. False leaves it to the common effects.
func awaken_touch(key: String,kind: String,at: Vector2,index: int) -> bool:
 var delay=0.06*index
 match [key,kind]:
  ['brasa','damage']:
   x.quad(FLAMES,at-Vector2(0,40),Vector2(210,290),0.85,'fire',{'delay':delay})
   x.emit(Vfx.EMBER,at,tint('fire',0),14,{'speed':330,'gravity':Vector2(0,-190),'life':0.8,'scale':0.5,'delay':delay})
  ['nevia','damage']:
   x.quad(SPIKES,at+Vector2(0,20),Vector2(210,200),0.80,'ice',{'delay':delay})
   x.emit(Vfx.SHARD,at,tint('ice',0),12,{'speed':420,'gravity':Vector2(0,700),'scale':0.5,'delay':delay})
  ['musgar','heal']:x.emit(Vfx.CROSS,at,tint('heal'),12,{'speed':170,'gravity':Vector2(0,-200),'life':1.0,'scale':0.48,'radius':56.0})
  ['musgar','buff']:
   x.quad(Vfx.BLOOM,at,Vector2.ONE*250,0.80,'blossom',{'delay':0.25+delay})
   x.emit(Vfx.LEAF,at+Vector2(0,60),tint('nature'),9,{'speed':300,'direction':Vector2.UP,'spread':30.0,'gravity':Vector2(0,120),'scale':0.45,'delay':0.25+delay})
  ['malgruk','damage']:
   x.quad(Vfx.CLAWS,at,Vector2.ONE*310,0.55,'dark')
   x.emit(Vfx.DROP,at,tint('dark'),12,{'speed':310,'gravity':Vector2(0,620),'scale':0.4})
  ['malgruk','heal']:x.emit(Vfx.SMOKE,at,Color(0.45,0.10,0.60,0.6),8,{'speed':-160,'gravity':Vector2.ZERO,'radius':130.0,'scale':1.3,'life':0.6})
  ['storm','damage'],['storm','blocked']:
   var tall: float=v.layout.h*0.62
   x.quad(Vfx.BOLT,at-Vector2(0,tall/2-16),Vector2(300,tall),0.50,'arcane',{'delay':delay})
   x.quad(Vfx.RING,at,Vector2.ONE*340,0.45,'arcane',{'delay':delay})
   x.emit(Vfx.STREAK,at,tint('arcane',0),16,{'speed':560,'life':0.42,'scale':0.75,'delay':delay})
   x.shake(2)
  _:return false
 return true

# ------------------------------------------------------------------ elemental combos
# Two cards of one element: each element answers with its own scene.
func combo(element: String,side: int) -> void:
 var hero=x.hero_at(side)
 var foe=x.hero_at(1-side)
 var foes=row_center(1-side)
 var w: float=v.layout.w
 match element:
  'fire':
   # Two comets cross in the air and meet on the rival.
   for way in [-1,1]:
    var from=hero+Vector2(way*w*0.30,0)
    x.quad(Vfx.COMET,from,Vector2(340,150),0.46,'fire',{'from':from,'to':foe,'rotation':(foe-from).angle()})
   x.quad(FLAMES,foe-Vector2(0,20),Vector2(340,330),0.85,'fire',{'delay':0.36})
   x.quad(Vfx.FIRE,foe,Vector2.ONE*330,0.60,'fire',{'delay':0.38})
   x.emit(Vfx.EMBER,foe,tint('fire',0),22,{'speed':430,'gravity':Vector2(0,-160),'scale':0.55,'delay':0.38})
  'water':
   # A tide runs over the enemy row and leaves ice behind.
   for i in range(5):
    var at: Vector2=v.layout.slots[1-side][i].get_center()
    x.quad(SPLASH,at+Vector2(0,10),Vector2(230,210),0.65,'ice',{'delay':0.07*i})
    x.quad(SPIKES,at+Vector2(0,46),Vector2(150,110),0.70,'ice',{'delay':0.18+0.07*i})
   x.emit(Vfx.DROP,foes,tint('ice'),24,{'speed':420,'gravity':Vector2(0,700),'scale':0.42,'radius':w*0.34})
  'earth':
   # The table lifts stones that close around the hero.
   for i in range(3):x.quad(WALL,hero+Vector2((i-1)*150,46-22*(1-absi(i-1))),Vector2(170,150),1.05,'earth',{'mode':1,'delay':0.08*i})
   x.quad(Vfx.CRACKS,hero,Vector2(560,330),1.8,'earth',{'ground':true})
   x.quad(Vfx.DUST,hero+Vector2(0,60),Vector2(560,220),0.80,'earth')
   x.emit(Vfx.ROCK,hero+Vector2(0,70),Color(0.84,0.74,0.60),20,{'speed':520,'direction':Vector2.UP,'spread':50.0,'gravity':Vector2(0,1000),'scale':0.5,'radius':120.0})
   x.shake(2)
  'wind':
   # A gale circles the hero and drops the energy it found.
   x.quad(TORNADO,hero,Vector2(260,360),0.85,'lightning')
   for i in range(3):x.quad(Vfx.SLASH,hero,Vector2.ONE*(300+70*i),0.45,'lightning',{'rotation':i*TAU/3,'delay':0.09*i})
   x.emit(Vfx.FEATHER,hero,Color('e3e9ff'),16,{'speed':400,'gravity':Vector2(0,60),'scale':0.5,'life':1.1})
   x.emit(Vfx.STREAK,hero,tint('lightning',0),14,{'speed':620,'gravity':Vector2.ZERO,'life':0.4,'scale':0.7})
  'nature':
   # Roots embrace the portrait and a flower opens on it.
   for i in range(4):x.quad(ROOTS,hero+Vector2.from_angle(i*PI/2+PI/4)*96,Vector2(150,160),1.0,'nature',{'rotation':i*PI/2-PI/4,'delay':0.05*i})
   x.quad(Vfx.BLOOM,hero,Vector2.ONE*400,1.05,'blossom',{'delay':0.22})
   x.emit(Vfx.LEAF,hero,tint('nature'),16,{'speed':330,'gravity':Vector2(0,130),'scale':0.46,'life':1.2,'delay':0.22})
   x.emit(Vfx.CROSS,hero,tint('heal'),10,{'speed':150,'gravity':Vector2(0,-230),'scale':0.45,'life':1.0,'radius':60.0,'delay':0.22})

# ------------------------------------------------------------------ the fall of a hero
func downfall(key: String,at: Vector2) -> void:
 match key:
  'elyra':
   # The flame of the player goes out: the wings close and the feathers fall burnt.
   x.quad(Vfx.VORTEX,at,Vector2.ONE*560,1.30,'dark')
   x.quad(WINGS,at,Vector2(640,400),0.90,'holyfire',{'opacity':0.8})
   x.quad(ORB,at,Vector2.ONE*300,0.60,'holyfire',{'delay':0.35})
   x.emit(Vfx.FEATHER,at,Color(0.45,0.36,0.42),28,{'speed':380,'gravity':Vector2(0,240),'scale':0.56,'life':1.6})
   x.emit(Vfx.SMOKE,at,Color(0.10,0.05,0.13,0.7),14,{'speed':170,'gravity':Vector2(0,-90),'scale':2.2,'life':1.4,'delay':0.4})
   x.flash(tint('dark'),0.30)
  'brasa':
   # The heart of fire bursts in a chain.
   for i in range(4):x.quad(Vfx.FIRE,at+Vector2([0,-110,100,10][i],[0,-20,34,-60][i]),Vector2.ONE*[640,330,360,420][i],0.95,'fire',{'delay':0.17*i})
   x.quad(Vfx.RAYS,at,Vector2.ONE*760,0.80,'fire')
   x.emit(Vfx.EMBER,at,tint('fire',0),44,{'speed':820,'gravity':Vector2(0,-80),'scale':0.66,'life':1.4})
   x.flash(tint('fire'),0.40)
  'musgar':
   # The old tree withers: bark, leaves and roots let go.
   for i in range(5):x.quad(ROOTS,at+Vector2((i-2)*92,64),Vector2(150,220-26*absi(i-2)),1.35,'moss',{'delay':0.06*i})
   x.quad(Vfx.DUST,at,Vector2(620,340),1.20,'moss')
   x.emit(Vfx.LEAF,at,Color('d8842c'),44,{'speed':520,'gravity':Vector2(0,210),'scale':0.56,'life':1.8,'radius':80.0})
   x.emit(Vfx.STREAK,at,tint('nature',0),16,{'speed':420,'life':0.6,'scale':0.7,'delay':0.3})
   x.flash(tint('nature'),0.26)
  'granito':
   # The mountain splits and comes down in blocks.
   x.quad(Vfx.CRACKS,at,Vector2(760,560),2.6,'earth',{'ground':true})
   x.quad(CLEAVE,at,Vector2(620,300),0.60,'gold',{'rotation':1.1})
   for i in range(2):x.quad(WALL,at+Vector2((i*2-1)*120,20),Vector2(270,190),1.20,'earth',{'mode':1,'from':at+Vector2((i*2-1)*90,10),'to':at+Vector2((i*2-1)*250,170)})
   for i in range(3):x.emit(Vfx.ROCK,at,Color(0.80,0.70,0.58),22,{'speed':640,'gravity':Vector2(0,1100),'scale':0.72,'life':1.3,'radius':90.0,'delay':0.18*i})
   x.flash(tint('earth',0),0.30)
  'zefira':
   # The storm loses its eye and scatters to the walls.
   for i in range(4):
    var way=Vector2.from_angle(i*PI/2+PI/4)
    x.quad(TORNADO,at,Vector2(180,280),1.05,'lightning',{'from':at,'to':at+way*330,'delay':0.05*i})
   x.quad(Vfx.ARCANE,at,Vector2.ONE*520,0.70,'lightning')
   for i in range(3):x.quad(Vfx.BOLT,at-Vector2((i-1)*90,190),Vector2(260,460),0.45,'lightning',{'delay':0.20*i})
   x.emit(Vfx.FEATHER,at,Color('f0d9a8'),34,{'speed':620,'gravity':Vector2(0,170),'scale':0.58,'life':1.7})
   x.flash(tint('lightning'),0.36)
  'nevia':
   # The statue of ice shatters after one instant of silence.
   x.quad(Vfx.SHIELD,at,Vector2.ONE*330,0.32,'ice')
   x.quad(SPIKES,at+Vector2(0,50),Vector2(520,280),1.10,'ice')
   x.quad(Vfx.ICE,at,Vector2.ONE*760,1.05,'ice',{'delay':0.28})
   x.quad(SPLASH,at,Vector2(560,420),0.90,'ice',{'delay':0.36})
   for i in range(2):x.emit(Vfx.SHARD,at,tint('ice',i),34,{'speed':860-200*i,'gravity':Vector2(0,680),'scale':0.78,'life':1.2,'delay':0.28+0.1*i})
   x.flash(tint('ice'),0.34)
  'malgruk':
   # The souls he held go free through a broken circle.
   x.quad(Vfx.CIRCLE,at,Vector2.ONE*560,1.20,'dark')
   x.quad(SKULL,at,Vector2.ONE*360,1.10,'dark',{'grow':0.9})
   for i in range(3):beam(TETHER,at,at+Vector2((i-1)*280,330),130,1.0,'spirit',{'delay':0.12*i})
   x.emit(Vfx.SKULL,at,tint('spirit',0),18,{'speed':330,'gravity':Vector2(0,-190),'scale':0.56,'life':1.6,'radius':70.0})
   x.emit(Vfx.BONE,at,tint('bone'),24,{'speed':580,'gravity':Vector2(0,900),'scale':0.5,'life':1.1})
   x.flash(tint('dark'),0.34)
