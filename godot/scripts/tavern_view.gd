extends RefCounted
const GOLD=Color('eac67e')
const PAPER=Color('f1dfb6')
const INK=Color('30251e')
const HEAVY_DAMAGE=5
const CRITICAL_DAMAGE=8
const HIT_FLASH_SECONDS=0.055
const HIT_RECOIL_SECONDS=0.28
const COLLECTION_LIBRARY=preload("res://tavern_assets/collection/library.jpg")
# The upper arch and floor absorb extra height while the frame reaches both edges.
const COLLECTION_STRETCH_BANDS=[Vector2(50,300),Vector2(740,1190)]
const COLLECTION_CONTROLS=preload("res://tavern_assets/collection/controls.jpg")
const COLLECTION_SPRITES={
 'heading':Rect2(22,13,597,196),
 'home':Rect2(643,83,297,91),
 'filter':Rect2(955,83,299,91),
 'add':Rect2(64,405,553,100),
 'remove':Rect2(662,404,555,101),
 'previous':Rect2(25,545,317,87),
 'reset_deck':Rect2(355,539,573,106),
 'next':Rect2(941,546,315,87),
 'instructions':Rect2(29,314,860,54),
}
const COLLECTION_BUTTON_EDGE=[
 Vector2(0.07,0.02),Vector2(0.93,0.02),Vector2(0.98,0.13),Vector2(0.998,0.31),
 Vector2(0.998,0.70),Vector2(0.98,0.89),Vector2(0.93,0.98),Vector2(0.07,0.98),
 Vector2(0.02,0.89),Vector2(0.002,0.70),Vector2(0.002,0.31),Vector2(0.02,0.13),
]
# Outline of the crest on the supplied control sheet, in normalized coordinates.
const COLLECTION_HEADING_EDGE=[
 Vector2(0.01,0.42),Vector2(0.061,0.17),Vector2(0.106,0.16),Vector2(0.156,0.125),
 Vector2(0.191,0.173),Vector2(0.385,0.16),Vector2(0.47,0.077),Vector2(0.5,0.009),
 Vector2(0.554,0.111),Vector2(0.631,0.17),Vector2(0.816,0.174),Vector2(0.861,0.124),
 Vector2(0.885,0.16),Vector2(0.943,0.17),Vector2(0.988,0.42),Vector2(0.952,0.75),
 Vector2(0.9,0.881),Vector2(0.84,0.864),Vector2(0.625,0.88),Vector2(0.543,0.925),
 Vector2(0.5,0.987),Vector2(0.45,0.925),Vector2(0.387,0.88),Vector2(0.184,0.856),
 Vector2(0.102,0.879),Vector2(0.053,0.758),
]
const HOME_ART=preload("res://tavern_assets/menu/home.jpg")
const HOME_PORTAL=preload("res://tavern_assets/menu/portal.jpg")
const HOME_BUTTONS=[
 ['start','Jogar Duelo',Rect2(227,485,505,131)],
 ['campaign','Campanha',Rect2(254,625,454,80)],
 ['collection','Coleção de Cartas',Rect2(254,707,454,80)],
 ['rewards','Recompensas',Rect2(254,790,454,80)],
 ['missions','Missões',Rect2(254,872,454,80)],
 ['shop','Loja',Rect2(254,955,454,80)],
 ['settings','Configurações',Rect2(254,1037,454,80)],
]
# Only the sky, the gap above the menu and the floor absorb extra height.
const HOME_STRETCH_BANDS=[Vector2(32,98),Vector2(436,481),Vector2(1121,1239)]
# Title, text and the height of the text. The full list with links is in tavern_assets/licenses.txt.
const CREDITS=[
 ['Música','“Dark Descent”, de Matthew Pablo (matthewpablo.com). Licença CC BY 3.0. Convertida e com volume ajustado.',62.0],
 ['Efeitos sonoros','“8 RPG Battle Magic SFX”, de leohpaz. Licença CC BY 4.0. Cortados, afinados e misturados. “80 CC0 RPG SFX”, de rubberduck, e “Freeze Spell”, de artisticdude. Domínio público (CC0).',106.0],
 ['Ilustrações','Pinturas criadas com ferramentas de inteligência artificial e editadas para o jogo.',62.0],
 ['Letras','Noto Serif e Noto Sans (licença SIL OFL 1.1) e DejaVu.',40.0],
 ['Motor','Feito com Godot Engine, de Juan Linietsky, Ariel Manzur e colaboradores. Licença MIT.',62.0],
]
const HOME_PANELS={'rewards':'Recompensas','missions':'Missões','shop':'Loja'}
const ArenaRoom=preload("res://scripts/tavern_environment.gd")
const Rules=preload("res://scripts/tavern_rules.gd")
const ELEMENT_NAMES={'fire':'Fogo','water':'Água','earth':'Terra','wind':'Vento','nature':'Natureza'}
const ELEMENT_COLORS={'fire':Color('ff8748'),'water':Color('63cbff'),'earth':Color('e7ab60'),'wind':Color('a1afff'),'nature':Color('91d85b')}
var game
var fx
var vfx: Vfx
var effect_history=[]
var pointer_trail=[]
var hand_lifts={}
var hand_veil=0.0
var hand_growth={}
var hero_shown={}
var ready_mask=0
var observed_match=-1
var pulse_ends=PackedFloat64Array([0,0,0,0,0])
var energy_pulse_end=0.0
var previous_mana=0
var frame_delta=0.016
var slide_delta=0.0
var result_time=0.0
# The last card of the rival stays on show long enough to be read.
const REVEAL_SECONDS=2.3
var reveal={}
# The announcement of an awakening: who, and what it brings.
const CUTIN_SECONDS=1.9
var cutin={}
# Above every effect, because its words explain what is about to happen.
class CutinLayer extends Node2D:
 var owner_view: WeakRef
 func _process(_delta: float) -> void:
  var view=owner_view.get_ref()
  if view==null:return
  visible=not (view.cutin.is_empty() and view.versus.is_empty()) and view.game.screen=='battle' and view.game.panel.is_empty() and view.game.inspect_id.is_empty()
  if visible:queue_redraw()
 func _draw() -> void:
  var view=owner_view.get_ref()
  if view==null:return
  var previous=view.canvas
  view.canvas=self
  view.paint_cutin()
  view.paint_versus()
  view.canvas=previous
# The opening of the duel: the two rivals meet before the table is seen.
const VERSUS_SECONDS=1.55
const VERSUS_CLASH=0.34
var versus={}
var table
# Crystals of energy on their way: from the bar to the card, or from a gift to the bar.
var crystals=[]
var echo_wait={}
var aura_wait=0.0
var freeze_left=0.0
var first_blood=false
var banners: Array[String]=[]
var banner_left=0.0
var deal_started=[]
var known_hand_size=0

var bursts: Array[CPUParticles2D]=[]
var torches: Array[CPUParticles2D]=[]
var next_burst=0
var river_until=0.0
var river_x=0.5
var crowd_until=0.0
var sun_until=0.0
var reflow: Tween
var reflow_from=[]
var reflow_progress=1.0

func emitter(count: int,continuous: bool) -> CPUParticles2D:
 var node=CPUParticles2D.new()
 node.emitting=false
 node.amount=count
 node.one_shot=not continuous
 node.lifetime=0.65 if continuous else 0.42
 node.explosiveness=0.0 if continuous else 1.0
 node.direction=Vector2.UP
 node.spread=22 if continuous else 100
 node.gravity=Vector2(0,-12 if continuous else 120)
 node.initial_velocity_min=25 if continuous else 65
 node.initial_velocity_max=55 if continuous else 145
 node.scale_amount_min=2
 node.scale_amount_max=5
 node.fixed_fps=30
 node.z_index=1 if continuous else 89
 node.visible=false
 if not continuous:node.finished.connect(node.hide)
 game.art_layer.add_child(node)
 return node

func play_burst(node: CPUParticles2D,at: Vector2,color: Color) -> void:
 node.position=at
 node.color=color
 node.speed_scale=game.speed
 node.show()
 node.restart()

func burst(at: Vector2,color: Color) -> void:
 if game.reduced_motion:return
 if bursts.size()<6:bursts.append(emitter(9,false))
 var node=bursts[next_burst]
 next_burst=(next_burst+1)%6
 play_burst(node,at,color)

func update_burst_speed() -> void:
 for group in [bursts]:
  for node in group:node.speed_scale=game.speed

func stop_motion() -> void:
 room.reset_motion()
 if reflow:reflow.kill()
 reflow_progress=1.0
 reflow_from.clear()
 hand_lifts.clear()
 pointer_trail.clear()
 energy_pulse_end=0
 pulse_ends.fill(0)
 river_until=0
 crowd_until=0
 sun_until=0
 for group in [bursts,torches]:
  for node in group:
   node.emitting=false
   node.hide()
 freeze_left=0
 if vfx:vfx.clear()
 if stage:stage.clear()
 reveal.clear()
 deal_started.clear()

func set_match_paused(paused: bool) -> void:
 if paused:frame_delta=0.0
 if reflow and reflow.is_valid() and reflow_progress<1.0:
  if paused:reflow.pause()
  else:reflow.play()

# Keep the visual impact synchronized with the fixed rules impact.
func visual_action_age(action: Dictionary) -> float:
 var age: float=action.age
 var impact: float=action.impact
 if action.resolved:return impact+maxf(0.0,age-impact)*game.speed
 return minf(age*game.speed,impact-0.001)

func battle_delta(delta: float) -> float:
 if game.reduced_motion:
  freeze_left=0.0
  return delta
 var held=minf(freeze_left,delta)
 freeze_left-=held
 # The last blow is seen slowly.
 if falling() and result_time<-FALL_SECONDS+SLOW_FALL:return (delta-held)*0.32
 return delta-held

func camera_offset() -> Vector2:
 return vfx.camera_offset()

func banner(message: String) -> void:
 if banners.is_empty():banner_left=1.3
 if message not in banners:banners.append(message)

func impact_stretch(rect: Rect2,progress: float) -> Rect2:
 # Start compressed, stretch on the rebound, then settle.
 return stretch(rect,-0.18*cos(progress*TAU)*(1-progress))

func stretch(rect: Rect2,amount: float) -> Rect2:
 var size=rect.size*Vector2(1.0-amount,1.0+amount)
 return Rect2(Vector2(rect.get_center().x-size.x/2,rect.end.y-size.y),size)

var scenery=[]
var styles={}
var text_layouts={}
var room: ArenaRoom
var arena_layer: Node2D
var base_layer: Node2D
var stage
var arena_size=Vector2.ZERO
var arena_screen=''
const SLOT_COLUMNS=[60,126,192,258,324]
const CARD_UI=preload("res://tavern_assets/premium/card_ui.webp")
const Vfx=preload("res://scripts/tavern_vfx.gd")
const FRAME_SIZE=Vector2(400,597)
const ELEMENT_ORDER=['fire','water','earth','wind','nature']
const UI_CELLS=['cost','heart','attack','armor','fire','water','earth','wind','nature','entry','skull','claws','rune','poison','life','swift','frost','burst','shield','eye','crystal','plus','sword']
const EFFECT_ICONS={'damage':'burst','aoe':'burst','splash':'burst','frost':'frost','blizzard':'frost','heal':'plus','armor':'shield','missiles':'rune','draw':'eye','weaken':'claws','buff':'sword','buff_attack':'sword','destroy':'skull','summon_wolves':'claws','mana':'crystal'}
const ROYAL_ARENA = preload("res://tavern_assets/royal/arena.webp")
const CARD_RATIO=0.67
const UNIT_NORMAL=0
const UNIT_FLASH=1
const UNIT_FROZEN=2
const SPELLS_EXTRA=preload("res://tavern_assets/spells_extra.png")
const CREATURES_EXTRA=preload("res://tavern_assets/creatures_extra.png")
var creatures: Texture2D
var spells: Texture2D
var atlas_cache={}
var nodes={}
var free_art: Array[TextureRect]=[]
var used={}
var unit_shader: Shader
var hit_flash: ShaderMaterial
var layout={}
var hand_views=[]
var unit_views={}
var hero_views=[]
var buttons=[]
var collection_views=[]
# The scene owns these CanvasItems. Only active effects request redraws.
class BaseLayer extends Node2D:
 var owner_view: WeakRef
 var terrain=false

 func _draw() -> void:
  var view=owner_view.get_ref()
  if view==null:return
  if terrain:view.paint_terrain(self)
  else:view.paint_base(self)

class EffectSprite extends Node2D:
 var owner_view: WeakRef
 var record: Dictionary
 var category: StringName

 func _draw() -> void:
  if record.is_empty():return
  var view=owner_view.get_ref()
  if view==null:return
  var previous=view.canvas
  view.canvas=self
  match category:
   &"particle":
    if not view.game.reduced_motion:view.fx.event(record)
   &"remains":
    if not view.game.reduced_motion:view.draw_remains(record)
  view.canvas=previous

# Cache the face of each hand slot. Hover/deal moves the CanvasItem without
# rebuilding text and texture commands. Cooldown indicators stay on the overlay.
class HandFace extends Node2D:
 var owner_view: WeakRef
 var card_id=''
 var card_size=Vector2.ZERO
 var affordable=true
 var cost=0

 func update(hand: Dictionary,can_pay: bool,shown_cost: int) -> void:
  rotation=hand.angle
  position=hand.rect.get_center()-(hand.rect.size/2).rotated(rotation)
  if card_id==hand.id and card_size==hand.rect.size and affordable==can_pay and cost==shown_cost:return
  var view=owner_view.get_ref()
  if view and (card_id!=hand.id or not material):material=view.vfx.card_material(hand.rect.size,hand.id)
  card_id=hand.id
  card_size=hand.rect.size
  affordable=can_pay
  cost=shown_cost
  queue_redraw()

 func _draw() -> void:
  var view=owner_view.get_ref()
  if view==null:return
  var previous=view.canvas
  view.canvas=self
  view.face_cost=cost
  view.paint_card(card_id,Rect2(Vector2.ZERO,card_size),0,Color.WHITE if affordable else Color('8f8a9c'),true)
  view.face_cost=-1
  view.canvas=previous

# The frame and the numbers of a creature are only redrawn when they change.
class UnitFace extends Node2D:
 var owner_view: WeakRef
 var info: Dictionary
 var key=[]
 var base=Vector2.ONE

 func update(next: Dictionary,attack: int) -> void:
  var unit: Dictionary=next.unit
  var rect: Rect2=next.draw_rect
  position=rect.position
  scale=rect.size/next.rect.size
  var now=[unit.id,next.rect.size,attack,int(unit.health),int(unit.max_health),bool(unit.shield)]
  if key==now:return
  key=now
  info=next
  base=next.rect.size
  queue_redraw()

 func _draw() -> void:
  var view=owner_view.get_ref()
  if view==null or info.is_empty():return
  var previous=view.canvas
  view.canvas=self
  view.paint_unit_face(info.unit,base,key[2])
  view.canvas=previous

var face_cost=-1
var unit_faces={}
var slides={}
var last_spots={}
var free_faces: Array[UnitFace]=[]

func unit_face(uid: int) -> UnitFace:
 if unit_faces.has(uid):return unit_faces[uid]
 var face: UnitFace
 if free_faces.is_empty():
  face=UnitFace.new()
  face.owner_view=weakref(self)
  game.art_layer.add_child(face)
 else:face=free_faces.pop_back()
 face.key=[]
 face.show()
 unit_faces[uid]=face
 return face

# After a death or a summon the row closes up smoothly instead of jumping.
func slide_offset(uid: int,side: int,target: float) -> float:
 if game.reduced_motion:
  slides.erase(uid)
  return 0.0
 var shown: float=slides.get(uid,target)
 var waiting=ghosts.any(func(g):return g.age<0.22 and g.get('side',-1)==side)
 if not waiting:shown=lerpf(shown,target,1.0-exp(-slide_delta*13.0))
 if absf(shown-target)<0.5:shown=target
 slides[uid]=shown
 return shown-target

func release_unit_faces() -> void:
 for uid in slides.keys():
  if not unit_views.has(uid):slides.erase(uid)
 for uid in unit_faces.keys():
  if unit_views.has(uid):continue
  unit_faces[uid].hide()
  free_faces.append(unit_faces[uid])
  unit_faces.erase(uid)

var hand_faces: Array[HandFace]=[]

# The card leaves the hand while it flies to the board.
func in_flight(index: int) -> bool:
 return not game.reduced_motion and game.active_actions.any(func(a):return a.side==0 and a.kind=='card' and not a.resolved and a.index==index)

func prepare_hand_faces() -> void:
 for hand in hand_views:
  if hand.index>=hand_faces.size():
   var face=HandFace.new()
   face.owner_view=weakref(self)
   face.z_index=70
   game.art_layer.add_child(face)
   hand_faces.append(face)
  var card=game.cards[hand.id]
  var player=game.rules.players[0]
  hand.full=player.board.size()>=game.rules.MAX_BOARD and (card.kind=='minion' or card.get('effect','')=='summon_wolves')
  var target=card.get('target','none')
  var missing=(target=='enemy_minion' and game.rules.players[1].board.is_empty()) or (target=='friendly_minion' and player.board.is_empty())
  hand.ready=not missing and not hand.full and player.play_delay<=0 and game.rules.card_cost(0,hand.id)<=player.mana
  hand.cost=game.rules.card_cost(0,hand.id)
  hand_faces[hand.index].update(hand,hand.cost<=player.mana,hand.cost)
  hand_faces[hand.index].z_index=105 if float(hand_lifts.get(hand.index,0))>0.15 else 70
 for i in range(hand_faces.size()):
  hand_faces[i].visible=i<hand_views.size() and not (game.drag.get('kind','')=='card' and game.drag.index==i) and not in_flight(i)

var free_effects={&"particle":[],&"remains":[]}
var free_numbers: Array[Label]=[]
# Words are read one or two at a time; the others wait for their turn or are left out.
# Damage, healing and the answers to the player never wait.
const WORDS_AT_ONCE=2
const WORD_PATIENCE=1.0
var waiting_words=[]

func urgent(record: Dictionary) -> bool:
 return record.has('kind') or ['DEFESA','PERFEITA','ATAQUE EVITADO','QUEDA'].any(func(start):return record.text.begins_with(start))

# The same word over a whole row is a single piece of news.
func room_for_words(word: String) -> bool:
 var shown={}
 for number in floats:
  if not urgent(number) and number.age<0.55:shown[number.text]=true
 return shown.has(word) or shown.size()<WORDS_AT_ONCE

func release_words(delta: float) -> void:
 for record in waiting_words:record.waited+=delta
 waiting_words=waiting_words.filter(func(record):return record.waited<WORD_PATIENCE)
 if not waiting_words.is_empty() and room_for_words(waiting_words[0].text):add_number(waiting_words.pop_front())

func add_number(record: Dictionary) -> void:
 if not game.reduced_motion and not urgent(record) and not room_for_words(record.text):
  if not record.has('waited') and waiting_words.size()<4:waiting_words.append(record.merged({'waited':0.0}))
  return
 var label: Label
 if free_numbers.is_empty():
  label=Label.new()
  label.mouse_filter=Control.MOUSE_FILTER_IGNORE
  label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  label.add_theme_font_override('font',game.title_font)
  label.add_theme_constant_override('shadow_offset_x',1)
  label.add_theme_constant_override('shadow_offset_y',1)
  label.z_index=8
  vfx.top.add_child(label)
 else:label=free_numbers.pop_back()
 record.sprite=label
 floats.append(record)
 animate_number(record)
 label.show()

func animate_number(record: Dictionary) -> void:
 if record.has('tween'):record.tween.kill()
 var label: Label=record.sprite
 var font_size=25 if record.text.length()>8 else 34
 var color: Color=record.color
 if record.get('kind','')=='damage':
  var amount: int=record.amount
  # Light digits on a blood-red rim read over fire, ice and dark cards alike.
  if amount>=CRITICAL_DAMAGE:
   font_size=74
   color=Color('ffd23f')
  elif amount>=HEAVY_DAMAGE:
   font_size=62
   color=Color('ffe27a')
  elif amount>=3:font_size=54
  else:font_size=48
 elif record.get('kind','')=='heal':font_size=50
 # Over a creature the words stay inside its own slot, even when a whole row is hit.
 var crowded: bool=record.has('state_of') or record.get('target',{}).has('uid')
 if crowded and record.get('kind','') not in ['damage','heal']:
  var pitch: float=layout.slots[0][1].get_center().x-layout.slots[0][0].get_center().x-8
  var wide: float=game.title_font.get_string_size(record.text,HORIZONTAL_ALIGNMENT_LEFT,-1,40).x/40.0
  font_size=clampi(int(pitch/wide),14,28)
 label.text=record.text
 label.add_theme_font_size_override('font_size',font_size)
 label.add_theme_color_override('font_color',color)
 label.add_theme_color_override('font_shadow_color',Color(0,0,0,0.65) if color.get_luminance()>0.25 else Color.TRANSPARENT)
 label.size=Vector2(280,0)
 label.position=record.position-Vector2(140,65-font_size+game.title_font.get_ascent(font_size))
 label.modulate.a=1.0
 var wound: bool=record.get('kind','')=='damage'
 label.add_theme_constant_override('outline_size',18 if wound else 12)
 label.add_theme_color_override('font_outline_color',Color('8f0d14') if wound else Color('1a0c10'))
 # Step with battle time so hit-stop, animation speed and effect expiry agree.
 var tween=label.create_tween().set_parallel()
 tween.pause()
 tween.tween_property(label,'modulate:a',0.35,0.65).set_delay(0.6)
 if not game.reduced_motion:
  tween.tween_property(label,'position:y',label.position.y-47*1.25,1.25)
  label.pivot_offset=Vector2(140,font_size*0.7)
  label.scale=Vector2.ONE*(1.3 if crowded else 1.75)
  tween.tween_property(label,'scale',Vector2.ONE,0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
 record.tween=tween
 if record.age>0:tween.custom_step(record.age)

func advance_numbers(elapsed: float) -> void:
 for i in range(floats.size()-1,-1,-1):
  var record=floats[i]
  record.age+=elapsed
  if record.age<1.25:
   if elapsed>0:record.tween.custom_step(elapsed)
   continue
  record.tween.kill()
  record.sprite.hide()
  free_numbers.append(record.sprite)
  floats.remove_at(i)


func acquire_effect(active: Array,category: StringName,record: Dictionary) -> void:
 var free: Array=free_effects[category]
 var sprite: EffectSprite
 if free.is_empty():
  sprite=EffectSprite.new()
  sprite.owner_view=weakref(self)
  sprite.category=category
  if category==&"remains":
   sprite.z_index=9
   game.art_layer.add_child(sprite)
  else:
   sprite.z_index=1
   vfx.top.add_child(sprite)
 else:sprite=free.pop_back()
 sprite.record=record
 sprite.material=hit_flash if record.get('hit',false) and not game.reduced_motion else null
 record.sprite=sprite
 active.append(record)
 sprite.visible=not game.reduced_motion
 if sprite.visible:sprite.queue_redraw()

func advance_effects(active: Array,elapsed: float,lifetime: float) -> void:
 for i in range(active.size()-1,-1,-1):
  var record=active[i]
  var sprite: EffectSprite=record.sprite
  record.age+=elapsed
  if sprite.material==hit_flash and (record.age>=HIT_FLASH_SECONDS or game.reduced_motion):
   sprite.material=null
  if record.age>=lifetime:
   active.remove_at(i)
   sprite.hide()
   sprite.record={}
   free_effects[sprite.category].append(sprite)
  else:
   var was_visible=sprite.visible
   sprite.visible=not game.reduced_motion
   if sprite.visible and (elapsed>0 or not was_visible):sprite.queue_redraw()

func reset_effects() -> void:
 stop_motion()
 # Creature numbers restart in every match.
 last_spots.clear()
 slides.clear()
 waiting_words.clear()
 river_left=0.0
 body.clear()
 hero_shown.clear()
 first_blood=false
 banners.clear()
 cutin.clear()
 versus.clear()
 table.reset()
 great_heart.reset()
 life_level=[1.0,1.0]
 life_trail=[1.0,1.0]
 crystals.clear()
 echo_wait.clear()
 known_hand_size=0
 advance_effects(particles,INF,1.15)
 advance_numbers(INF)
 advance_effects(ghosts,INF,1.4)

var ghosts=[]
var particles=[]
var floats=[]

var canvas
var clock=0.0

func _init(owner) -> void:
 game=owner
 room=ArenaRoom.new()
 game.art_layer.add_child(room)
 table=preload('res://scripts/tavern_table.gd').new(self)
 game.art_layer.add_child(table)
 great_heart=preload('res://scripts/tavern_heart.gd').new(self)
 game.art_layer.add_child(great_heart)
 arena_layer=BaseLayer.new()
 arena_layer.owner_view=weakref(self)
 arena_layer.terrain=true
 game.art_layer.add_child(arena_layer)
 stage=load("res://scripts/tavern_stage.gd").new(self)
 game.art_layer.add_child(stage)
 base_layer=BaseLayer.new()
 base_layer.owner_view=weakref(self)
 game.art_layer.add_child(base_layer)
 fx=preload("res://scripts/tavern_fx.gd").new(self)
 vfx=Vfx.new(self)
 body=preload('res://scripts/tavern_body.gd').new(self)
 creatures=load('res://tavern_assets/creatures.png'); spells=load('res://tavern_assets/spells.png')
 var white_shader=Shader.new()
 white_shader.code="shader_type canvas_item; void fragment(){ COLOR.rgb=vec3(1.0); }"
 hit_flash=ShaderMaterial.new()
 hit_flash.shader=white_shader
 unit_shader=Shader.new()
 unit_shader.code="""
 shader_type canvas_item;
 uniform vec2 card_size;
 uniform float radius;
 uniform int effect;
 uniform float breath_phase = -1.0;
 varying vec2 card_pixel;
 void vertex() {
  card_pixel = VERTEX;
  if (breath_phase >= 0.0) {
   float height = clamp(1.0 - VERTEX.y / max(card_size.y, 1.0), 0.0, 1.0);
   float cycle = TIME * 2.4 + breath_phase;
   VERTEX.y -= height * sin(cycle) * card_size.y * 0.022;
   VERTEX.x += height * sin(cycle + height * 2.0) * card_size.x * 0.018;
  }
 }
 void fragment() {
  vec2 q=abs(card_pixel-card_size*0.5)-card_size*0.5+vec2(radius);
  float d=length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-radius;
  COLOR.a*=1.0-smoothstep(-0.8,0.8,d);
  if (effect==1) COLOR.rgb=mix(COLOR.rgb,vec3(1.0,0.96,0.90),0.62);
  if (effect==2) {
   float gray=dot(COLOR.rgb,vec3(0.299,0.587,0.114));
   COLOR.rgb=mix(COLOR.rgb,gray*vec3(0.82,0.96,1.13),0.93);
  }
 }
 """
 var ribbon=CutinLayer.new()
 ribbon.owner_view=weakref(self)
 ribbon.z_index=20
 game.overlay.add_child(ribbon)

func slice(texture: Texture2D,index: int,columns: int,rows: int) -> AtlasTexture:
 # Paintings 25 and up are on the second sheet, in one line.
 if texture==spells and index>=16:return slice(SPELLS_EXTRA,index-16,1,1)
 if texture==creatures and index>=25:return slice(CREATURES_EXTRA,index-25,3,1)
 if not atlas_cache.has(texture):atlas_cache[texture]={}
 var cache: Dictionary=atlas_cache[texture]
 var key=Vector3i(index,columns,rows)
 if not cache.has(key):
  var at=AtlasTexture.new(); at.atlas=texture
  var cell=texture.get_size()/Vector2(columns,rows)
  at.region=Rect2(Vector2(index%columns,index/columns)*cell+Vector2(1,1),cell-Vector2(2,2))
  cache[key]=at
 return cache[key]

func art(key: String,texture: Texture2D,rect: Rect2,tint: Color,z: int,flash: ShaderMaterial=null,card_effect=-1,breath_phase=-1.0) -> void:
 used[key]=true
 if not nodes.has(key):
  var fresh: TextureRect
  if free_art.is_empty():
   fresh=TextureRect.new()
   fresh.mouse_filter=Control.MOUSE_FILTER_IGNORE
   fresh.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
   fresh.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
   game.art_layer.add_child(fresh)
  else:
   fresh=free_art.pop_back()
   game.art_layer.move_child(fresh,-1)
   fresh.show()
  nodes[key]=fresh
 var node=nodes[key]
 node.texture=texture; node.position=rect.position; node.size=rect.size; node.rotation=0.0; node.modulate=tint; node.z_index=z
 if card_effect<0:
  node.material=flash
  return
 if not node.material or node.material.shader!=unit_shader:
  node.material=ShaderMaterial.new()
  node.material.shader=unit_shader
 node.material.set_shader_parameter('card_size',rect.size)
 node.material.set_shader_parameter('radius',card_radius(rect))
 node.material.set_shader_parameter('effect',card_effect)
 node.material.set_shader_parameter('breath_phase',breath_phase)

func tick(delta: float) -> void:
 room.configure(game.logical_size,game.arena_theme,game.portrait,game.screen=='battle')
 room.advance(delta,game.environment_lean(),game.reduced_motion,clock)
 table.advance(delta*game.speed)
 advance_call(delta)
 var lit=game.screen=='battle' and not game.reduced_motion
 if lit and torches.is_empty():
  for i in range(2):torches.append(emitter(5,true))
 for i in range(torches.size()):
  var torch=torches[i]
  torch.position=room.torch_position(i)
  torch.color=ArenaRoom.THEMES[game.arena_theme].torch
  var flame: float=stage.torch_power[i]
  if flame>1.05:torch.color=torch.color.lightened(0.25)
  torch.color.a=clampf(flame,0,1)
  torch.scale=Vector2.ONE*clampf(flame,0.4,2.3)
  # Upright, the great heart stands in front of the torches.
  torch.visible=lit and flame>0.06 and not layout.get('great_heart',Rect2()).grow(12).has_point(torch.position)
  torch.emitting=torch.visible
 vfx.tick(delta*game.speed)
 body.advance(delta*game.speed)
 advance_river(delta*game.speed)
 stage.tick(delta*game.speed)
 room.torch_power=stage.torch_power
 if not reveal.is_empty():
  reveal.age+=delta
  if reveal.age>=REVEAL_SECONDS:reveal.clear()
 if not banners.is_empty():
  banner_left-=delta
  if banner_left<=0:
   banners.pop_front()
   banner_left=1.3
 result_time+=delta
 if not versus.is_empty():
  versus.age+=delta
  if versus.age>=VERSUS_SECONDS:versus.clear()
 for crystal in crystals:crystal.age+=delta*game.speed
 crystals=crystals.filter(func(crystal):return crystal.age<0.42)
 breathe_auras(delta*game.speed)
 if not cutin.is_empty():
  cutin.age+=delta
  if cutin.age>=CUTIN_SECONDS:cutin.clear()
 for effect in scenery:effect.age+=delta*game.speed
 scenery=scenery.filter(func(effect):return effect.age<2.4)
 frame_delta+=delta
 clock+=delta
 for point in pointer_trail:point.age+=delta
 pointer_trail=pointer_trail.filter(func(point):return point.age<0.4)
 if not game.reduced_motion and game.drag.get('kind','')=='card':
  if pointer_trail.is_empty() or pointer_trail[-1].position.distance_to(game.pointer)>8:
   pointer_trail.append({'position':game.pointer,'id':game.drag.id,'age':0.0})
   if pointer_trail.size()>18:pointer_trail.pop_front()
 advance_effects(particles,delta*game.speed,1.15)
 advance_numbers(delta*game.speed)
 release_words(delta*game.speed)
 advance_effects(ghosts,delta*game.speed,1.4)

func geometry() -> void:
 var w=game.logical_size.x; var h=game.logical_size.y; var mobile=game.portrait
 layout={'w':w,'h':h,'mobile':mobile}
 # Nobody sits at the table: the free cloth of each half is the target and takes the blow.
 layout.enemy_hero=Rect2(w*0.17,h*0.146,w*0.66,h*0.108)
 layout.player_hero=Rect2(w*0.335,h*0.628,w*0.33,h*0.078)
 # The great heart keeps its shape: it takes all the height above the creatures, or all the
 # width between the name of the rival and the corner buttons. Its wings go on to both borders.
 var heart_shape=preload('res://scripts/tavern_heart.gd').SHAPE
 var heart_height=minf(h*0.208,w*0.50/heart_shape)
 layout.great_heart=Rect2(w/2-heart_height*heart_shape/2,h*0.248-heart_height,heart_height*heart_shape,heart_height)
 layout.great_wings=Rect2(w*0.075,h*0.140,w*0.85,h*0.118)
 # The heart of each half: between the two sockets below, between the torches above.
 layout.life=[Vector2(w*0.5,h*(0.664 if mobile else 0.698)),layout.great_heart.position+layout.great_heart.size*Vector2(0.5,0.43)]
 layout.life_scale=[minf(w/941.0,h/1672.0) if mobile else h*0.00090,minf(w/941.0,h/1672.0) if mobile else h*0.00105]
 # Coordinates measured on a 384 x 512 reference of the painted arena.
 var arena_scale=Vector2(w/384.0,h/512.0)
 layout.slot_sizes=[]
 layout.slots=[[],[]]
 layout.player_row=282*arena_scale.y
 layout.enemy_row=170.5*arena_scale.y
 for side in range(2):
  var slot_height=minf(62*arena_scale.x/0.66,69*arena_scale.y)
  var size=Vector2(minf(62*arena_scale.x,slot_height*1.30),slot_height)
  layout.slot_sizes.append(size)
  for x in SLOT_COLUMNS:
   var center=Vector2(x*arena_scale.x,layout.player_row if side==0 else layout.enemy_row)
   layout.slots[side].append(Rect2(center-size/2,size))
 layout.player_drop=Rect2(w*0.045,h*0.468,w*0.91,h*0.24)
 layout.board_zone=Rect2(w*0.035,h*0.15,w*0.93,h*0.57)
 # The two painted sockets beside the player's portrait hold the power and the next card.
 var power_size=minf(w*0.115,h*0.092)
 layout.power=Rect2(Vector2(w*0.747,h*0.670)-Vector2.ONE*power_size/2,Vector2.ONE*power_size)
 layout.next_card=Rect2(w*0.253-w*0.049,h*0.670-minf(w*0.049/CARD_RATIO,h*0.047),w*0.098,minf(w*0.098/CARD_RATIO,h*0.094))
 var gear_size=clampf(w*0.066,44,58)
 layout.settings=Rect2(w*0.986-gear_size,h*0.011,gear_size,gear_size)
 var previous_hand=hand_views
 hand_views=[]; unit_views={}; hero_views=[]; buttons=[]; collection_views=[]
 if game.screen!='battle': return
 var state=game.rules
 for side in range(2):
  hero_views.append({'side':side,'hero':true,'rect':layout.player_hero if side==0 else layout.enemy_hero})
  var list: Array=state.players[side].board
  var first_slot=floori((state.MAX_BOARD-list.size())/2.0)
  for i in range(list.size()):
   var column=first_slot+i
   var uid=int(list[i].uid)
   unit_views[uid]={'side':side,'uid':uid,'rect':layout.slots[side][column],'unit':list[i]}
 var hand: Array=state.players[0].hand
 if hand.size()!=known_hand_size and known_hand_size>0 and not game.reduced_motion:
  reflow_from=previous_hand.map(func(h):return h.base_rect.get_center().x)
  if reflow:reflow.kill()
  reflow_progress=0
  reflow=game.create_tween()
  reflow.tween_property(self,"reflow_progress",1.0,0.24).set_trans(Tween.TRANS_SINE)
  if game.panel=='pause':reflow.pause()
 if hand.size()>known_hand_size and not game.reduced_motion:
  deal_started.resize(hand.size())
  for index in range(known_hand_size,hand.size()):
   deal_started[index]=clock+0.045*(index-known_hand_size)
 elif hand.size()==known_hand_size and previous_hand.size()==hand.size() and not game.reduced_motion:
  # The card that takes the place of the one just played comes from the pile too.
  deal_started.resize(hand.size())
  for index in range(hand.size()):
   if previous_hand[index].id!=hand[index]:deal_started[index]=clock
 known_hand_size=hand.size()
 var frame_ratio=CARD_RATIO
 var width=minf(w*0.95/maxi(1,hand.size()),h*0.190*frame_ratio)
 var size=Vector2(width,width/frame_ratio)
 var spacing=minf(size.x*1.025,(w*0.98-size.x)/maxi(1,hand.size()-1))
 for i in range(hand.size()):
  var f=i-(hand.size()-1)/2.0
  var center=Vector2(w/2+f*spacing,h*0.851)
  if i<reflow_from.size():center.x=lerpf(reflow_from[i],center.x,reflow_progress)
  var angle=0.0 if game.reduced_motion else f*0.035
  var base_rect=Rect2(center-size/2,size)
  var lifted=game.selected_card==i or game.hover_card==i or (game.press.get('kind','')=='card' and int(game.press.get('index',-1))==i)
  var lift=move_toward(float(hand_lifts.get(i,0)),1.0 if lifted and game.drag.is_empty() else 0.0,frame_delta*9)
  if game.reduced_motion:lift=0
  hand_lifts[i]=lift
  # With a mouse the card under the pointer grows until its rule is readable.
  var growth=0.42 if mobile else 1.0 if game.hover_card==i and game.selected_card!=i else 0.30
  hand_growth[i]=lerpf(float(hand_growth.get(i,growth)),growth,1.0-exp(-frame_delta*16.0))
  var zoomed=size*(1+hand_growth[i]*lift)
  center.y-=((zoomed.y-size.y)*0.5+(26 if mobile else 60))*lift
  center.x=clampf(center.x,lerpf(center.x,zoomed.x/2+4,lift),lerpf(center.x,w-zoomed.x/2-4,lift))
  if not game.reduced_motion and i<deal_started.size() and deal_started[i]!=null:
   var travel=smoothstep(0,0.30,clock-float(deal_started[i]))
   center=layout.next_card.get_center().lerp(center,travel)-Vector2(0,sin(travel*PI)*h*0.03)
   zoomed*=lerpf(minf(0.9,layout.next_card.size.x/size.x),1.0,travel)
   angle-=(1.0-travel)*0.22
   if travel>=1:deal_started[i]=null
  angle*=1-lift*0.8
  hand_views.append({'index':i,'id':hand[i],'rect':Rect2(center-zoomed/2,zoomed),'base_rect':base_rect,'angle':angle})

func button(id: String,rect: Rect2,label: String,enabled=true,primary=false) -> void:
 buttons.append({'id':id,'rect':rect,'label':label,'enabled':enabled,'primary':primary})

func held_card_rect() -> Rect2:
 # Away from the hand the card shrinks, so the board and the target stay visible.
 var size=Vector2(178,267)*lerpf(0.62,1.12,smoothstep(0.64,0.80,game.pointer.y/layout.h))
 var offset=Vector2(44 if game.pointer.x<layout.w*0.5 else -size.x-44,-size.y*0.85)
 return Rect2(game.pointer+offset,size)

func prepare() -> void:
 used={}; geometry()
 vfx.advance(frame_delta*game.speed)
 slide_delta=frame_delta
 frame_delta=0.0
 room.configure(game.logical_size,game.arena_theme,game.portrait,game.screen=='battle')
 room.visible=game.screen=='battle'
 if arena_size!=game.logical_size or arena_screen!=game.screen:
  arena_size=game.logical_size
  arena_screen=game.screen
  arena_layer.queue_redraw()
 base_layer.queue_redraw()
 prepare_hand_faces()
 release_unit_faces()
 if game.screen=='battle':
  var state=game.rules
  var mana: int=state.players[0].mana
  if observed_match==game.match_serial and mana>previous_mana and not game.reduced_motion:
   energy_pulse_end=clock+0.6
   burst(energy_bar().get_center(),GOLD)
  previous_mana=mana
  for uid in unit_views:
   var info=unit_views[uid]; var rect: Rect2=info.rect
   rect.position.x+=slide_offset(uid,info.side,rect.position.x)
   rect.position+=body.offset(uid)
   var opacity=1.0
   var attacking=false
   var height=0.0
   var lean=0.0
   for action in game.active_actions:
    if action.kind!='attack' or action.get('uid',-1)!=uid:continue
    attacking=true
    var attack_time=visual_action_age(action)
    var u=attack_time/float(action.impact)
    if game.reduced_motion:continue
    var windup=smoothstep(0.0,0.26,u)*(1.0-smoothstep(0.37,0.63,u))
    var advance=smoothstep(0.42,1.0,u)*(1.0-smoothstep(1.0,2.1,u))
    var pose: Dictionary=vfx.signs.pose(str(info.unit.id),rect,action,attack_time)
    var body=stretch(rect,advance*0.20-windup*0.24)
    rect=Rect2(pose.at-body.size*pose.scale/2,body.size*pose.scale)
    opacity=pose.alpha
    # Leans back to take the run and forward into the blow.
    lean=(advance*0.13-windup*0.09)*(-1.0 if action.destination.x<action.origin.x else 1.0)
    height=clampf(advance*0.75+(pose.scale-1.0)*2.0,0.0,1.0)*opacity
    leave_echo(uid,str(info.unit.id),rect,u)
   # The rival's creature trembles while it takes aim.
   if int(game.rival_intent.get('uid',-1))==uid and not game.reduced_motion:rect.position+=Vector2(sin(clock*46)*2.6,6.0*sin(clock*9))
   var spawn={}
   var hit={}
   var ice_age=INF
   for effect in particles:
    if spawn.is_empty() and effect.kind=='summon' and effect.uid==uid:spawn=effect
    if int(effect.get('target',{}).get('uid',-1))!=uid:continue
    if effect.kind in ['damage','shield_break'] and effect.age<HIT_RECOIL_SECONDS:hit=effect
    if effect.kind=='freeze':ice_age=effect.age
   if not spawn.is_empty() and not game.reduced_motion:
    rect=body.landing(rect,spawn.age,bool(game.cards[info.unit.id].get('token',false)))
   var showing_hit=not hit.is_empty() and not game.reduced_motion
   if showing_hit:
    var recovery=clampf(hit.age/HIT_RECOIL_SECONDS,0,1)
    rect=impact_stretch(rect,recovery)
    var way: Vector2=hit.get('way',Vector2.ZERO)
    if way==Vector2.ZERO:way=Vector2(0,1 if info.side==0 else -1)
    # Thrown at once along the blow, back to the slot without haste.
    rect.position+=way*clampf(6.0+hit.amount*3.2,8,34)*sin(PI*pow(recovery,0.45))
   info.draw_rect=rect
   info.height=height
   info.ice_growth=smoothstep(0.0,0.34,ice_age)
   var tint=Color(1,0.6,0.5,opacity) if showing_hit and hit.kind=='damage' else Color(1,1,1,opacity)
   # A creature that has just landed still carries the light of its card.
   if not spawn.is_empty() and not game.reduced_motion:tint=Color(1,1,1,opacity).lerp(Color(1.9,1.8,1.6,opacity),pow(1.0-clampf(spawn.age/0.24,0,1),2))
   var effect=UNIT_FROZEN if fx.frozen(info.unit) else UNIT_NORMAL
   if showing_hit and hit.age<HIT_FLASH_SECONDS:effect=UNIT_FLASH
   var breathing=-1.0 if game.reduced_motion or attacking or effect!=UNIT_NORMAL else fmod(uid*1.7,TAU)
   # Portrait and frame share a depth step, so a lunging creature covers the others whole.
   var depth=60 if attacking else 10+2*(unit_views.keys().find(uid))
   art('unit'+str(uid),slice(creatures,int(game.cards[info.unit.id].art),5,5),rect,tint,depth,null,effect,breathing)
   var tilt: float=0.0 if game.reduced_motion else body.tilt(uid)+lean
   nodes['unit'+str(uid)].pivot_offset=rect.size/2
   nodes['unit'+str(uid)].rotation=tilt
   var face=unit_face(uid)
   face.z_index=depth+1
   face.modulate.a=opacity
   last_spots[uid]=rect.get_center()
   face.update(info,state.effective_attack(info.side,info.unit))
   face.rotation=tilt
   face.position=rect.get_center()-(rect.size/2).rotated(tilt)
  var rival_plate=Rect2(layout.w*0.012,layout.h*0.01,layout.w*0.202,layout.h*0.078)
  button('opponent_tip',rival_plate,'')
  button('settings',layout.settings,'⚙')
  var tool_size: Vector2=layout.settings.size
  var step: float=tool_size.x+10
  button('help',Rect2(layout.settings.position+Vector2(-step,step),tool_size),'?')
  if not state.done and game.panel.is_empty():
   button('pause',Rect2(layout.settings.position-Vector2(step,0),tool_size),'Pausa')
   button('emotes',Rect2(layout.settings.position+Vector2(0,step),tool_size),'Emotes')
   if game.emotes_open:
    for i in range(game.EMOTES.size()):
     button('emote_%d'%i,Rect2(layout.w-202,layout.settings.end.y+step+8+i*52,192,48),game.EMOTES[i])
  if state.solar_ready() and not game.target_locked({'side':1,'hero':true}):
   button('solar',energy_bar().grow_individual(0,5,0,5),'Lançar Erupção Solar')
  if game.selected_card>=0 and not game.card_locked(0,game.selected_card) and not state.done:
   var exchange_rect=Rect2(layout.w*0.5-108,layout.h*0.448-22,216,44)
   button('exchange',exchange_rect,'Trocar · 1 energia',state.players[0].mana>=1 and not state.players[0].deck.is_empty())
  button('combo',combo_rect(),'Combo')
  button('clock',clock_rect(),'')
  button('power',layout.power,'1 DANO\n2 ENERGIA',not game.power_locked(0,'power') and not state.players[0].power_used and state.players[0].mana>=2)
 elif game.screen=='home': prepare_home()
 elif game.screen=='collection': prepare_collection()
 if game.panel=='settings':
  var rect=panel_rect()
  button('mute',Rect2(rect.position+Vector2(45,105),Vector2(rect.size.x-90,55)),'SOM LIGADO' if game.sound_on else 'SOM DESLIGADO')
  button('speed',Rect2(rect.position+Vector2(45,169),Vector2(rect.size.x-90,55)),'VELOCIDADE DAS ANIMAÇÕES\n×'+str(game.speed))
  button('motion',Rect2(rect.position+Vector2(45,297),Vector2(rect.size.x-90,55)),'REDUZIR MOVIMENTO · '+('SIM' if game.reduced_motion else 'NÃO'))
  button('credits',Rect2(rect.position+Vector2(45,233),Vector2(rect.size.x-90,55)),'CRÉDITOS E LICENÇAS')
  button('theme',Rect2(rect.position+Vector2(45,361),Vector2(rect.size.x-90,55)),'TEMA · '+ArenaRoom.THEMES[game.arena_theme].name.to_upper())
  if game.screen=='home':
   button('difficulty',Rect2(rect.position+Vector2(45,425),Vector2(rect.size.x-90,55)),'IA · '+game.rules.AI_LEVELS[game.difficulty].name)
  if game.tilt_available:
   var label='INCLINAÇÃO · '+('SIM' if game.tilt_enabled else 'NÃO')
   var tilt_y=489 if game.screen=='home' else 425
   button('tilt',Rect2(rect.position+Vector2(45,tilt_y),Vector2(rect.size.x-90,55)),label,not game.reduced_motion)
  if game.screen=='home' and OS.has_feature('web'):
   button('backup',Rect2(rect.position+Vector2(45,553 if game.tilt_available else 489),Vector2(rect.size.x-90,55)),'COPIAR OU RESTAURAR PERFIL')
  if game.screen=='home' and game.cloud.available():
   button('cloud',Rect2(rect.position+Vector2(45,489+64*(int(game.tilt_available)+int(OS.has_feature('web')))),Vector2(rect.size.x-90,55)),'PROGRESSO NA NUVEM' if game.cloud.signed_in() else 'SALVAR NA NUVEM',true,not game.cloud.conflict.is_empty())
  button('close',Rect2(rect.position+Vector2(rect.size.x-58,14),Vector2(42,42)),'×')
 if game.panel=='campaign':
  var rect=panel_rect()
  button('close',Rect2(rect.position+Vector2(rect.size.x-58,14),Vector2(42,42)),'×')
  button('road_previous',Rect2(rect.position+Vector2(28,82),Vector2(64,50)),'‹',game.campaign_road>0)
  button('road_next',Rect2(rect.position+Vector2(rect.size.x-92,82),Vector2(64,50)),'›',game.campaign_road<Rules.CAMPAIGN_ROADS.size()-1)
  for row in range(4):
   var stage: int=game.campaign_road*4+row
   var cleared: int=game.profile.campaign
   var label='REPETIR' if stage<cleared else 'DUELAR' if stage==cleared else 'FECHADO'
   button('stage_'+str(stage),Rect2(campaign_row(row).position+Vector2(campaign_row(row).size.x-136,38),Vector2(122,54)),label,stage<=cleared,stage==cleared)
 if game.panel in HOME_PANELS:
  var rect=panel_rect()
  button('close',Rect2(rect.position+Vector2(rect.size.x-58,14),Vector2(42,42)),'×')
  if game.panel in ['shop','rewards']:
   for tier in range(3):
    var buying=game.panel=='shop'
    var label='COMPRAR %s · %d MOEDAS'%[game.CHEST_NAMES[tier].to_upper(),game.CHEST_PRICES[tier]] if buying else 'ABRIR %s · %d'%[game.CHEST_NAMES[tier].to_upper(),game.profile.chests[tier]]
    var enabled=game.profile.coins>=game.CHEST_PRICES[tier] if buying else game.profile.chests[tier]>0
    button(('buy_' if buying else 'open_')+str(tier),Rect2(rect.position+Vector2(45,176+tier*63),Vector2(rect.size.x-90,55)),label,enabled,true)
  if game.panel=='missions':
   for index in range(3):
    var daily: Dictionary=game.profile.daily
    var complete=int(daily.progress[index])>=game.DAILY_GOALS[index]
    var label='RESGATADO' if daily.claimed[index] else 'RESGATAR' if complete else 'PENDENTE'
    button('claim_'+str(index),Rect2(rect.position+Vector2(361,119+index*103),Vector2(165,48)),label,complete and not daily.claimed[index],true)
 if game.panel=='chest_reveal':
  var rect=panel_rect()
  button('close_chest',Rect2(rect.position+Vector2(55,355),Vector2(rect.size.x-110,55)),'CONTINUAR',game.reduced_motion or game.chest_time>=0.65,true)
 if game.panel=='credits':
  button('licenses',Rect2(panel_rect().position+Vector2(45,560),Vector2(panel_rect().size.x-90,55)),'LICENÇAS COMPLETAS')
  button('close',Rect2(panel_rect().position+Vector2(panel_rect().size.x-58,14),Vector2(42,42)),'×')
 if game.panel=='pause':
  var r=panel_rect()
  button('resume',Rect2(r.position+Vector2(55,105),Vector2(r.size.x-110,60)),'CONTINUAR',true,true)
  button('surrender',Rect2(r.position+Vector2(55,190),Vector2(r.size.x-110,60)),'TOQUE DE NOVO PARA DESISTIR' if game.surrender_armed else 'DESISTIR DO DUELO')
 if game.panel=='result':
  var plates: Dictionary=result_layout().plates
  # Taps wait for the buttons to appear, so a last battle tap does not skip the screen.
  var open=game.reduced_motion or result_time>=RESULT_BUTTONS_AT
  if plates.has('chest'):button('chests',plates.chest.rect,'BAÚ '+game.CHEST_NAMES[game.chest_reward].to_upper()+' · VER RECOMPENSAS',open)
  button('home',plates.home.rect,'VOLTAR À CAMPANHA' if game.campaign_stage>=0 else 'VOLTAR AO INÍCIO',open,true)
 for key in nodes.keys():
  if used.has(key):continue
  var stale: TextureRect=nodes[key]
  nodes.erase(key)
  if free_art.size()>=24:stale.queue_free()
  else:
   stale.hide()
   stale.texture=null
   free_art.append(stale)

# The picture breaks like glass from the point that was hit. Each body has its own cracks.
func break_lines(seed_: int) -> Array:
 var dice=RandomNumberGenerator.new()
 dice.seed=seed_
 var heart=Vector2(dice.randf_range(0.34,0.66),dice.randf_range(0.34,0.66))
 var rim=[]
 for side in range(4):
  var from=[Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)][side]
  var to=[Vector2(1,0),Vector2(1,1),Vector2(0,1),Vector2(0,0)][side]
  rim.append(from)
  rim.append(from.lerp(to,dice.randf_range(0.30,0.70)))
 var middle=rim.map(func(point):return heart.lerp(point,dice.randf_range(0.34,0.66)))
 var pieces=[]
 for k in range(rim.size()):
  var after=(k+1)%rim.size()
  pieces.append(PackedVector2Array([heart,middle[k],middle[after]]))
  pieces.append(PackedVector2Array([middle[k],rim[k],rim[after],middle[after]]))
 return pieces

func draw_remains(g: Dictionary) -> void:
 var t=clampf(float(g.age)/1.4,0,1)
 var base=slice(creatures,int(game.cards[g.id].art),5,5)
 var element=str(g.get('fx',g.get('element','earth')))
 if not g.has('pieces'):g.pieces=break_lines(int(game.cards[g.id].art)*31+int(g.uid))
 # For an instant the broken card holds together; then the pieces leave.
 var loose=clampf((t-0.07)/0.93,0,1)
 var open=smoothstep(0.0,0.07,t)
 var sheet_size: Vector2=base.atlas.get_size()
 var glow=element_color(element).lightened(0.55)
 var push=Vector2(g.get('way',Vector2.ZERO))*95*(1-pow(1-loose,3))
 var middle: Vector2=g.rect.get_center()
 for part in range(g.pieces.size()):
  var piece: PackedVector2Array=g.pieces[part]
  var center=Vector2.ZERO
  for point in piece:center+=point
  center/=piece.size()
  var direction=(center-Vector2(0.5,0.55)).normalized()
  var spot: Vector2=g.rect.position+center*g.rect.size+direction*3.0*open
  var spin=loose*(1.6 if part%2==0 else -1.6)*(0.5+0.14*(part%5))
  var tint=Color.WHITE
  if element=='fire':
   spot+=Vector2(sin(part*3+loose*6)*loose*26,-loose*(50+part*6))
   tint=Color('ffc17d').lerp(Color('342326'),loose)
  elif element=='ice':
   spot+=direction*loose*125+Vector2(0,loose*loose*110)
   tint=Color('b9efff')
  elif element in ['dark','arcane']:
   spot=spot.lerp(middle,loose)+Vector2.from_angle(part*2.4+loose*5)*loose*22
   tint=Color('c4a0ff')
  else:
   spot+=direction*loose*95+Vector2(0,loose*loose*130)
   tint=Color.WHITE.lerp(glow,0.45)
  spot+=push
  tint.a=1.0-loose*loose
  var shrink=(1.0-loose*0.55)*(1.0-0.03*open)
  var points=PackedVector2Array()
  var uvs=PackedVector2Array()
  var colors=PackedColorArray()
  for point in piece:
   points.append(spot+((point-center)*g.rect.size*shrink).rotated(spin))
   uvs.append((base.region.position+point*base.region.size)/sheet_size)
   colors.append(tint)
  canvas.draw_primitive(points,colors,uvs,base.atlas)
  points.append(points[0])
  canvas.draw_polyline(points,Color(glow,0.95*pow(1.0-loose,2)),2.0,true)

func home_art_rect() -> Rect2:
 var source_size=HOME_ART.get_size()
 var viewport: Vector2=game.size
 if viewport.y>=viewport.x*source_size.y/source_size.x:
  return Rect2(Vector2.ZERO,viewport)
 var usable: Vector2=viewport-game.safe_origin-game.safe_margin
 var factor=minf(usable.x/source_size.x,usable.y/source_size.y)
 var display=source_size*maxf(0,factor)
 return Rect2(game.safe_origin+(usable-display)/2.0,display)

func vertical_art_stretch(extra_height: float,bands: Array) -> float:
 var total=0.0
 for band in bands:total+=band.y-band.x
 return maxf(0,extra_height)/total

func vertical_art_y(y: float,scale_factor: float,stretch: float,bands: Array) -> float:
 var result=y*scale_factor
 for band in bands:result+=clampf(y-band.x,0,band.y-band.x)*stretch
 return result

# Screen place of a rectangle of the home painting.
func home_spot(source: Rect2) -> Rect2:
 var artwork=home_art_rect()
 var factor=artwork.size.x/HOME_ART.get_width()
 var stretch=vertical_art_stretch(artwork.size.y-HOME_ART.get_height()*factor,HOME_STRETCH_BANDS)
 var top=vertical_art_y(source.position.y,factor,stretch,HOME_STRETCH_BANDS)
 var bottom=vertical_art_y(source.end.y,factor,stretch,HOME_STRETCH_BANDS)
 return Rect2(artwork.position+Vector2(source.position.x*factor,top),Vector2(source.size.x*factor,bottom-top))

func prepare_home() -> void:
 if not game.panel.is_empty():return
 for item in HOME_BUTTONS:button(item[0],game.board_transform.affine_inverse()*home_spot(item[2]),item[1])

# Labels are written at screen resolution, between the painted icon and the end of the button.
func paint_home_labels(layer: CanvasItem) -> void:
 for item in HOME_BUTTONS:
  var source: Rect2=item[2]
  var main: bool=item[0]=='start'
  var area=home_spot(Rect2(408,source.position.y,272,source.size.y))
  var factor=area.size.x/272.0
  var font: Font=game.title_font
  var font_size=maxi(8,int((42 if main else 30)*factor))
  var wide=font.get_string_size(item[1],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
  if wide>area.size.x:font_size=int(font_size*area.size.x/wide)
  var at=Vector2(area.position.x-2,area.get_center().y+(font.get_ascent(font_size)-font.get_descent(font_size))/2.0)
  layer.draw_string_outline(font,at+Vector2(0,2.5*factor),item[1],HORIZONTAL_ALIGNMENT_CENTER,area.size.x+4,font_size,maxi(2,int(7*factor)),Color('5a2a06') if main else Color('0b0712'))
  layer.draw_string(font,at,item[1],HORIZONTAL_ALIGNMENT_CENTER,area.size.x+4,font_size,Color('fff4d6') if main else Color('f6e3bd'))

func paint_home_background(layer: CanvasItem) -> void:
 var artwork=home_art_rect()
 if artwork.size.x<=0 or artwork.size.y<=0:return
 var viewport: Vector2=game.size
 if artwork.size!=viewport:
  var fill=maxf(viewport.x/HOME_PORTAL.get_width(),viewport.y/HOME_PORTAL.get_height())
  var background=HOME_PORTAL.get_size()*fill
  layer.draw_texture_rect(HOME_PORTAL,Rect2((viewport-background)/2,background),false,Color(0.29,0.31,0.42))
 paint_vertical_art(layer,HOME_ART,artwork,HOME_STRETCH_BANDS)
 paint_home_labels(layer)

func paint_vertical_art(layer: CanvasItem,texture: Texture2D,artwork: Rect2,bands: Array) -> void:
 var factor=artwork.size.x/texture.get_width()
 var stretch=vertical_art_stretch(artwork.size.y-texture.get_height()*factor,bands)
 if is_zero_approx(stretch):
  layer.draw_texture_rect(texture,artwork,false)
  return
 var edges=[0.0]
 for band in bands:edges.append_array([band.x,band.y])
 edges.append(float(texture.get_height()))
 for i in range(edges.size()-1):
  var top=vertical_art_y(edges[i],factor,stretch,bands)
  var bottom=vertical_art_y(edges[i+1],factor,stretch,bands)
  var source=Rect2(0,edges[i],texture.get_width(),edges[i+1]-edges[i])
  var destination=Rect2(artwork.position+Vector2(0,top),Vector2(artwork.size.x,bottom-top))
  layer.draw_texture_rect_region(texture,destination,source,Color.WHITE,false,false)

func prepare_collection() -> void:
 var ids: Array=game.collectible_ids()
 var columns=4 if game.portrait else 6
 var wide=minf(layout.w,1390.0)
 var gap=minf(16.0,wide*0.017)
 var action_height=minf(44.0,layout.h*0.036)
 var row_gap=minf(21.0,layout.h*0.016)
 var grid_top=layout.h*(0.24 if game.portrait else 0.234)
 var grid_bottom=layout.h*0.866 if game.portrait else layout.h*0.867
 # Tall phones show as many rows as fit at the full card width.
 var full_height=(wide*0.89-gap*(columns-1))/columns/CARD_RATIO+action_height+3+row_gap
 var rows=clampi(floori((grid_bottom-grid_top+row_gap)/full_height),2,4) if game.portrait else 2
 var page_size=columns*rows
 var last_page=maxi(0,ceili(float(ids.size())/page_size)-1)
 game.collection_page=clampi(game.collection_page,0,last_page)
 var w: float=layout.w
 var h: float=layout.h
 var offset=(w-wide)/2
 var header_height=minf(116.0,h*0.114)
 var nav_width=minf(182.0,wide*0.194)
 var nav_height=header_height*0.48
 var nav_y=h*0.024+(header_height-nav_height)/2
 var labels=['TODAS','CRIATURAS','FEITIÇOS']
 button('home',Rect2(offset+wide*0.042,nav_y,nav_width,nav_height),'VOLTAR')
 button('filter',Rect2(offset+wide*0.958-nav_width,nav_y,nav_width,nav_height),labels[game.collection_filter])
 var footer_y=h*0.906
 var footer_height=minf(62.0,h*0.055)
 button('previous',Rect2(offset+wide*0.041,footer_y,wide*0.223,footer_height),'ANTERIOR',game.collection_page>0)
 button('next',Rect2(offset+wide*0.736,footer_y,wide*0.223,footer_height),'PRÓXIMA',game.collection_page<last_page)
 button('reset_deck',Rect2(w/2-wide*0.21,footer_y-footer_height*0.08,wide*0.42,footer_height*1.16),'BARALHO INICIAL')

 var row_height=(grid_bottom-grid_top-row_gap*(rows-1))/rows
 var card_width=minf((wide*0.89-gap*(columns-1))/columns,(row_height-action_height-3)*CARD_RATIO)
 var card_height=card_width/CARD_RATIO
 var left=(w-columns*card_width-(columns-1)*gap)/2
 var extra=maxf(0,grid_bottom-grid_top-rows*(card_height+action_height+3)-row_gap*(rows-1))
 var top=grid_top+extra*(0.12 if game.portrait else 0.5)
 if game.portrait:row_gap+=extra*0.72/(rows-1)
 for slot in range(page_size):
  var index=game.collection_page*page_size+slot
  if index>=ids.size():break
  var x=left+(slot%columns)*(card_width+gap)
  var y=top+(slot/columns)*(card_height+action_height+3+row_gap)
  var rect=Rect2(x,y,card_width,card_height)
  var action=Rect2(x+4,rect.end.y+3,card_width-8,action_height)
  collection_views.append({'id':ids[index],'rect':rect,'action':action,'count':game.profile.deck.count(ids[index])})

func paint_collection_background(layer: CanvasItem) -> void:
 var size: Vector2=game.size
 var native=COLLECTION_LIBRARY.get_size()
 if game.portrait:
  paint_vertical_art(layer,COLLECTION_LIBRARY,Rect2(Vector2.ZERO,size),COLLECTION_STRETCH_BANDS)
 else:
  var scale_factor=size.x/native.x
  var shown=size.y/scale_factor
  var source=Rect2(0,clampf(native.y*0.40-shown/2,0,maxf(0,native.y-shown)),native.x,minf(native.y,shown))
  layer.draw_texture_rect_region(COLLECTION_LIBRARY,Rect2(Vector2.ZERO,size),source)
  layer.draw_rect(Rect2(Vector2.ZERO,size),Color(0.05,0.025,0.06,0.40))

func campaign_row(row: int) -> Rect2:
 var rect=panel_rect()
 return Rect2(rect.position+Vector2(24,146+row*138),Vector2(rect.size.x-48,130))

# The four duels of a road: the rival, the condition of the duel and what it gives.
func paint_campaign(rect: Rect2) -> void:
 text('Campanha',Rect2(rect.position+Vector2(70,20),Vector2(rect.size.x-140,44)),30,GOLD,true,true)
 text(Rules.CAMPAIGN_ROADS[game.campaign_road],Rect2(rect.position+Vector2(96,86),Vector2(rect.size.x-192,30)),24,PAPER,true,true)
 text('%d de %d vitórias'%[game.profile.campaign,Rules.CAMPAIGN.size()],Rect2(rect.position+Vector2(96,114),Vector2(rect.size.x-192,24)),17,Color('cdb68c'),true)
 for row in range(4):
  var stage: int=game.campaign_road*4+row
  var plan: Dictionary=Rules.CAMPAIGN[stage]
  var foe: Dictionary=Rules.OPPONENTS[plan.foe]
  var box=campaign_row(row)
  var done: bool=stage<game.profile.campaign
  var open: bool=stage==game.profile.campaign
  canvas.draw_style_box(style(Color('3a2530') if open else Color('2b1b26') if done else Color('1c1420'),GOLD if open else Color('6b4a22'),14,3 if open else 2),box)
  var face=Rect2(box.position+Vector2(14,14),Vector2(102,102))
  canvas.draw_texture_rect(slice(creatures,int(game.cards[foe.portrait].art),5,5),face,false,Color.WHITE if done or open else Color(0.24,0.21,0.30))
  canvas.draw_rect(face,GOLD if done or open else Color('5b4a55'),false,3)
  if done:
   # A seal marks the road already won.
   var seal=face.end-Vector2(14,14)
   canvas.draw_circle(seal,17,Color('2f7d3a'),true,-1,true)
   canvas.draw_arc(seal,17,0,TAU,32,GOLD,2.5,true)
   canvas.draw_polyline(PackedVector2Array([seal+Vector2(-7,0),seal+Vector2(-2,6),seal+Vector2(8,-6)]),Color.WHITE,3.5,true)
  var wide=box.size.x-130-150
  var ink=PAPER if done or open else Color('8d8090')
  text('%d. %s'%[stage+1,plan.name],Rect2(box.position+Vector2(130,10),Vector2(wide,28)),21,ink,false,true)
  wrapped(plan.twist if foe.name in plan.twist else '%s. %s'%[foe.name,plan.twist],Rect2(box.position+Vector2(130,40),Vector2(wide,48)),16,ink)
  var prize='Concluído' if done else '+%d moedas · baú %s'%[plan.coins,game.CHEST_NAMES[plan.chest].to_lower()]
  if not done and plan.has('card'):prize='Carta '+str(game.cards[plan.card].name)+' · +%d moedas'%plan.coins
  text(prize,Rect2(box.position+Vector2(130,98),Vector2(wide,24)),16,Color('8fd59a') if done else GOLD if open else Color('8d7a55'))

func panel_rect() -> Rect2:
 if game.panel=='campaign':return Rect2(Vector2(layout.w/2-330,layout.h/2-360),Vector2(660,720))
 if game.panel=='pause':return Rect2(Vector2(layout.w/2-240,layout.h/2-148),Vector2(480,296))
 var height=520.0
 if game.panel=='settings':height=(504.0+64.0*(int(OS.has_feature('web'))+int(game.tilt_available)+int(game.cloud.available()))) if game.screen=='home' else 504.0
 if game.panel=='credits':height=640.0
 if game.panel in HOME_PANELS:height=320.0
 if game.panel in ['shop','rewards','chest_reveal','missions']:height=440.0
 return Rect2(Vector2(layout.w/2-280,layout.h/2-height/2),Vector2(560,height))
func inspect_rect() -> Rect2:
 var width=minf(500.0,layout.h*0.34) if game.portrait else 300.0
 var size=Vector2(width,width/CARD_RATIO)
 return Rect2(Vector2(layout.w/2-size.x/2,(layout.h-size.y-144)/2),size)

func target_center(target: Dictionary) -> Vector2:
 if target.get('hero',false): return (layout.player_hero if int(target.side)==0 else layout.enemy_hero).get_center()
 if unit_views.has(int(target.get('uid',-1))): return unit_views[int(target.uid)].rect.get_center()
 return Vector2(layout.w/2,layout.player_row)

func open_duel() -> void:
 if not game.reduced_motion:versus={'age':0.0}

# The energy is seen leaving the bar and entering the card.
func spend_crystals(action: Dictionary) -> void:
 if game.reduced_motion or action.get('side',1)!=0 or action.kind=='attack':return
 var cost: int=game.rules.card_cost(0,action.id) if action.kind=='card' else Rules.SOLAR_COST if action.id=='solar' else 2
 for i in range(cost):
  var slot=int(game.rules.players[0].mana)-1-i
  if slot<0:break
  crystals.append({'from':crystal_at(slot),'to':action.origin,'age':-0.028*i,'bend':70.0*(1 if i%2 else -1)})

func gain_crystals(from: Vector2,amount: int) -> void:
 if game.reduced_motion:return
 for i in range(amount):crystals.append({'from':from,'to':crystal_at(maxi(0,int(game.rules.players[0].mana)-1-i)),'age':-0.07*i,'bend':90.0*(1 if i%2 else -1)})

func crystal_at(slot: int) -> Vector2:
 var bar=energy_bar()
 var label=bar.size.x*0.17
 return Vector2(bar.position.x+label+(bar.size.x-label-12)/maxi(1,int(game.rules.players[0].max_mana))*(slot+0.5),bar.get_center().y)

func paint_crystals() -> void:
 for crystal in crystals:
  if crystal.age<0:continue
  for tail in range(4):
   var t=clampf((crystal.age-tail*0.028)/0.40,0,1)
   var pace=t*t*(3.0-2.0*t)
   var path: Vector2=crystal.to-crystal.from
   var at: Vector2=crystal.from+path*pace+path.normalized().orthogonal()*sin(pace*PI)*crystal.bend
   ui_icon('cost',at,(38.0-tail*7.0)*(1.0-0.35*pace),Color(1,1,1,(1.0-tail*0.27)*(1.0-smoothstep(0.86,1.0,t))))

# Creatures at rest let out a little of their own matter, one at a time.
func breathe_auras(delta: float) -> void:
 if game.reduced_motion or game.screen!='battle' or not game.panel.is_empty() or not game.active_actions.is_empty() or unit_views.is_empty() or stage.strained():return
 aura_wait-=delta
 if aura_wait>0:return
 aura_wait=maxf(0.22,0.95/unit_views.size())
 var info=unit_views.values()[randi()%unit_views.size()]
 if fx.frozen(info.unit):return
 vfx.signs.leak(info.unit.id,info.rect,4 if game.cards[info.unit.id].get('legendary',false) else 2)

# Fading images of the body behind a fast blow.
func leave_echo(uid: int,id: String,rect: Rect2,u: float) -> void:
 if u<0.42 or u>1.0 or stage.strained():return
 if clock-float(echo_wait.get(uid,-9.0))<0.036:return
 echo_wait[uid]=clock
 vfx.signs.spirit(id,rect.get_center(),rect.size.y*1.02,0.26,vfx.signs.sheet(id).tone,{'opacity':0.55,'behind':true})

# Wounds open on the picture. Every creature breaks along its own lines.
func paint_wounds(at: Vector2,size: Vector2,ratio: float,pattern: int,glow: Color) -> void:
 if ratio>0.55:return
 var depth=1.0-ratio/0.55
 var beat=1.0 if game.reduced_motion else 0.80+0.20*sin(clock*3.0+pattern)
 for branch in range(2+int(depth>0.35)+int(depth>0.70)):
  var turn=pattern*1.7+branch*TAU*0.31
  var point=Vector2.from_angle(turn)*0.47
  var line=PackedVector2Array([at+point*size])
  for step in range(1,4):
   turn+=PI*0.02+0.62*sin(pattern*2.3+branch*4.1+step*1.9)
   point-=Vector2.from_angle(turn)*(0.10+0.07*depth)
   line.append(at+point*size)
   if step==2 and depth>0.35:
    var fork=PackedVector2Array([at+point*size,at+(point+Vector2.from_angle(turn+1.9)*0.13)*size])
    canvas.draw_polyline(fork,Color(0.05,0.02,0.03,0.85),3.0,true)
  canvas.draw_polyline(line,Color(glow,0.42*beat*depth+0.12),7.0,true)
  canvas.draw_polyline(line,Color(0.05,0.02,0.03,0.90),3.4,true)
  canvas.draw_polyline(line,Color(glow.lightened(0.45),0.75*beat*depth),1.2,true)

# The greatest creature of the deck speaks for the player.
func champion() -> String:
 var best='wolf'
 for id in game.profile.deck:
  var card: Dictionary=game.cards.get(id,{})
  if card.get('kind','')=='minion' and int(card.cost)+int(card.get('legendary',false))*10>int(game.cards[best].cost)+int(game.cards[best].get('legendary',false))*10:best=id
 return best

func versus_panel(top: bool,shift: float,color: Color) -> void:
 var w: float=layout.w
 var h: float=layout.h
 var skew=h*0.045
 var middle=h*0.45
 var shape=PackedVector2Array([Vector2(shift-w*0.2,-h*0.1),Vector2(shift+w*1.2,-h*0.1),Vector2(shift+w*1.2,middle-skew*1.2),Vector2(shift-w*0.2,middle+skew*1.2)]) if top else PackedVector2Array([Vector2(shift-w*0.2,middle+skew*1.2),Vector2(shift+w*1.2,middle-skew*1.2),Vector2(shift+w*1.2,h*1.1),Vector2(shift-w*0.2,h*1.1)])
 var deep=color.darkened(0.88)
 var lit=color.darkened(0.45)
 canvas.draw_polygon(shape,PackedColorArray([deep,lit,lit,deep] if top else [lit,deep,deep,lit]))
 for i in range(9):
  var run=fposmod(versus.age*1.5+i*0.173,1.0)
  var y=(middle*(i+0.5)/9.0-skew) if top else middle+skew+(h-middle)*(i+0.5)/9.0
  var x=lerpf(-w*0.3,w*1.1,run if top else 1.0-run)+shift
  canvas.draw_line(Vector2(x,y),Vector2(x+w*0.24,y-skew*0.4),Color(color.lightened(0.4),0.22*sin(run*PI)),3,true)
 canvas.draw_line(Vector2(shift-w*0.2,middle+skew*1.2),Vector2(shift+w*1.2,middle-skew*1.2),color.lightened(0.45),6,true)

func paint_versus() -> void:
 if versus.is_empty():return
 var age: float=versus.age
 var w: float=layout.w
 var h: float=layout.h
 var enter=1.0-pow(clampf(age/VERSUS_CLASH,0,1),3)
 var leave=pow(clampf((age-VERSUS_SECONDS+0.32)/0.32,0,1),2)
 var jolt=Vector2.ZERO
 var since=age-VERSUS_CLASH
 if since>0 and since<0.30:jolt=Vector2(sin(since*120),cos(since*97))*12*(1.0-since/0.30)
 var foe: Dictionary=game.rules.OPPONENTS[game.opponent_id]
 var power: Dictionary=game.rules.AWAKENINGS[game.opponent_id]
 var red: Color=Vfx.PALETTES[Vfx.style_of(power.fx)][1]
 canvas.draw_set_transform(jolt)
 var a=-w*1.4*(enter+leave)
 var b=w*1.4*(enter+leave)
 versus_panel(true,a,red)
 versus_panel(false,b,Color('3f86e8'))
 var edge=minf(w*0.40,h*0.29)
 var slow=clampf(since,0,2)*w*0.03
 for side in [1,0]:
  var spot=Vector2(w*0.29+a+slow,h*0.215) if side==1 else Vector2(w*0.71+b-slow,h*0.69)
  var frame=Rect2(spot-Vector2.ONE*edge/2,Vector2.ONE*edge)
  var color=red if side==1 else GOLD
  canvas.draw_style_box(style(Color('140d18'),color.lightened(0.3),18,5),frame.grow(7))
  if side==1:rounded_card_picture(slice(creatures,int(game.cards[foe.portrait].art),5,5),frame,14,Color.WHITE)
  else:rounded_card_picture(slice(creatures,int(game.cards[champion()].art),5,5),frame,14,Color.WHITE)
  var words=Rect2(frame.end.x+18,spot.y-edge*0.24,minf(w*0.44,w-frame.end.x+a-26),edge*0.30) if side==1 else Rect2(frame.position.x-18-minf(w*0.42,480),spot.y-edge*0.24,minf(w*0.42,480),edge*0.30)
  if leave<=0 and enter<0.02:
   outlined((foe.name if side==1 else 'Você').to_upper(),words,int(edge*0.27),color.lightened(0.55))
   outlined(power.name if side==1 else game.rules.HERO_AWAKENING.name,Rect2(words.position+Vector2(0,edge*0.32),Vector2(words.size.x,edge*0.15)),int(edge*0.115),PAPER)
 if since>0 and leave<1:
  var at=Vector2(w*0.5,h*0.45)
  var pop=1.0+1.5*pow(1.0-clampf(since/0.18,0,1),2)
  var fade=1.0-leave
  for i in range(16):
   var ray=Vector2.from_angle(i*TAU/16+0.12)
   var far=lerpf(60,w*(0.42+0.16*(i%3)),1.0-pow(1.0-clampf(since/0.45,0,1),3))
   canvas.draw_line(at+ray*far*0.45,at+ray*far,Color(1,0.86,0.45,0.9*(1.0-clampf(since/0.5,0,1))),7,true)
  canvas.draw_circle(at,64*pop,Color(0.08,0.03,0.07,0.95*fade),true,-1,true)
  canvas.draw_arc(at,64*pop,0,TAU,48,Color(GOLD,fade),6,true)
  outlined('VS',Rect2(at-Vector2(70,46)*pop,Vector2(140,92)*pop),int(66*pop),Color(1,0.93,0.70,fade))
  if since<0.12:canvas.draw_rect(Rect2(-w*0.2,-h*0.1,w*1.4,h*1.2),Color(1,0.96,0.84,0.75*(1.0-since/0.12)))
 canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func begin(action: Dictionary) -> void:
 spend_crystals(action)
 vfx.cast(action)
 stage.cast(action)
 if not game.reduced_motion and action.get('card_kind','')=='spell':
  room.illuminate(action.get('element','wind'))
 effect_history.append({'phase':'cast','id':action.get('id','power'),'kind':action.kind,'element':action.get('element','wind')})
 if effect_history.size()>60:effect_history.pop_front()

func herald_awakening(coming: Dictionary) -> void:
 cutin={'age':0.0,'side':int(coming.side),'power':coming.power}
 if game.reduced_motion:return
 vfx.signs.awaken_herald(coming.power.key,vfx.hero_at(coming.side),int(coming.side),coming.left)
 stage.awaken(coming.power.key,vfx.hero_at(coming.side),false)

func happened(action: Dictionary) -> void:
 if action.kind!='awaken' or game.reduced_motion:return
 vfx.signs.awaken(action.id,action.origin,int(action.side))
 stage.awaken(action.id,action.origin,true)
 effect_history.append({'phase':'awaken','id':action.id,'kind':action.kind,'element':action.element})

func phase_changed(phase: int) -> void:
 banners.clear()
 banner('MARÉ DE ENERGIA' if phase==1 else 'TEMPESTADE FINAL')
 if game.reduced_motion:return
 stage.quicken(phase)

# The defence appears on the tap; its result is read on the contact.
func raise_guard(blow: Dictionary,perfect: bool) -> void:
 var at=target_center(blow.target)
 if game.reduced_motion:return
 var from=target_center({'side':1,'uid':int(blow.uid)})
 var way=(at-from).normalized()
 if blow.target.get('hero',false):vfx.signs.guard_hero(at,way,0.0)
 elif unit_views.has(int(blow.target.uid)):
  var info=unit_views[int(blow.target.uid)]
  vfx.signs.brace(info.unit.id,info.rect,way,0.0)
 vfx.quad(Vfx.RING,at,Vector2.ONE*(300 if perfect else 220),0.30,'gold')

func ingest(events: Array,before: Array,action: Dictionary={}) -> void:
 if not game.reduced_motion and action.get('kind','')=='card':
  river_until=clock+0.55
  river_x=clampf(action.destination.x/layout.w,0.1,0.9) if action.has('destination') else 0.5
 stage.impact(action)
 # From the contact on: until then the flying card itself shows what it is.
 if action.get('side',0)==1 and action.get('kind','')=='card':reveal={'id':action.id,'age':0.0}
 var action_element: String=action.get('element','wind')
 var action_style: String=action.get('fx',action_element)
 var elemental=events.filter(func(event):return event.kind in ['damage','freeze','armor','heal','destroy'])
 if not elemental.is_empty():
  var element=str(action.get('element',elemental[0].get('element','wind')))
  var visual=str(action.get('fx',elemental[0].get('fx',element)))
  scenery.append({'element':element,'fx':visual,'age':0.0,'position':target_center(elemental[0].get('target',{}))})
  if scenery.size()>4:scenery.pop_front()
 if action.get('kind','') in ['card','power'] and action.has('element'):dye_river(str(action.element))
 var defeated=events.filter(func(event):return event.kind=='death' and event.side!=action.get('side',-1))
 if defeated.size()>=2 and action.has('side'):
  var banner_at=Vector2(layout.w*0.5,(layout.enemy_row+layout.player_row)*0.5)
  add_number({'position':banner_at+Vector2(0,104),'text':'QUEDA DUPLA' if defeated.size()==2 else 'QUEDA MÚLTIPLA','color':GOLD,'age':0.0})
 for side in range(2):
  var health=game.rules.players[side].health
  if before[side].health>=10 and health>0 and health<10:
   banner('SUA MESA EM PERIGO' if side==0 else 'MESA RIVAL EM PERIGO')
 var causes={}
 var death_styles={}
 var hits=0
 var cause={}
 var names={}
 for side in range(2):
  for state in [before[side].board,game.rules.players[side].board]:
   for unit in state:names[int(unit.uid)]=unit.id
 if action.get('kind','')=='attack':action.defender=names.get(int(action.target.get('uid',-1)),'')
 for event in events:
  var kind=event.kind
  if kind in ['damage','heal','armor','blocked','shield_gain','shield_break','buff','debuff','freeze','stun','destroy','mana','sap','insight','resonance','death','guard','haste']:
   var spot=target_center(event.get('target',{'side':event.get('side',0),'hero':true}) if kind!='death' else {'side':event.side,'uid':event.uid})
   var direction=Vector2.ZERO
   if kind in ['damage','shield_break','blocked','guard'] and action.get('kind','')=='attack':direction=(action.destination-action.origin).normalized()*(1 if event.target.side!=action.side else -1)
   vfx.react(event,spot,action,hits,direction,cause,names.get(int(event.get('target',{}).get('uid',-1)),''))
   if kind in ['damage','freeze','shield_break']:hits+=1
  if kind=='ability':
   var above=target_center({'side':event.side,'uid':event.uid})
   if not unit_views.has(int(event.uid)):
    above=spot_on_board(int(event.side),int(event.uid)) if game.rules.find_unit(int(event.side),int(event.uid)) else last_spots.get(int(event.uid),above)
   cause={'id':event.id,'at':above}
   hits=0
   vfx.ability(event.id,above,int(event.side))
   add_number({'position':above-Vector2(0,58),'text':str(game.cards[event.id].ability),'color':Color('ffd77a'),'age':0.0})
  elif kind=='resonance':
   add_number({'position':Vector2(layout.w/2,layout.h*0.452+50),'text':'COMBO DE %s · %s'%[ELEMENT_NAMES[event.element].to_upper(),Rules.RESONANCE_NAMES[event.element]],'color':element_color(event.element).lightened(0.35),'age':0.0})
  elif kind=='guard':
   if event.perfect and not game.reduced_motion:freeze_left=maxf(freeze_left,0.11)
   if event.target.get('hero',false):add_number({'position':target_center(event.target)-Vector2(0,62),'text':'DEFESA PERFEITA −%d'%event.amount if event.perfect else 'DEFESA −%d'%event.amount,'color':Color('fff0a8') if event.perfect else Color('cfe4ff'),'age':0.0})
  elif kind=='mana' and int(event.get('side',1))==0:gain_crystals(target_center({'side':0,'hero':true}),int(event.amount))
  elif kind=='insight':
   add_number({'position':target_center({'side':event.side,'hero':true})-Vector2(0,60),'text':'PRÓXIMAS 2 CARTAS −2','color':Color('d9c2ff'),'age':0.0})
  if kind=='death' and not game.reduced_motion:
   burst(target_center({'side':event.side,'uid':event.uid}),element_color(game.cards[event.id].element))
   crowd_until=clock+0.45
   if action.get('kind','')=='attack' and int(event.side)!=int(action.side) and int(event.uid)==int(action.target.get('uid',-1)):
    vfx.signs.finish(action,event.id,action.destination)
    freeze_left=maxf(freeze_left,0.085)
  if kind=='damage':
   if event.target.get('hero',false):table.strike(int(event.target.side),Rules.canonical_element(str(event.get('element','earth'))),int(event.amount))
   if not game.reduced_motion:
    sun_until=clock+0.28
    if event.target.get('hero',false):stage.wave(target_center(event.target),minf(1.6,0.5+0.14*int(event.amount)))
   if event.target.has('uid'):
    var blow=(action.destination-action.origin).normalized() if action.get('kind','')=='attack' else Vector2.ZERO
    body.kick(int(event.target.uid),blow,int(event.amount))
    if int(event.amount)>=HEAVY_DAMAGE:body.pound(target_center(event.target),0.45,int(event.target.uid))
   if not first_blood:
    first_blood=true
    banners.push_front('PRIMEIRO SANGUE')
    banner_left=1.3
   if not game.reduced_motion:
    if event.amount>=HEAVY_DAMAGE:
     var hold=lerpf(0.060,0.090,inverse_lerp(HEAVY_DAMAGE,CRITICAL_DAMAGE,clampi(event.amount,HEAVY_DAMAGE,CRITICAL_DAMAGE)))
     freeze_left=maxf(freeze_left,hold)
  var element: String=event.get('element',action_element)
  var visual: String=event.get('fx',element if event.has('element') else action_style)
  if kind in ['damage','destroy'] and event.get('target',{}).has('uid'):
   causes[int(event.target.uid)]=element
   death_styles[int(event.target.uid)]=visual
  var word=status_word(event)
  if not word.is_empty():
   var spot: Vector2=target_center(event.target)
   var stacked=floats.filter(func(number):return number.get('state_of',-1)==int(event.target.uid) and number.age<0.5).size()
   add_number({'position':spot+Vector2(0,70+stacked*30),'text':word[0],'color':word[1],'age':0.0,'state_of':int(event.target.uid)})
  if kind in ['damage','heal','buff','debuff','blocked','shield_break','freeze','destroy','armor','draw','mana','sap']:
   var at=target_center(event.get('target',{'side':event.get('side',0),'hero':true}))
   var color=Color('ffe29b') if kind in ['armor','blocked','shield_break'] else Color('ff615d') if kind=='damage' else Color('8cffbe') if kind in ['heal','buff'] else Color('96dfff')
   if kind in ['damage','heal']:
    accumulate(event,at,color)
   elif not event.get('target',{}).has('uid'):
    var label='+'+str(event.get('amount',0))+' ARMADURA' if kind=='armor' else 'DESTRUÍDO' if kind=='destroy' else '+%d ENERGIA'%event.get('amount',1) if kind=='mana' else '−1 ENERGIA' if kind=='sap' else 'COMPRA' if kind=='draw' else '+'+str(event.get('amount',0)) if kind=='buff' else 'ESCUDO ROMPIDO' if kind=='shield_break' else 'GELO' if kind=='freeze' else '−'+str(event.get('amount',0)) if kind=='debuff' else 'BLOQUEOU '+str(event.get('amount',0))
    add_number({'position':at,'text':label,'color':color,'age':0.0,'element':element,'id':action.get('id','')})
   var particle={'kind':kind,'amount':event.get('amount',0),'position':at,'target':event.get('target',{}).duplicate(),'color':color,'age':0.0,'element':element,'id':action.get('id','')}
   particle.fx=visual
   if kind=='shield_break':
    var bubble=Rect2(at-Vector2(50,60),Vector2(100,120))
    var uid=int(event.target.get('uid',-1))
    if unit_views.has(uid):bubble=unit_views[uid].get('draw_rect',unit_views[uid].rect)
    particle.position=bubble.get_center()
    particle.bubble_radius=bubble.size/2+Vector2.ONE*7
   if kind in ['damage','shield_break'] and action.get('kind','')=='attack':particle.way=(action.destination-action.origin).normalized()*(1 if event.target.side!=action.side else -1)
   if event.has('drained_from'):particle.drain_origin=target_center(event.drained_from)
   acquire_effect(particles,&"particle",particle)
   if kind in ['damage','blocked','shield_break'] and event.get('target',{}).has('uid'):
    for unit in before[int(event.target.side)].board:
     if int(unit.uid)==int(event.target.uid):particles[-1].response_id=unit.id;break
  elif kind=='element_resist':
   accumulate(event,target_center(event.target),Color('96dfff'))
  elif kind=='summon':
   var place=spot_on_board(int(event.side),int(event.uid))
   vfx.landed(event.id,place)
   var card: Dictionary=game.cards[event.id]
   body.pound(place,clampf(0.30+0.10*int(card.get('cost',1)),0.3,1.2),int(event.uid))
   body.light(Rect2(place-layout.slot_sizes[int(event.side)]/2,layout.slot_sizes[int(event.side)]),element_color(card.element))
   acquire_effect(particles,&"particle",{'kind':'summon','uid':event.uid,'side':event.side,'position':Vector2(layout.w/2,layout.player_row if int(event.side)==0 else layout.enemy_row),'color':Color('b9a0ff'),'age':0.0,'element':game.cards[event.id].element,'fx':Rules.effect_style(game.cards[event.id]),'id':event.id})
  elif kind=='death':
   for unit in before[int(event.side)].board:
    if int(unit.uid)==int(event.uid):
     var rect=unit_views[event.uid].get('draw_rect',unit_views[event.uid].rect) if unit_views.has(event.uid) else Rect2(Vector2(layout.w/2,layout.player_row if int(event.side)==0 else layout.enemy_row)-layout.slot_sizes[event.side]/2,layout.slot_sizes[event.side])
     var killer=str(causes.get(int(event.uid),action_element))
     var death_fx=str(death_styles.get(int(event.uid),action_style))
     acquire_effect(ghosts,&"remains",{'uid':event.uid,'side':int(event.side),'id':event.id,'rect':rect,'age':0.0,'element':killer,'fx':death_fx,'hit':false,'way':(action.destination-action.origin).normalized() if action.get('kind','')=='attack' and int(event.side)!=int(action.side) else Vector2.ZERO})
     acquire_effect(particles,&"particle",{'kind':'death','position':rect.get_center(),'color':element_color(killer),'element':killer,'fx':death_fx,'age':0.0})

# What happened to a creature, in words: every state change is named on the spot.
func status_word(event: Dictionary) -> Array:
 if not event.get('target',{}).has('uid'):return []
 var amount=int(event.get('amount',0))
 match event.kind:
  'buff':return ['+%d/+%d'%[amount,amount] if event.get('vital',false) else '+%d ATAQUE'%amount,Color('9dffa6')]
  'debuff':return ['−%d ATAQUE'%amount,Color('ffb27a')]
  'guard':return ['PERFEITA −%d'%amount if event.perfect else 'DEFESA −%d'%amount,Color('fff0a8') if event.perfect else Color('cfe4ff')]
  'haste':return ['PRONTA',Color('c9d4ff')]
  'freeze':return ['CONGELADA',Color('a6e8ff')]
  'stun':return ['ATORDOADA',Color('ffe37a')]
  'shield_break':return ['SEM ESCUDO',Color('ffe29b')]
  'shield_gain':return ['ESCUDO',Color('ffe29b')]
  'destroy':return ['DESTRUÍDA',Color('d9a2ff')]
 return []

# Slot of a creature that the layout has not placed yet.
func spot_on_board(side: int,uid: int) -> Vector2:
 var units: Array=game.rules.players[side].board
 for i in range(units.size()):
  if int(units[i].uid)==uid:return layout.slots[side][i+floori((game.rules.MAX_BOARD-units.size())/2.0)].get_center()
 return Vector2(layout.w/2,layout.player_row if side==0 else layout.enemy_row)

func accumulate(event: Dictionary,at: Vector2,color: Color) -> void:
 var modifier=int(event.get('modifier',0))
 var marker: String=game.rules.elemental_marker(modifier)
 var prefix='+' if event.kind=='heal' else '−'
 var stack_depth=0
 for number in floats:
  if number.get('target',{})!=event.target or number.age>=0.35:continue
  if number.get('kind','')==event.kind and number.get('modifier',0)==modifier:
   number.amount+=event.amount
   if event.kind!='element_resist':number.text=prefix+str(number.amount)+marker
   number.age=0.0
   animate_number(number)
   return
  if event.kind in ['damage','element_resist'] and number.kind in ['damage','element_resist']:stack_depth+=1
 if event.kind=='element_resist':
  add_number({'position':at+Vector2(0,stack_depth*35),'kind':event.kind,'target':event.target,'amount':0,'modifier':modifier,'text':'RESISTIU'+marker,'color':color,'age':0.0})
  return
 add_number({'position':at+Vector2(0,stack_depth*35),'kind':event.kind,'target':event.target,'amount':event.amount,'modifier':modifier,'text':prefix+str(event.amount)+marker,'color':Color.WHITE if event.kind=='damage' else color,'age':0.0})

func style(fill: Color,border: Color,radius=12,width=2) -> StyleBoxFlat:
 var key=[fill.to_rgba32(),border.to_rgba32(),radius,width]
 if styles.has(key):return styles[key]
 var s=StyleBoxFlat.new();s.bg_color=fill;s.border_color=border;s.set_border_width_all(width);s.set_corner_radius_all(radius)
 if fill.a>0:
  s.shadow_color=Color(0,0,0,0.45);s.shadow_size=7
 styles[key]=s
 return s

func text(value: String,rect: Rect2,size=20,color=PAPER,center=false,title=false) -> void:
 var started := Time.get_ticks_usec() if game.perf else 0
 var font=game.title_font if title else game.body_font
 var key=[value,size,title]
 if not text_layouts.has(key):
  if text_layouts.size()>=512:text_layouts.clear()
  var lines=value.split('\n')
  var widths=PackedFloat32Array()
  for line in lines:widths.append(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x)
  text_layouts[key]=[lines,widths]
 var layout_text: Array=text_layouts[key]
 var y=rect.position.y
 var shadow=color.get_luminance()>0.25
 for i in range(layout_text[0].size()):
  var line: String=layout_text[0][i]
  var x=rect.position.x+(maxf(0,(rect.size.x-layout_text[1][i])/2) if center else 0)
  if shadow:canvas.draw_string(font,Vector2(x+1,y+size+1),line,HORIZONTAL_ALIGNMENT_LEFT,rect.size.x,size,Color(0,0,0,color.a*0.65))
  canvas.draw_string(font,Vector2(x,y+size),line,HORIZONTAL_ALIGNMENT_LEFT,rect.size.x,size,color)
  y+=size*1.16
 if game.perf:
  game.perf.text_usec += Time.get_ticks_usec() - started
  game.perf.text_calls += 1


func fitting_size(value: String,area: Vector2) -> int:
 var wide: float=game.body_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,40).x/40.0
 return maxi(10,int(minf(area.x/wide,area.y*0.86)))

func wrapped(value: String,rect: Rect2,size: int,color: Color,center=false) -> void:
 var lines=[];var line=''
 for word in value.split(' '):
  var next=word if line.is_empty() else line+' '+word
  if game.body_font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>rect.size.x and not line.is_empty(): lines.append(line);line=word
  else:line=next
 if not line.is_empty(): lines.append(line)
 var y=rect.position.y
 for value_line in lines:
  if y+size>rect.end.y: break
  text(value_line,Rect2(rect.position.x,y,rect.size.x,size),size,color,center)
  y+=size*1.22

func paint_terrain(c: CanvasItem) -> void:
 canvas=c
 if game.screen!='battle':return
 for side in range(2):
  for column in range(SLOT_COLUMNS.size()):
   var slot: Rect2=layout.slots[side][column]
   slot.position.x+=table.parted(side)*(1 if column>=2 else -1)
   var rim=Color('e2603f') if side==1 else Color('4a9dff')
   canvas.draw_style_box(style(Color(0.05,0.03,0.07,0.34),Color(rim,0.42),int(card_radius(slot)),2),slot.grow(-2))
   canvas.draw_style_box(style(Color.TRANSPARENT,Color(1.0,0.82,0.52,0.20),int(card_radius(slot))-4,1),slot.grow(-9))
   card_icon('mana',slot.get_center(),slot.size.x*0.13,Color(rim,0.20))

# The hero falls on the table first; the result painting comes afterwards.
const FALL_SECONDS=1.7
const SLOW_FALL=0.22
# The camera leans towards the hero that falls, and returns before the result.
func fall_focus() -> Vector2:
 return (layout.enemy_hero if game.rules.outcome=='win' else layout.player_hero).get_center()

func fall_zoom() -> float:
 if not falling() or layout.is_empty():return 1.0
 var t=clampf(1.0+result_time/FALL_SECONDS,0,1)
 return 1.0+0.16*smoothstep(0.0,0.14,t)*(1.0-smoothstep(0.55,1.0,t))

func falling() -> bool:
 return game.panel=='result' and result_time<0 and not game.reduced_motion

func paint_base(c: CanvasItem) -> void:
 var started := Time.get_ticks_usec() if game.perf else 0
 canvas=c
 if game.screen=='battle':
  if not game.reduced_motion:
   fx.environment()
   if river_until>clock:
    var t=1-(river_until-clock)/0.55
    canvas.draw_set_transform_matrix(Transform2D(0,Vector2(1,0.12),0,Vector2(layout.w*river_x,layout.h*0.452)))
    canvas.draw_arc(Vector2.ZERO,6+t*78,0,TAU,32,Color(0.6,0.94,1,1-t),3)
    canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
   if sun_until>clock:
    canvas.draw_circle(Vector2(layout.w*0.5,layout.h*0.452),12+18*(sun_until-clock),Color(1,0.76,0.28,(sun_until-clock)*1.6))
   if crowd_until>clock and game.arena_theme==0:
    for side in [0.07,0.93]:
     var r=Rect2(layout.w*(side-0.045),layout.h*0.085,layout.w*0.09,layout.h*0.04)
     var shifted=r
     shifted.position.y-=4*absf(sin((crowd_until-clock)*18))
     canvas.draw_texture_rect_region(ROYAL_ARENA,shifted,Rect2(r.position/game.logical_size*ROYAL_ARENA.get_size(),r.size/game.logical_size*ROYAL_ARENA.get_size()))
 if game.screen=='battle':
  body.paint_rims(canvas)
  for uid in unit_views:body.paint_shadow(canvas,unit_views[uid])
  for uid in unit_views:
   var info=unit_views[uid];var rect: Rect2=info.get('draw_rect',info.rect)
   var unit=info.unit
   var ready=int(info.side)==0 and int(unit.attacks)>0 and not game.target_locked({'side':0,'uid':uid})
   var beat=0.75 if game.reduced_motion else 0.75+0.25*sin(clock*4)
   if ready:
    for band in range(4):
     canvas.draw_style_box(style(Color.TRANSPARENT,Color(0.45,1.0,0.42,snappedf(beat*(0.75-band*0.17),0.05)),int(card_radius(rect))+band*3,4),rect.grow(3+band*3))
 if game.perf:
  game.perf.base_usec += Time.get_ticks_usec() - started
  game.perf.base_calls += 1


func paint_overlay(c: CanvasItem) -> void:
 var started := Time.get_ticks_usec() if game.perf else 0
 canvas=c
 if game.screen=='collection':paint_collection()
 elif game.screen=='battle':paint_battle()
 if game.screen=='battle' and game.panel.is_empty() and game.emote_time>0:
  var bubble=Rect2(layout.player_hero.position+Vector2(0,-49),Vector2(layout.player_hero.size.x,38))
  canvas.draw_style_box(style(Color('33262b'),GOLD,8,2),bubble)
  text(game.emote_text,bubble,20,GOLD,true)
 if game.panel.is_empty() and game.screen!='home':
  for button_info in buttons:paint_button(button_info)
 if not game.inspect_id.is_empty():paint_inspect()
 if game.screen=='battle' and game.panel.is_empty() and not game.tutorial_visible and game.toast_time<=0 and not banners.is_empty():
  var strip=Rect2(layout.w/2-190,layout.h*0.443,380,42)
  canvas.draw_style_box(style(Color('33262b'),GOLD,8,2),strip)
  text(banners[0],strip,23,GOLD,true,true)
 if not game.panel.is_empty() and not falling(): paint_panel()
 if game.panel!='pause' and game.toast_time>0 and not (game.screen=='battle' and game.tutorial_visible and game.selected_card<0):
  var toast_y=layout.h*0.409 if game.screen=='battle' else layout.h*0.19
  var width=minf(layout.w-70,650)
  canvas.draw_style_box(style(Color(0.025,0.03,0.055,0.94),Color('d8ba7a'),12),Rect2(layout.w/2-width/2,toast_y,width,48))
  var inset=5 if '\n' in game.toast_text else 15
  text(game.toast_text,Rect2(layout.w/2-width/2+14,toast_y+inset-2,width-28,50),mini(23,fitting_size(game.toast_text,Vector2(width-28,40))),PAPER,true)

 if game.qa_enabled and not game.qa_frame_label.is_empty():
  var meter=Rect2(8,layout.h-30,174,28)
  canvas.draw_rect(meter,Color(0.02,0.03,0.04,0.92))
  text(game.qa_frame_label,meter,18,Color.WHITE,true)
 if game.perf:
  game.perf.overlay_usec += Time.get_ticks_usec() - started
  game.perf.overlay_calls += 1


func card_radius(rect: Rect2) -> float:
 return maxf(2.0,minf(rect.size.x,rect.size.y)*0.084)

func rounded_card_picture(picture: AtlasTexture,rect: Rect2,radius: float,tint: Color) -> void:
 var region=picture.region
 var scale_factor=maxf(rect.size.x/region.size.x,rect.size.y/region.size.y)
 var crop=rect.size/scale_factor
 var origin=region.get_center()-crop/2
 var centers=[rect.position+Vector2.ONE*radius,Vector2(rect.end.x-radius,rect.position.y+radius),rect.end-Vector2.ONE*radius,Vector2(rect.position.x+radius,rect.end.y-radius)]
 var points=PackedVector2Array()
 var uv=PackedVector2Array()
 var texture_size=picture.atlas.get_size()
 for corner in range(4):
  for step in range(6):
   var point: Vector2=centers[corner]+Vector2.from_angle(PI+corner*PI/2+step*PI/10)*radius
   points.append(point)
   uv.append((origin+(point-rect.position)/scale_factor)/texture_size)
 canvas.draw_polygon(points,PackedColorArray([tint]),uv,picture.atlas)

func card_text(value: String,rect: Rect2,preferred_size: int,color=Color.WHITE) -> void:
 var font_size=maxi(1,preferred_size)
 while font_size>1 and game.title_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>rect.size.x-2:
  font_size-=1
 var ascent=game.title_font.get_ascent(font_size)
 var height=game.title_font.get_height(font_size)
 var baseline=rect.get_center().y-height/2+ascent
 canvas.draw_string(game.title_font,Vector2(rect.position.x,baseline),value,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,font_size,color)

func card_polygon(points: Array,center: Vector2,scale_factor: float,fill: Color,border=Color.TRANSPARENT) -> void:
 var vertices=PackedVector2Array()
 for point in points:vertices.append(center+Vector2(point)*scale_factor)
 canvas.draw_colored_polygon(vertices,fill)
 if border.a>0:
  vertices.append(vertices[0])
  canvas.draw_polyline(vertices,border,maxf(1.0,scale_factor*0.09),true)

func card_icon(icon: String,at: Vector2,radius: float,color: Color) -> void:
 var ink=Color(color)
 var width=maxf(1.0,radius*0.14)
 match icon:
  'sword':
   canvas.draw_line(at+Vector2(-0.55,0.56)*radius,at+Vector2(0.58,-0.57)*radius,ink,width*1.6,true)
   canvas.draw_line(at+Vector2(-0.51,-0.02)*radius,at+Vector2(0.01,0.50)*radius,ink,width,true)
  'shield':
   card_polygon([Vector2(-0.58,-0.46),Vector2(0,-0.67),Vector2(0.58,-0.46),Vector2(0.47,0.17),Vector2(0,0.66),Vector2(-0.47,0.17)],at,radius,ink)
  'fire':
   card_polygon([Vector2(0,-0.83),Vector2(0.46,-0.25),Vector2(0.63,0.25),Vector2(0.36,0.65),Vector2(-0.27,0.70),Vector2(-0.61,0.28),Vector2(-0.40,-0.29),Vector2(-0.22,-0.08)],at,radius,ink)
  'water':
   card_polygon([Vector2(0,-0.78),Vector2(0.46,-0.09),Vector2(0.59,0.27),Vector2(0.39,0.62),Vector2(0,0.76),Vector2(-0.39,0.62),Vector2(-0.59,0.27),Vector2(-0.46,-0.09)],at,radius,ink)
  'earth','mana':
   card_polygon([Vector2(0,-0.77),Vector2(0.63,0),Vector2(0,0.77),Vector2(-0.63,0)],at,radius,ink)
   canvas.draw_line(at-Vector2(0,radius*0.59),at+Vector2(0,radius*0.59),ink.darkened(0.62),width,true)
  'wind':
   for i in range(3):
    var center=at+Vector2(-radius*0.25,radius*(i-1)*0.42)
    canvas.draw_line(center-Vector2(radius*0.34,0),center+Vector2(radius*0.46,0),ink,width,true)
    canvas.draw_arc(center+Vector2(radius*0.46,-radius*0.17),radius*0.17,0,PI/2,10,ink,width,true)
  'nature':
   card_polygon([Vector2(-0.56,0.58),Vector2(-0.51,-0.10),Vector2(0.03,-0.61),Vector2(0.68,-0.66),Vector2(0.57,0.05),Vector2(0.13,0.53)],at,radius,ink)
   canvas.draw_line(at+Vector2(-0.58,0.59)*radius,at+Vector2(0.32,-0.33)*radius,ink.darkened(0.64),width,true)
  'heal':
   canvas.draw_line(at-Vector2(radius*0.65,0),at+Vector2(radius*0.65,0),ink,width*1.6,true)
   canvas.draw_line(at-Vector2(0,radius*0.65),at+Vector2(0,radius*0.65),ink,width*1.6,true)
  'frost':
   for i in range(3):
    var ray=Vector2.from_angle(i*PI/3)*radius*0.72
    canvas.draw_line(at-ray,at+ray,ink,width,true)
  'draw':
   var card_size=Vector2(0.77,1.12)*radius
   canvas.draw_rect(Rect2(at+Vector2(0.04,-0.65)*radius,card_size),ink,false,width,true)
   canvas.draw_rect(Rect2(at+Vector2(-0.64,-0.39)*radius,card_size),ink,false,width,true)
  'summon':
   for i in range(3):
    canvas.draw_circle(at+Vector2((i-1)*0.44,-0.44+abs(i-1)*0.13)*radius,radius*0.16,ink,true,-1,true)
   canvas.draw_circle(at+Vector2(0,0.24)*radius,radius*0.38,ink,true,-1,true)
  'destroy':
   canvas.draw_arc(at,radius*0.68,0,TAU,18,ink,width,true)
   for direction in [Vector2(0.39,0.39),Vector2(0.39,-0.39)]:
    canvas.draw_line(at-direction*radius,at+direction*radius,ink,width,true)
  'area':
   canvas.draw_circle(at,radius*0.16,ink,true,-1,true)
   for ring_radius in [0.39,0.72]:
    canvas.draw_arc(at,radius*ring_radius,0,TAU,20,ink,width,true)
  'missiles':
   for i in range(3):
    var end=at+Vector2(0.12+i*0.22,-0.60+i*0.48)*radius
    canvas.draw_line(end-Vector2(0.55,-0.42)*radius,end,ink,width,true)
    canvas.draw_circle(end,radius*0.13,ink,true,-1,true)
  'weaken':
   canvas.draw_line(at-Vector2(0,radius*0.62),at+Vector2(0,radius*0.56),ink,width,true)
   canvas.draw_polyline(PackedVector2Array([at+Vector2(-0.45,0.14)*radius,at+Vector2(0,0.61)*radius,at+Vector2(0.45,0.14)*radius]),ink,width,true)
  _:
   for i in range(4):
    var ray=Vector2.from_angle(i*PI/4)*radius*(0.75 if i%2==0 else 0.46)
    canvas.draw_line(at-ray,at+ray,ink,width,true)

func paint_card_selection(rect: Rect2) -> void:
 var blue=Color('54dcff')
 for band in range(3,0,-1):
  var glow=rect.grow(float(band)*2.0)
  canvas.draw_style_box(style(Color.TRANSPARENT,Color(blue,0.11*(4-band)),int(card_radius(rect))+band*2,4),glow)
 canvas.draw_style_box(style(Color.TRANSPARENT,blue.lightened(0.4),int(card_radius(rect))+2,3),rect.grow(2))

func frame_region(card: Dictionary) -> Rect2:
 var column=maxi(0,ELEMENT_ORDER.find(Rules.canonical_element(card.element)))
 return Rect2(Vector2(column*404,0 if card.kind=='minion' else 600),FRAME_SIZE)

func ui_icon(icon: String,at: Vector2,size: float,tint=Color.WHITE) -> void:
 var cell=UI_CELLS.find(icon)
 canvas.draw_texture_rect_region(CARD_UI,Rect2(at-Vector2.ONE*size/2,Vector2.ONE*size),Rect2(Vector2(cell%15,cell/15)*132+Vector2(0,1520),Vector2(128,128)),tint)

func ability_icon(card: Dictionary) -> String:
 if card.kind!='minion':return EFFECT_ICONS.get(card.get('effect',''),'rune')
 var keys: Array=card.get('keywords',[])
 if card.has('on_attack') or card.has('on_kill') or card.get('ambush',false):return 'claws'
 if card.has('spellpower'):return 'rune'
 if card.has('table_guard'):return 'shield'
 if card.has('battlecry'):return 'entry'
 if 'poison' in keys:return 'poison'
 if 'windfury' in keys:return 'swift'
 if 'lifesteal' in keys:return 'life'
 if card.has('deathrattle'):return 'skull'
 return 'shield' if 'shield' in keys else ''

func outlined(value: String,rect: Rect2,preferred_size: int,color=Color.WHITE) -> void:
 var font_size=maxi(1,preferred_size)
 var width=game.title_font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
 if width>rect.size.x:font_size=maxi(1,int(font_size*rect.size.x/width))
 var height=game.title_font.get_height(font_size)
 # Two spare pixels per side: a rounded width must not drop the last character.
 var room=rect.size.x+4
 var at=Vector2(rect.position.x-2,rect.get_center().y-height/2+game.title_font.get_ascent(font_size))
 canvas.draw_string_outline(game.title_font,at,value,HORIZONTAL_ALIGNMENT_CENTER,room,font_size,maxi(3,int(font_size*0.26)),Color(0.07,0.03,0.05,color.a))
 canvas.draw_string(game.title_font,at,value,HORIZONTAL_ALIGNMENT_CENTER,room,font_size,color)

var fitted={}

# Largest size at which the rule fits the panel; the result is cached per card and width.
func fit_lines(value: String,area: Vector2,largest: int) -> Array:
 var key=[value,area,largest]
 if fitted.has(key):return fitted[key]
 if fitted.size()>400:fitted.clear()
 var font=game.body_font
 for font_size in range(largest,4,-1):
  var lines: Array=[]
  var line=''
  var fits=true
  for word in value.split(' '):
   var next=word if line.is_empty() else line+' '+word
   if font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x<=area.x:line=next
   else:
    if line.is_empty():fits=false;break
    lines.append(line)
    line=word
  lines.append(line)
  var orphan=lines.size()>1 and line.length()<5
  if (fits and not orphan and lines.size()*font_size*1.18<=area.y) or font_size==5:
   fitted[key]=[font_size,lines]
   break
 return fitted[key]

func paint_card(id: String,rect: Rect2,angle=0.0,tint=Color.WHITE,_show_cost=true) -> void:
 if rect.size.x<=0 or rect.size.y<=0:return
 var card: Dictionary=game.cards[id]
 var minion=card.kind=='minion'
 var k=rect.size.x/FRAME_SIZE.x
 var corner=-rect.size/2
 var bright=element_color(card.element)
 canvas.draw_set_transform_matrix(Transform2D(angle,rect.get_center()))
 var grid=5 if minion else 4
 rounded_card_picture(slice(creatures if minion else spells,int(card.art),grid,grid),Rect2(corner+Vector2(23,23)*k,Vector2(354,306)*k),24*k,tint)
 canvas.draw_texture_rect_region(CARD_UI,Rect2(corner,rect.size),frame_region(card),tint)
 if card.get('legendary',false):
  canvas.draw_texture_rect_region(CARD_UI,Rect2(corner+Vector2(52,-36)*k,Vector2(296,111)*k),Rect2(1024,1200,400,150),tint)
 outlined(card.name,Rect2(corner+Vector2(34,305)*k,Vector2(332,44)*k),int(33*k),Color('fff3d6')*tint)
 var title: String=card.get('ability','')
 if not title.is_empty():outlined(title,Rect2(corner+Vector2(36,360)*k,Vector2(328,36)*k),int(30*k),Color('ffd36e')*tint)
 var rule: String=card.get('short','')
 if not rule.is_empty():
  var area=Vector2(330,108)*k
  var text_lines=fit_lines(rule,area,int(33*k))
  var line_height=text_lines[0]*1.18
  var y=corner.y+400*k+(area.y-line_height*text_lines[1].size())/2+text_lines[0]*0.94
  for line in text_lines[1]:
   canvas.draw_string(game.body_font,Vector2(corner.x+35*k,y),line,HORIZONTAL_ALIGNMENT_CENTER,area.x,text_lines[0],Color('f3ead9')*tint)
   y+=line_height
 var icon=ability_icon(card)
 if not icon.is_empty():ui_icon(icon,corner+Vector2(200,549)*k,84*k,tint)
 if minion:
  ui_icon('heart',corner+Vector2(54,56)*k,112*k,tint)
  outlined(str(int(card.health)),Rect2(corner+Vector2(4,24)*k,Vector2(100,60)*k),int(58*k),tint)
  ui_icon('attack',corner+Vector2(58,543)*k,124*k,tint)
  outlined(str(int(card.attack)),Rect2(corner+Vector2(8,512)*k,Vector2(100,62)*k),int(58*k),tint)
  var guarded=1 if 'shield' in card.get('keywords',[]) else 0
  ui_icon('armor',corner+Vector2(343,543)*k,104*k,tint if guarded else tint*Color(0.62,0.62,0.68,1))
  outlined(str(guarded),Rect2(corner+Vector2(293,508)*k,Vector2(100,62)*k),int(50*k),tint)
 ui_icon(Rules.canonical_element(card.element),corner+Vector2(350,52)*k,88*k,tint)
 var cost=int(card.cost) if face_cost<0 else face_cost
 ui_icon('cost',corner+Vector2(200,44)*k,104*k,tint)
 outlined(str(cost),Rect2(corner+Vector2(150,14)*k,Vector2(100,60)*k),int(58*k),(Color('8dff9d') if cost<int(card.cost) else Color.WHITE)*tint)
 canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

# Nine-slice frame, so wide landscape slots keep the same metal thickness.
func paint_unit_face(unit: Dictionary,size: Vector2,attack: int) -> void:
 var card: Dictionary=game.cards[unit.id]
 var column=maxi(0,ELEMENT_ORDER.find(Rules.canonical_element(card.element)))
 var source=Rect2(column*204,1200,200,300)
 var edge=30.0
 var margin=minf(size.x,size.y)*0.15
 var xs=[0.0,margin,size.x-margin,size.x]
 var ys=[0.0,margin,size.y-margin,size.y]
 var us=[0.0,edge,200.0-edge,200.0]
 var vs=[0.0,edge,300.0-edge,300.0]
 for row in range(3):
  for side in range(3):
   var part=Rect2(xs[side],ys[row],xs[side+1]-xs[side],ys[row+1]-ys[row])
   canvas.draw_texture_rect_region(CARD_UI,part,Rect2(source.position+Vector2(us[side],vs[row]),Vector2(us[side+1]-us[side],vs[row+1]-vs[row])))
 var unit_size=minf(size.x,size.y*0.80)
 var big=unit_size*0.46
 var heart_at=Vector2(big*0.36,big*0.34)
 ui_icon('heart',heart_at,big)
 var life=Color.WHITE
 if unit.health<unit.max_health:life=Color('ff9c8c')
 elif unit.max_health>int(card.health):life=Color('9dffa6')
 outlined(str(maxi(0,int(unit.health))),Rect2(heart_at-Vector2(big*0.45,big*0.32),Vector2(big*0.9,big*0.6)),int(big*0.56),life)
 ui_icon(Rules.canonical_element(card.element),Vector2(size.x-unit_size*0.15,unit_size*0.15),unit_size*0.27)
 var attack_at=Vector2(big*0.38,size.y-big*0.36)
 ui_icon('attack',attack_at,big*1.10)
 outlined(str(attack),Rect2(attack_at-Vector2(big*0.45,big*0.32),Vector2(big*0.9,big*0.62)),int(big*0.56),Color('9dffa6') if attack>int(card.attack) else Color('ff9c8c') if attack<int(card.attack) else Color.WHITE)
 if unit.shield:
  var shield_at=Vector2(size.x-big*0.34,size.y-big*0.36)
  ui_icon('armor',shield_at,big*0.92)
  outlined('1',Rect2(shield_at-Vector2(big*0.45,big*0.34),Vector2(big*0.9,big*0.62)),int(big*0.48))
 else:
  var icon=ability_icon(card)
  if not icon.is_empty():ui_icon(icon,Vector2(size.x-unit_size*0.17,size.y-unit_size*0.17),unit_size*0.31)

func paint_inspect() -> void:
 var card_rect=inspect_rect()
 var card: Dictionary=game.cards[game.inspect_id]
 var details=Rect2(Vector2(card_rect.position.x,card_rect.end.y+8),Vector2(card_rect.size.x,111))
 canvas.draw_rect(Rect2(Vector2.ZERO,game.logical_size),Color(0.02,0.025,0.04,0.71))
 paint_card(game.inspect_id,card_rect)
 canvas.draw_style_box(style(Color('251c2b'),GOLD,11,2),details)
 var words=Rect2(details.position+Vector2(13,8),details.size-Vector2(26,38))
 var body=fit_lines(card.text,words.size,20)
 for i in range(body[1].size()):text(body[1][i],Rect2(words.position+Vector2(0,i*body[0]*1.18),words.size),body[0],PAPER,true)
 var hint=Rect2(details.position+Vector2(8,82),Vector2(details.size.x-16,23))
 card_text(element_hint(card.element),hint,15,element_color(card.element))
 var dismiss=Rect2(details.position+Vector2(0,116),Vector2(details.size.x,26))
 card_text('Toque fora para fechar',dismiss,15,PAPER)

func element_hint(element: String) -> String:
 if not ELEMENT_NAMES.has(element):return ''
 var wheel=Rules.ELEMENT_ADVANTAGE
 return '%s  ▲ %s  ▼ %s'%[ELEMENT_NAMES[element],ELEMENT_NAMES[wheel[element]],ELEMENT_NAMES[wheel.find_key(element)]]

func draw_card_picture(picture: AtlasTexture,window: Rect2,tint=Color.WHITE) -> void:
 var region=picture.region
 var scale=maxf(window.size.x/region.size.x,window.size.y/region.size.y)
 var crop=window.size/scale
 canvas.draw_texture_rect_region(picture.atlas,window,Rect2(region.get_center()-crop/2,crop),tint)

func radial_cooldown(center: Vector2,radius: float,remaining: float) -> void:
 var end_angle=-PI/2+TAU*(1-clampf(remaining/game.rules.REUSE_SECONDS,0,1))
 canvas.draw_circle(center,radius+3,Color('262036'))
 canvas.draw_arc(center,radius,-PI/2,3*PI/2,32,Color('5c5067'),2,true)
 if end_angle>-PI/2:canvas.draw_arc(center,radius,-PI/2,end_angle,32,Color('80e6ff'),4,true)
 canvas.draw_line(center,center+Vector2.from_angle(end_angle)*radius,Color.WHITE,2,true)

func drag_preview() -> Dictionary:
 var drag=game.drag
 if drag.is_empty() or game.screen!='battle' or game.done:return {}
 var target=game.target_at(game.pointer)
 if target.is_empty():return {}
 if drag.kind=='power' and game.power_locked(0,'power'):return {}
 if drag.kind=='unit' and not game.aim_target_check(drag.uid,target).ok:return {}
 if drag.kind=='card' and game.card_locked(0,drag.index):return {}
 var area=drag.kind=='card' and game.cards[drag.id].get('effect','') in ['aoe','blizzard']
 if not area and game.target_locked(target):return {}
 var label=game.rules.health_preview(0,drag,target)
 if label.is_empty():return {}
 var marker=label.right(1) if label.ends_with(' ▲') or label.ends_with(' ▼') else ''
 return {'text':label,'target':target,'marker':marker,'lethal':lethal_preview(label,target)}

# Whether the announced loss ends the target.
func lethal_preview(label: String,target: Dictionary) -> bool:
 if label.begins_with('+') or label.begins_with('ESCUDO') or label.ends_with('ARM'):return false
 var victim=game.rules.players[target.side] if target.get('hero',false) else game.rules.find_unit(target.side,target.uid)
 var loss=label.get_slice('−',label.count('−')).to_int()
 return victim!=null and loss>0 and loss>=int(victim.health)

func paint_skull(at: Vector2,size: float) -> void:
 var beat=1.0 if game.reduced_motion else 1.0+0.07*sin(clock*9)
 size*=beat
 canvas.draw_circle(at,size*0.66,Color(0.10,0.02,0.05,0.90),true,-1,true)
 canvas.draw_arc(at,size*0.66,0,TAU,40,Color('ff5a3c'),maxf(2,size*0.07),true)
 var bone=Color('fff3dc')
 var ink=Color('2a0a10')
 canvas.draw_circle(at-Vector2(0,size*0.10),size*0.36,bone,true,-1,true)
 canvas.draw_rect(Rect2(at+Vector2(-size*0.20,size*0.12),Vector2(size*0.40,size*0.27)),bone)
 for way in [-1,1]:canvas.draw_circle(at+Vector2(way*size*0.15,-size*0.06),size*0.105,ink,true,-1,true)
 canvas.draw_colored_polygon(PackedVector2Array([at+Vector2(0,size*0.03),at+Vector2(size*0.05,size*0.13),at+Vector2(-size*0.05,size*0.13)]),ink)
 for i in range(3):canvas.draw_line(at+Vector2((i-1)*size*0.10,size*0.24),at+Vector2((i-1)*size*0.10,size*0.39),ink,maxf(1.5,size*0.035))

func paint_drag_result(preview: Dictionary,wide=166.0) -> void:
 var at=target_center(preview.target)
 var marker: String=preview.marker
 var value: String=preview.text
 if not marker.is_empty() and unit_views.has(preview.target.get('uid',-1)):
  var unit=unit_views[preview.target.uid]
  var rect: Rect2=unit.get('draw_rect',unit.rect)
  var size=clampf(rect.size.x*0.34,22,40)
  var badge_center=rect.position+rect.size*Vector2(0.5,0.36)
  var badge_rect=Rect2(badge_center-Vector2.ONE*size/2,Vector2.ONE*size)
  var color=Color('92ffaf') if marker=='▲' else Color('ff946b')
  canvas.draw_style_box(style(Color('202330'),color,int(size/3),2),badge_rect)
  card_text(marker,badge_rect,int(size*0.64),color)
  at=rect.position+rect.size*Vector2(0.5,0.90)
  value=value.left(-2)
 if preview.get('lethal',false):
  var skull=clampf(layout.slot_sizes[1].x*0.62,46,84)
  paint_skull(at-Vector2(0,40+skull*0.70),skull)
 var label_rect=Rect2(at-Vector2(wide/2,40),Vector2(wide,35))
 canvas.draw_style_box(style(Color('292332'),GOLD,8,2),label_rect)
 text(value,label_rect,23,Color('a7f4bf') if value.begins_with('+') else Color('ffb69c'),true,true)

# Loss that a selection causes on a target, ready to paint.
func loss_on(side: int,selection: Dictionary,target: Dictionary) -> Dictionary:
 var label=game.rules.health_preview(side,selection,target)
 if label.is_empty():return {}
 return {'text':label,'target':target,'marker':label.right(1) if label.ends_with(' ▲') or label.ends_with(' ▼') else '','lethal':lethal_preview(label,target)}

# An area spell over the board announces the loss of every victim at once.
func area_preview() -> Array:
 var drag=game.drag
 if drag.get('kind','')=='card' and game.cards[drag.id].get('effect','')=='splash' and not game.card_locked(0,drag.index):
  # The creatures beside the target show what the wave does to them.
  var target=game.target_at(game.pointer)
  if target.is_empty() or target.get('hero',false) or not game.rules.can_play(0,drag.index,target).ok:return []
  return game.rules.neighbours(target).map(func(beside):return loss_on(0,drag.merged({'spill':true}),beside)).filter(func(item):return not item.is_empty())
 if drag.get('kind','')!='card' or game.cards[drag.id].get('effect','') not in ['aoe','blizzard'] or not layout.board_zone.has_point(game.pointer):return []
 if game.card_locked(0,drag.index):return []
 return game.rules.players[1].board.map(func(unit):return loss_on(0,drag,{'side':1,'uid':unit.uid})).filter(func(item):return not item.is_empty())

# The price of a trade, over the attacking creature.
func paint_counter(selection: Dictionary,target: Dictionary) -> void:
 if selection.get('kind','')!='unit' or not unit_views.has(int(selection.uid)):return
 var counter=game.rules.counter_preview(0,int(selection.uid),target)
 if counter.is_empty():return
 var rect: Rect2=unit_views[int(selection.uid)].rect
 if counter.lethal:paint_skull(rect.get_center()-Vector2(0,rect.size.y*0.10),clampf(rect.size.x*0.50,40,70))
 var tag=Rect2(Vector2(rect.get_center().x-62,rect.end.y-20),Vector2(124,31))
 canvas.draw_style_box(style(Color('292332'),Color('ff7a55') if counter.lethal else GOLD,8,2),tag)
 text(counter.text,tag,20,Color('ffb69c') if counter.text.begins_with('−') else Color('a7f4bf'),true,true)

func bounds_of(target: Dictionary) -> Rect2:
 if target.get('hero',false):return layout.player_hero if int(target.side)==0 else layout.enemy_hero
 if unit_views.has(int(target.get('uid',-1))):return unit_views[int(target.uid)].rect
 return Rect2(target_center(target)-Vector2.ONE*50,Vector2.ONE*100)

# The invitation to defend, or the shield that is already up.
func paint_guard(blow: Dictionary,now: bool) -> void:
 var bounds=bounds_of(blow.target)
 var guarded: bool=blow.has('guard')
 if not guarded and game.guard_left>0:
  # Recharging: a quiet mark, so nobody expects a defence that will not come.
  var small=Rect2(Vector2(bounds.get_center().x-31,bounds.position.y-(4 if game.portrait else 22) if blow.target.get('hero',false) else bounds.end.y-12),Vector2(62,26))
  canvas.draw_style_box(style(Color(0.07,0.07,0.11,0.86),Color('6b7488'),8,1),small)
  ui_icon('shield',small.position+Vector2(15,13),21,Color(0.55,0.58,0.68))
  outlined('%d s'%ceili(game.guard_left),Rect2(small.position+Vector2(25,2),small.size-Vector2(29,4)),17,Color('b9c2d6'))
  return
 var gold=Color('ffd84a')
 var rim=gold if now or guarded else Color('9fc4ff')
 if now or guarded:
  for band in range(3):canvas.draw_style_box(style(Color.TRANSPARENT,Color(rim,0.95-band*0.28),int(card_radius(bounds))+4+band*4,4),bounds.grow(5+band*4))
 var width=clampf(bounds.size.x*0.98,104,150)
 var top=bounds.position.y-(4 if game.portrait else 22) if blow.target.get('hero',false) else bounds.end.y-14
 var tag=Rect2(Vector2(bounds.get_center().x-width/2,top),Vector2(width,31))
 canvas.draw_style_box(style(Color('7a4a08') if now and not guarded else Color('1c2748'),rim,9,2),tag)
 ui_icon('shield',tag.position+Vector2(17,15),27)
 var label='−%d'%int(blow.guard) if guarded else 'AGORA!' if now else 'DEFENDER 1'
 outlined(label,Rect2(tag.position+Vector2(31,3),tag.size-Vector2(36,6)),21)

func paint_blows() -> void:
 for action in game.active_actions:
  if action.kind=='attack' and action.side==1 and not action.resolved:paint_guard(action,true)

func paint_intent() -> void:
 paint_blows()
 var plan: Dictionary=game.rival_intent
 if plan.is_empty() or not unit_views.has(int(plan.uid)):return
 var from: Vector2=unit_views[int(plan.uid)].rect.get_center()
 var to=target_center(plan.target)
 var left=clampf((game.rival_interval()-game.rival_elapsed)/game.INTENT_SECONDS,0,1)
 var red=Color('ff3524')
 var bounds: Rect2=layout.player_hero if plan.target.get('hero',false) else unit_views[int(plan.target.uid)].rect if unit_views.has(int(plan.target.uid)) else Rect2(to-Vector2.ONE*50,Vector2.ONE*100)
 arrow(from,from.lerp(to,1.0 if game.reduced_motion else 0.25+0.75*smoothstep(0.0,0.45,1.0-left)),red)
 # The frame closes on the target as the blow comes nearer.
 var gap=0.0 if game.reduced_motion else 22.0*left
 for band in range(3):canvas.draw_style_box(style(Color.TRANSPARENT,Color(red,0.95-band*0.28),int(card_radius(bounds))+4+band*4,4),bounds.grow(5+gap+band*4))
 var loss=loss_on(1,{'kind':'unit','uid':plan.uid,'guard':plan.get('guard',0)},plan.target)
 if loss.get('text','')=='−0':loss.text='SEM DANO'
 if not loss.is_empty():paint_drag_result(loss,150.0 if loss.text=='SEM DANO' else 124.0)
 paint_guard(plan,game.perfect_moment(plan))

# Orders already given, waiting for the creature or for the target.
func paint_prepared() -> void:
 for order in game.queued_attacks:
  if not unit_views.has(int(order.uid)):continue
  var rect: Rect2=unit_views[int(order.uid)].rect
  var to=target_center(order.target)
  var steps=maxi(3,int(rect.get_center().distance_to(to)/26))
  for i in range(1,steps):
   canvas.draw_circle(rect.get_center().lerp(to,float(i)/steps),4.0,Color('ffb35a',0.85),true,-1,true)
  canvas.draw_arc(to,30,0,TAU,32,Color('ffb35a',0.9),4,true)
  var tag=Rect2(Vector2(rect.get_center().x-60,rect.end.y-20),Vector2(120,27))
  canvas.draw_style_box(style(Color(0.05,0.04,0.09,0.94),Color('ffb35a'),8,2),tag)
  text('PREPARADO',tag,16,PAPER,true,true)

# The announced blow will not come.
func avoided(plan: Dictionary) -> void:
 var at=target_center(plan.target)
 add_number({'position':at-Vector2(0,46),'text':'ATAQUE EVITADO','color':Color('a7f4bf'),'age':0.0})
 if game.reduced_motion:return
 # The target relaxes its own guard; the hero lowers the hexagons.
 var saved=null if plan.target.get('hero',false) else game.rules.find_unit(0,int(plan.target.get('uid',-1)))
 if saved==null or saved.is_empty():vfx.signs.dome(at,300,0.70,'hero',1,Vector2.DOWN)
 else:vfx.signs.cook(vfx.signs.Recipes.GUARD.get(saved.id,[]),saved.id,at,Vector2.DOWN)

func paint_next_card(player: Dictionary) -> void:
 var next_id: String=game.rules.next_card(0)
 var rect: Rect2=layout.next_card
 var pad=6.0
 canvas.draw_style_box(style(Color(0.05,0.03,0.08,0.72),Color(GOLD,0.4),8,1),rect.grow(pad))
 if not next_id.is_empty():
  var card=game.cards[next_id]
  var creature=card.kind=='minion'
  var grid=5 if creature else 4
  rounded_card_picture(slice(creatures if creature else spells,int(card.art),grid,grid),rect,card_radius(rect),Color.WHITE)
  canvas.draw_style_box(style(Color.TRANSPARENT,element_color(card.element),int(card_radius(rect)),3),rect)
  ui_icon('cost',rect.position+Vector2(6,6),rect.size.x*0.50)
  outlined(str(game.rules.card_cost(0,next_id)),Rect2(rect.position+Vector2(6,6)-Vector2(20,14),Vector2(40,28)),int(rect.size.x*0.28))
 # One line below: above, it would touch the creatures on short screens.
 outlined('PRÓXIMA · %d'%player.deck.size(),Rect2(rect.position.x-30,rect.end.y+pad+3,rect.size.x+60,21),17,GOLD)

func combo_rect() -> Rect2:
 var bar=energy_bar()
 # Between the hand and the edge of the screen, with room for the label.
 var room=layout.h-(layout.h*0.948)
 var size=clampf(minf(bar.position.x-18,room-13),40,72)
 return Rect2(Vector2(bar.position.x-size-9,layout.h-size-13),Vector2.ONE*size)

func paint_combo(player: Dictionary) -> void:
 var rect=combo_rect()
 var center=rect.get_center()
 var radius=rect.size.x*0.44
 canvas.draw_circle(center,radius,Color(0.05,0.03,0.08,0.88),true,-1,true)
 canvas.draw_arc(center,radius,0,TAU,40,Color(GOLD,0.75),2.5,true)
 if player.chain.is_empty():
  for i in range(5):
   var at=center+Vector2.from_angle(-PI/2+i*TAU/5)*radius*0.58
   ui_icon(ELEMENT_ORDER[i],at,radius*0.52,Color(1,1,1,0.50))
 else:
  var color=element_color(player.chain)
  var beat=0.5 if game.reduced_motion else 0.5+0.5*sin(clock*5)
  canvas.draw_arc(center,radius+3,0,TAU,40,Color(color,0.35+0.5*beat),5,true)
  ui_icon(player.chain,center,radius*(1.65+0.08*beat))
 outlined('COMBO',Rect2(rect.position.x-10,rect.end.y-6,rect.size.x+20,17),14,GOLD)

func badge(center: Vector2,value: String,color: Color,radius=21.0) -> void:
 canvas.draw_circle(center,radius+2,Color('312317'));canvas.draw_circle(center,radius,color);canvas.draw_arc(center,radius,0,TAU,36,Color('e8d7a6'),2)
 text(value,Rect2(center-Vector2(radius,radius*0.77),Vector2(radius*2,radius*1.6)),int(radius*1.3),Color.WHITE,true,true)


# The life of a half: a number on the rail, over a bar that empties.
const LIFE_PLATE=preload("res://tavern_assets/royal/life_plate.webp")
# Cuts of the ornament: rounded end, beam, heart with its leaves, beam, rounded end.
const LIFE_CUTS=[0,70,156,628,714,784]
const LIFE_AXIS=201.0
# Right half of the golden rim of the heart in the art, from the dip to the tip.
const HEART_RIM=[Vector2(392,128),Vector2(414,104),Vector2(441,94),Vector2(471,98),Vector2(496,117),Vector2(507,148),Vector2(503,182),Vector2(484,220),Vector2(451,262),Vector2(392,311)]
var life_level=[1.0,1.0]
var life_trail=[1.0,1.0]
var life_clock=[0.0,0.0]
# The golden border of the arena, right half, on the 1086 x 1448 painting: from the
# socket (below) or the torch (above) to the gate of the river, halfway.
const LIFE_BORDER=[
 [Vector2(892,941),Vector2(940,929),Vector2(982,912),Vector2(1008,886),Vector2(1019,845),Vector2(1025,790),Vector2(1026,745),Vector2(1019,716),Vector2(1002,696)],
 [Vector2(812,172),Vector2(845,185),Vector2(885,195),Vector2(920,202),Vector2(950,212),Vector2(976,232),Vector2(996,251),Vector2(1003,278),Vector2(1014,310),Vector2(1021,350),Vector2(1025,390),Vector2(1027,500),Vector2(1026,592)]]
var life_paths=[]
var life_paths_for=Vector2.ZERO

# Both borders smoothed for this screen: points, normals and the length up to each point.
func life_border(side: int,wing: int) -> Dictionary:
 var screen=Vector2(layout.w,layout.h)
 if life_paths_for!=screen:
  life_paths_for=screen
  life_paths=[]
  for border in LIFE_BORDER:
   for way in [1,-1]:
    var line=PackedVector2Array()
    for point in border:line.append(Vector2(543+(point.x-543)*way,point.y)*screen/Vector2(1086,1448))
    for turn in range(2):
     var soft=PackedVector2Array([line[0]])
     for i in range(line.size()-1):
      soft.append(line[i].lerp(line[i+1],0.25));soft.append(line[i].lerp(line[i+1],0.75))
     soft.append(line[-1]);line=soft
    var normals=PackedVector2Array();var lengths=PackedFloat32Array();var total=0.0
    for i in range(line.size()):
     var tangent=(line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
     var normal=tangent.orthogonal()
     normals.append(normal)
     if i>0:total+=line[i-1].distance_to(line[i])
     lengths.append(total)
    life_paths.append({'points':line,'normals':normals,'lengths':lengths,'total':total,'strips':{}})
 return life_paths[side*2+wing]

# A strip along the border between two lengths. Bands mirror around the spine and go from
# the lit edge to the shaded one; the light comes from above, whichever way the border turns.
# What did not change since the last frame is drawn again without being rebuilt.
func life_strip(path: Dictionary,slot: int,from: float,to: float,bands: Array) -> void:
 if to-from<0.5:return
 var key=[from,to,bands]
 var strip: Dictionary=path.strips.get(slot,{})
 if strip.is_empty() or strip.key!=key:
  strip=build_life_strip(path,from,to,bands)
  strip.key=key
  path.strips[slot]=strip
 if not strip.indices.is_empty():RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),strip.indices,strip.points,strip.colors)

func build_life_strip(path: Dictionary,from: float,to: float,bands: Array) -> Dictionary:
 var spine=PackedVector2Array();var across=PackedVector2Array()
 for i in range(path.points.size()):
  var here: float=path.lengths[i]
  if i>0:
   var before: float=path.lengths[i-1]
   for cut in [from,to]:
    if cut>before and cut<here:
     var t: float=(cut-before)/(here-before)
     spine.append(path.points[i-1].lerp(path.points[i],t));across.append(path.normals[i-1].lerp(path.normals[i],t).normalized())
  if here>=from and here<=to:spine.append(path.points[i]);across.append(path.normals[i])
 var points=PackedVector2Array();var colors=PackedColorArray();var indices=PackedInt32Array()
 var wide=bands.size()
 for i in range(spine.size()):
  var lit=smoothstep(-0.45,0.45,across[i].dot(Vector2(-0.45,-0.89)))
  for n in range(wide):
   points.append(spine[i]+across[i]*bands[n][0]);colors.append(bands[wide-1-n][1].lerp(bands[n][1],lit))
  if i==0:continue
  for n in range(wide-1):
   var a=(i-1)*wide+n
   indices.append_array([a,a+1,a+wide,a+1,a+wide+1,a+wide])
 return {'points':points,'colors':colors,'indices':indices}

# The bar goes on around the arena, up to the middle, where the rival's begins.
func paint_life_border(side: int,filled: float,trail: float,top: Color,low: Color,tint: Color) -> void:
 var u: float=clampf(layout.life_scale[side],0.5,1.1)
 var inner=8.0*u
 var rim=13.0*u
 for wing in range(2):
  var path=life_border(side,wing)
  var total: float=path.total
  life_strip(path,0,0,total,[[rim+5*u,Color(0,0,0,0)],[rim,Color(0.08,0.02,0.03,0.75)],[-rim,Color(0.08,0.02,0.03,0.85)],[-rim-5*u,Color(0,0,0,0)]])
  life_strip(path,1,0,total,[[rim,Color('8a4a16')*tint],[rim-1.5*u,Color('ffe9a0')*tint],[inner+1.0*u,Color('c47a22')*tint],[inner,Color('2a0c10')],[-inner,Color('3a1418')],[-inner-1.0*u,Color('f2b84c')*tint],[-rim+1.5*u,Color('a35c1a')*tint],[-rim,Color('4a200c')*tint]])
  var burn=Color('ffe0ae')
  life_strip(path,2,filled*total,trail*total,[[inner-1,burn],[-inner+1,burn.darkened(0.45)]])
  life_strip(path,3,0,filled*total,[[inner-1,top.darkened(0.15)],[inner*0.35,top.lightened(0.28)],[-inner*0.35,top.lerp(low,0.4)],[-inner+1,low]])
  if filled>0.01 and filled<0.99:
   life_strip(path,4,maxf(0,filled*total-3*u),filled*total,[[inner-1,Color('ffe3b0')],[-inner+1,Color('ffb070')]])
  # A ruby closes the bar at the gate; below, a collar joins it to the socket.
  life_jewel(path.points[-1],15*u,tint)
  life_strip(path,5,0,7*u,[[rim+2.5*u,Color('ffe9a0')*tint],[0,Color('d08a2c')*tint],[-rim-2.5*u,Color('6a3410')*tint]])

func life_jewel(at: Vector2,size: float,tint: Color) -> void:
 var ring=[Vector2(0,-1.35),Vector2(1,0),Vector2(0,1.35),Vector2(-1,0)]
 var tones=[[Color('d8902e'),Color('ff7a78')],[Color('8a4a16'),Color('a00c2c')],[Color('6a3410'),Color('6a0620')],[Color('ffe59a'),Color('e63a50')]]
 for layer in range(2):
  var r=size*(1.0 if layer==0 else 0.62)
  for i in range(4):canvas.draw_colored_polygon(PackedVector2Array([at,at+ring[(i+3)%4]*r,at+ring[i]*r]),tones[(i+3)%4 if i!=0 else 3][layer]*tint)

# The life of each half: a cut heart on a golden beam, with the bar running to both sides.
func paint_life(side: int,player: Dictionary) -> void:
 var at: Vector2=layout.life[side]
 var still: bool=game.reduced_motion
 var share=clampf(player.health/30.0,0,1)
 var step=clampf(clock-life_clock[side],0,0.1)
 life_clock[side]=clock
 life_level[side]=share if still else lerpf(life_level[side],share,1-exp(-step*14))
 if absf(life_level[side]-share)<0.001:life_level[side]=share
 life_trail[side]=share if still else maxf(life_level[side],move_toward(life_trail[side],share,step*0.8))
 # The art is drawn at twice the size of the layout it comes from.
 var k: float=layout.life_scale[side]*0.5
 var danger=share<=0.34 and share>0
 var beat=pow(maxf(0,sin(clock*5)),2) if danger and not still else 0.0
 # Below, it ends at the sockets of the next card and the power.
 # Only the beams stretch, so the heart keeps its shape on any screen.
 var half=maxf(layout.w*(0.2083 if side==1 else (0.200 if game.portrait else 0.176)),320*k)
 var reach=half-15*k
 var thick=27*k
 var bar=Rect2(at-Vector2(reach,thick),Vector2(reach,thick)*2)
 # One length, from the heart to the middle of the border: the beam holds the first stretch.
 # The great heart needs no beam in front: all its life runs in the border, from the wings.
 var open: bool=side==1
 var beam=0.0 if open else reach-100*k
 var whole: float=beam+life_border(side,0).total
 var top=Color('f0304f').lerp(Color('ff9a3c'),0.25+0.6*beat if danger else 0.0)
 var low=Color('b00a2c').lerp(Color('b8280f'),0.5 if danger else 0.0)
 var tint=Color.WHITE.lerp(Color(1.35,0.85,0.75),beat*0.6)
 # Each beat of the great heart is seen running through the border.
 if side==1:top=top.lerp(Color('ff8a7a'),snappedf(great_heart.beat,0.25)*0.45)
 var around=func(level: float):return clampf((level*whole-beam)/(whole-beam),0,1)
 paint_life_border(side,around.call(life_level[side]),around.call(life_trail[side]),top,low,tint)
 if not open:canvas.draw_colored_polygon(capsule(bar),Color('16070f'))
 if not open and life_trail[side]-life_level[side]>0.004:life_fill(bar,100*k,minf(1,life_trail[side]*whole/beam),Color('ffe0ae'),Color('b98a5c'))
 if not open and life_level[side]>0.004:life_fill(bar,100*k,minf(1,life_level[side]*whole/beam),top,low)
 var ends=[at.x-half,at.x-half+70*k,at.x-236*k,at.x+236*k,at.x+half-70*k,at.x+half]
 for i in range(0 if open else 5):
  canvas.draw_texture_rect_region(LIFE_PLATE,Rect2(ends[i],at.y-LIFE_AXIS*k,ends[i+1]-ends[i],356*k),Rect2(LIFE_CUTS[i],0,LIFE_CUTS[i+1]-LIFE_CUTS[i],356),tint)
 # The small heart below beats when it can be reached; the great one needs no copy of itself.
 var knock: float=0.35 if still else pow(maxf(0,sin(clock*5.0)),2)*calling[side]
 if side==0 and calling[side]>0.01:
  life_heart(at,k*(1.0+knock*(0.09+0.06*calling[side])+0.08*call_heat*calling[side]),Color.WHITE.lerp(Color(1.4,1.25,1.1),knock*0.8))
 life_number(at+Vector2(0,-4)*k,player.health,false,side,84*k if side==0 else layout.great_heart.size.y*0.27)
 if player.armor>0:
  var armor_at=at+Vector2(128,62)*k
  ui_icon('armor',armor_at,116*k)
  life_number(armor_at+Vector2(0,-4)*k,player.armor,true,side,54*k)

# Only the heart of the plate, cut along its rim, so it can grow over the still beam.
func life_heart(at: Vector2,k: float,tint: Color) -> void:
 var line=PackedVector2Array(HEART_RIM)
 for i in range(HEART_RIM.size()-2,0,-1):line.append(Vector2(784-HEART_RIM[i].x,HEART_RIM[i].y))
 var places=PackedVector2Array()
 var spots=PackedVector2Array()
 for point in line:
  places.append(at+(point-Vector2(392,LIFE_AXIS))*k)
  spots.append(point/LIFE_PLATE.get_size())
 canvas.draw_colored_polygon(places,tint,spots,LIFE_PLATE)

func capsule(rect: Rect2) -> PackedVector2Array:
 var line=PackedVector2Array()
 var radius=rect.size.y/2
 for i in range(9):line.append(Vector2(rect.end.x-radius,rect.get_center().y)+Vector2.from_angle(-PI/2+PI*i/8)*radius)
 for i in range(9):line.append(Vector2(rect.position.x+radius,rect.get_center().y)+Vector2.from_angle(PI/2+PI*i/8)*radius)
 return line

# The stretch on the beam, from the heart, which hides its beginning.
func life_fill(bar: Rect2,hidden: float,level: float,top: Color,low: Color) -> void:
 var reach=lerpf(hidden,bar.size.x/2,level)
 var body=capsule(Rect2(bar.get_center()-Vector2(reach,bar.size.y/2),Vector2(reach*2,bar.size.y)))
 var colors=PackedColorArray()
 for point in body:colors.append(top.lerp(low,(point.y-bar.position.y)/bar.size.y))
 canvas.draw_polygon(body,colors)

func life_number(at: Vector2,value: int,armor: bool,side: int,size: float) -> void:
 var key=[armor,side]
 var shown: Array=hero_shown.get(key,[value,-9.0])
 if shown[0]!=value:shown=[value,clock]
 hero_shown[key]=shown
 var pulse=1.0
 if not game.reduced_motion:pulse+=0.45*pow(1.0-clampf((clock-shown[1])/0.38,0,1),2)
 canvas.draw_set_transform(at,0,Vector2.ONE*pulse)
 outlined(str(value),Rect2(-size,-size,size*2,size*2),int(size),Color('f2f7ff') if armor else Color('fff6e4'))
 canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

func clock_rect() -> Rect2:
 return Rect2(layout.w*0.012,layout.h*(0.076 if game.portrait else 0.088),clampf(layout.w*0.19,136,190),30)

# Time of the match and what comes next.
func paint_clock() -> void:
 var state=game.rules
 var phase: int=state.phase()
 var rect=clock_rect()
 var next: float=[state.SURGE_SECONDS,state.STORM_SECONDS,0.0][phase]
 var span: float=[state.SURGE_SECONDS,state.STORM_SECONDS-state.SURGE_SECONDS,state.STORM_STEP][phase]
 var left: float=state.storm_left if phase==2 else next-state.elapsed
 var color: Color=[Color('8fb4d8'),Color('54dcff'),Color('c58bff')][phase]
 var urgent: bool=left<=(3.0 if phase==2 else 10.0)
 var beat=1.0 if game.reduced_motion or not urgent else 0.65+0.35*sin(clock*9)
 canvas.draw_style_box(style(Color(0.05,0.03,0.09,0.86),Color(color,snappedf(beat,0.1)),9,2),rect)
 var fill=rect.grow(-4)
 fill.size.x*=clampf(1.0-left/span,0.02,1)
 canvas.draw_rect(fill,Color(color,0.24))
 var whole=ceili(maxf(0,left))
 var label='MARÉ %d:%02d'%[whole/60,whole%60] if phase==0 else 'TEMPESTADE %d:%02d'%[whole/60,whole%60] if phase==1 else 'RAIO −%d EM %d'%[state.storm_strikes+1,whole]
 outlined(label,rect.grow_individual(-7,-4,-7,-4),19)

# A ribbon crosses the free strip above the creatures: it hides no card and no number.
func paint_cutin() -> void:
 if cutin.is_empty():return
 var side: int=cutin.side
 var power: Dictionary=cutin.power
 var color: Color=Vfx.PALETTES[Vfx.style_of(power.fx)][1] if side==1 else GOLD
 var enter=1.0
 var leave=0.0
 if not game.reduced_motion:
  enter=1.0-pow(1.0-clampf(cutin.age/0.28,0,1),3)
  leave=pow(clampf((cutin.age-CUTIN_SECONDS+0.3)/0.3,0,1),2)
 var tall=layout.h*(0.088 if game.portrait else 0.098)
 var way=-1.0 if side==1 else 1.0
 var shift=way*layout.w*1.15*((1.0-enter)-leave)
 var y=layout.h*(0.168 if game.portrait else 0.163)
 var slant=tall*0.35
 var left=layout.w*0.05+shift
 var right=layout.w*0.95+shift
 var shape=PackedVector2Array([Vector2(left+slant,y),Vector2(right,y),Vector2(right-slant,y+tall),Vector2(left,y+tall)])
 var deep=color.darkened(0.72)
 canvas.draw_polygon(shape,PackedColorArray([Color(deep,0.97),Color(color.darkened(0.35),0.97),Color(color.darkened(0.35),0.97),Color(deep,0.97)]))
 shape.append(shape[0])
 canvas.draw_polyline(shape,color.lightened(0.35),3,true)
 # Light runs along the ribbon while it is on the screen.
 if not game.reduced_motion:
  for i in range(5):
   var run=fposmod(cutin.age*0.9+i*0.21,1.0)
   var at=lerpf(left+slant,right-tall,run)
   canvas.draw_line(Vector2(at,y+6+i*(tall-12)/4.0),Vector2(at+70,y+6+i*(tall-12)/4.0),Color(color.lightened(0.5),0.35*sin(run*PI)),2)
 var frame=Rect2(Vector2(left+slant+10,y-tall*0.10),Vector2.ONE*tall*1.2)
 canvas.draw_style_box(style(Color('140d18'),color.lightened(0.35),10,3),frame.grow(4))
 if side==1:rounded_card_picture(slice(creatures,int(game.cards[game.rules.OPPONENTS[game.opponent_id].portrait].art),5,5),frame,8,Color.WHITE)
 else:
  rounded_card_picture(slice(creatures,int(game.cards[champion()].art),5,5),frame,8,Color.WHITE)
 var words=Rect2(frame.end.x+14,y+tall*0.06,right-slant-frame.end.x-22,tall*0.52)
 var title: String=power.name.to_upper()
 outlined(title,words,int(tall*0.42),color.lightened(0.65))
 text(power.text,Rect2(words.position+Vector2(0,tall*0.52),Vector2(words.size.x,tall*0.34)),mini(int(tall*0.27),fitting_size(power.text,Vector2(words.size.x,tall*0.36))),PAPER,true)

func reveal_rect() -> Rect2:
 var height=layout.h*(0.150 if game.portrait else 0.245)
 return Rect2(Vector2(layout.w*0.014,layout.h*(0.112 if game.portrait else 0.137)),Vector2(height*CARD_RATIO,height))

func paint_reveal() -> void:
 if reveal.is_empty() or game.drag.size()>0:return
 var alpha=1.0
 var rect=reveal_rect()
 if not game.reduced_motion:
  var enter=1.0-pow(1.0-clampf(reveal.age/0.22,0,1),3)
  rect.position.x-=(1.0-enter)*rect.size.x*1.2
  rect.position.x-=pow(clampf((reveal.age-REVEAL_SECONDS+0.25)/0.25,0,1),2)*rect.size.x*1.3
 canvas.draw_style_box(style(Color(0.10,0.03,0.05,0.85),Color('ff7a55'),int(card_radius(rect))+4,3),rect.grow(5))
 paint_card(reveal.id,rect)

func paint_battle() -> void:
 var state=game.rules
 var plate=Rect2(layout.w*0.012,layout.h*0.01,layout.w*0.202,layout.h*0.078)
 var name_size=int(minf(plate.size.x*0.155,plate.size.y*0.34))
 paint_next_card(state.players[0])
 outlined('PODER · 1 DANO',Rect2(layout.power.position+Vector2(-34,layout.power.size.y+5),Vector2(layout.power.size.x+68,21)),17,GOLD)
 if game.tutorial_visible and game.selected_card<0 and game.drag.is_empty() and game.panel.is_empty():
  var guide=Rect2(layout.w*0.09,layout.h*0.414,layout.w*0.82,minf(42,layout.h*0.052))
  canvas.draw_style_box(style(INK,GOLD,6,1),guide)
  text('Arraste uma criatura ao campo. Toque nela e depois no alvo.',guide,fitting_size('Arraste uma criatura ao campo. Toque nela e depois no alvo.',guide.size-Vector2(24,10)),PAPER,true)
 var opponent: Dictionary=state.OPPONENTS[game.opponent_id]
 var portrait_index=int(game.cards[opponent.portrait].art)
 var portrait_size=minf(plate.size.y,plate.size.x*0.34)
 var portrait_rect=Rect2(plate.position,Vector2(portrait_size,portrait_size))
 rounded_card_picture(slice(creatures,portrait_index,5,5),portrait_rect,6,Color.WHITE)
 var name_rect=Rect2(plate.position+Vector2(portrait_size+4,0),Vector2(plate.size.x-portrait_size-4,plate.size.y))
 text(opponent.name,name_rect,mini(name_size,int(fitting_size(opponent.name,name_rect.size)*0.90)),GOLD,true,true)
 name_rect.position.y+=name_size*1.2
 text(opponent.element+' · dica',name_rect,mini(maxi(10,int(name_size*0.65)),fitting_size(opponent.element+' · dica',Vector2(name_rect.size.x-4,40))),PAPER,true)
 for side in range(2):paint_life(side,state.players[side])
 for uid in unit_views:
  var info=unit_views[uid];var rect: Rect2=info.get('draw_rect',info.rect);var unit=info.unit
  if info.side==0 and (game.selected_attacker==uid or (game.drag.get('kind','')=='unit' and game.drag.uid==uid)):
   paint_card_selection(rect)
  if unit.attacks==0 and unit.delay>0 and not game.active_actions.any(func(a):return a.kind=='attack' and a.uid==uid):
   canvas.draw_style_box(style(Color(0.03,0.02,0.07,0.28),Color.TRANSPARENT,int(card_radius(rect)),0),rect.grow(-rect.size.x*0.05))
   radial_cooldown(rect.position+rect.size*Vector2(0.5,0.47),rect.size.x*0.17,unit.delay)
  paint_wounds(rect.get_center()-Vector2(0,rect.size.y*0.03),rect.size*0.80,float(unit.health)/maxf(1,unit.max_health),vfx.signs.index_of(unit.id),vfx.signs.tint(vfx.signs.sheet(unit.id).tone))
  fx.status(unit,rect,info.ice_growth)
  if 'windfury' in unit.keywords and unit.attacks==2:outlined('×2',Rect2(rect.position+Vector2(rect.size.x*0.25,rect.size.y*0.02),Vector2(rect.size.x*0.5,24)),21,Color('9ffcf0'))
 paint_clock()
 paint_reveal()
 var opening=observed_match!=game.match_serial
 if opening:
  observed_match=game.match_serial
  ready_mask=0
  pulse_ends.fill(0)
  energy_pulse_end=0
 # The hand darkens and lights up again softly.
 var veil=1.0 if state.players[0].play_delay>0 else 0.0
 hand_veil=veil if game.reduced_motion else move_toward(hand_veil,veil,slide_delta*7.0)
 for hand in hand_views:
  if (game.drag.get('kind','')=='card' and game.drag.index==hand.index) or in_flight(hand.index):continue
  canvas.draw_set_transform_matrix(Transform2D(hand.angle,hand.rect.get_center())*Transform2D(0,-hand.rect.get_center()))
  var play_blocked=state.players[0].play_delay>0
  var card=game.cards[hand.id]
  var color=element_color(card.element)
  var ready=hand.ready
  var bit=1<<int(hand.index)
  if ready:
   if not opening and (ready_mask & bit)==0:
    pulse_ends[hand.index]=clock+0.6
   ready_mask|=bit
  else:ready_mask &= ~bit
  if ready:
   var echo=not state.players[0].chain.is_empty() and state.players[0].chain==Rules.canonical_element(card.element)
   var glow_color=color if echo else Color('6dff7a')
   var beat=1.0 if game.reduced_motion else 0.72+0.28*sin(clock*(6 if echo else 3))
   if pulse_ends[hand.index]>clock:beat=1.6
   for band in range(3):
    canvas.draw_style_box(style(Color.TRANSPARENT,Color(glow_color,snappedf(minf(1,beat*(0.62-band*0.18)),0.05)),int(card_radius(hand.rect)*1.1)+band*3,3),hand.rect.grow(1+band*3))
   if echo:
    var tag=Rect2(hand.rect.position+Vector2(hand.rect.size.x*0.22,hand.rect.size.y*0.44),Vector2(hand.rect.size.x*0.56,hand.rect.size.y*0.085))
    canvas.draw_style_box(style(Color(0.06,0.03,0.09,0.92),color,8,2),tag)
    outlined('COMBO',tag,int(tag.size.y*0.72),color.lightened(0.45))
  # A card still on its way from the pile keeps its light.
  var arriving=hand.index<deal_started.size() and deal_started[hand.index]!=null and not game.reduced_motion
  if hand_veil>0.02 and not arriving:
   canvas.draw_style_box(style(Color(0.025,0.02,0.035,snappedf(0.26*hand_veil,0.02)),Color.TRANSPARENT,int(card_radius(hand.rect)),0),hand.rect)
  if not play_blocked and not ready and hand.cost<=state.players[0].mana:
   var reason='Campo cheio' if hand.full else 'Sem alvo'
   text(reason,Rect2(hand.rect.position+hand.rect.size*Vector2(0,0.38),hand.rect.size),maxi(9,int(hand.rect.size.x*0.12)),PAPER,true,true)
  if hand.cost>state.players[0].mana:
   var tag=Rect2(hand.rect.position+hand.rect.size*Vector2(0.12,0.39),hand.rect.size*Vector2(0.76,0.14))
   canvas.draw_style_box(style(Color(0.05,0.04,0.09,0.90),Color('5c86c9'),8,1),tag)
   text('Falta %d'%int(hand.cost-state.players[0].mana),tag,int(tag.size.y*0.76),PAPER,true,true)
  if game.queued.get('index',-1)==hand.index:
   var tag=Rect2(hand.rect.position+hand.rect.size*Vector2(0.12,0.39),hand.rect.size*Vector2(0.76,0.14))
   canvas.draw_style_box(style(Color(0.05,0.04,0.09,0.94),Color('54dcff'),8,2),tag)
   text('A seguir',tag,int(tag.size.y*0.72),PAPER,true,true)
  if game.selected_card==hand.index:paint_card_selection(hand.rect)
  canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
 if game.drag.is_empty():
  if game.selected_card>=0:
   paint_targets({'kind':'card','index':game.selected_card,'id':state.players[0].hand[game.selected_card]})

 paint_table_call()
 paint_attack_targets()
 paint_prepared()
 paint_intent()
 if not game.reduced_motion:fx.trail()
 if not game.drag.is_empty():
  if game.drag.kind!='unit':paint_targets(game.drag)
  if game.drag.kind=='card':paint_drop_preview()
  if game.drag.kind=='card':
   if game.cards[game.drag.id].get('target','none')!='none':arrow(layout_hand_origin(),game.pointer,element_color(game.cards[game.drag.id].element))
   var held_rect=held_card_rect()
   face_cost=state.card_cost(0,game.drag.id)
   paint_card(game.drag.id,held_rect,0,Color.WHITE,true)
   face_cost=-1
   paint_card_selection(held_rect)

  else:
   arrow(game.drag.origin,game.pointer,Color('ed694a'))
  var area=area_preview()
  for item in area:paint_drag_result(item,layout.slot_sizes[1].x*0.94)
  var splash: bool=game.drag.kind=='card' and game.cards[game.drag.id].get('effect','')=='splash'
  var preview=drag_preview() if area.is_empty() or splash else {}
  if not preview.is_empty():
   paint_drag_result(preview)
   paint_counter(game.drag,preview.target)
 var p=state.players[0]
 if p.health<=10 and not game.reduced_motion:
  var strength=0.10+0.05*sin(clock*3.0)
  for band in range(10):
   canvas.draw_rect(Rect2(Vector2.ZERO,game.logical_size).grow(-band*3.0),Color(0.9,0.02,0.04,strength*(1-band/10.0)*3),false,3.1)
 if state.phase()==2:
  # The storm closes in from the edges.
  var dark=0.055 if game.reduced_motion else 0.055+0.02*sin(clock*1.7)
  for band in range(8):canvas.draw_rect(Rect2(Vector2.ZERO,game.logical_size).grow(-band*5.0),Color(0.45,0.20,0.95,dark*(8-band)),false,5.1)
 var bar=energy_bar()
 canvas.draw_style_box(style(Color(0.06,0.04,0.12,0.94),Color('bd904a'),int(bar.size.y/2),2),bar)
 if energy_pulse_end>clock:
  canvas.draw_style_box(style(Color.TRANSPARENT,Color(0.58,0.90,1,snappedf((energy_pulse_end-clock)/0.6,0.1)),int(bar.size.y/2)+3,4),bar.grow(3))
 var phase: int=state.phase()
 if phase>0:
  # The faster flow is seen on the bar itself.
  var flow=Color('54dcff') if phase==1 else Color('c58bff')
  var pulse=0.7 if game.reduced_motion else 0.55+0.35*sin(clock*(4.0+2.0*phase))
  for band in range(2):canvas.draw_style_box(style(Color.TRANSPARENT,Color(flow,snappedf(pulse*(1.0-band*0.45),0.1)),int(bar.size.y/2)+2+band*3,3),bar.grow(2+band*3))
  var chip=Rect2(bar.end.x-54,bar.position.y-17,50,22)
  canvas.draw_style_box(style(Color('1a1030'),flow,8,2),chip)
  outlined('×1,5' if phase==1 else '×2',chip.grow_individual(-3,-1,-3,-1),17)
 var total=int(p.max_mana)
 var label_width=bar.size.x*0.17
 var step=(bar.size.x-label_width-12)/total
 var charge=float(p.mana)+minf(1.0,game.energy_elapsed/state.energy_seconds())
 for i in range(total):
  var at=Vector2(bar.position.x+label_width+step*(i+0.5),bar.get_center().y)
  var filled=clampf(charge-i,0,1)
  var size=minf(step*1.08,bar.size.y*1.02)
  ui_icon('cost',at,size,Color(0.24,0.24,0.34,1))
  if filled>=1:ui_icon('cost',at,size)
  elif filled>0:
   var cell=Rect2(0,1520,128,128)
   canvas.draw_texture_rect_region(CARD_UI,Rect2(at.x-size/2,at.y+size*(0.5-filled),size,size*filled),Rect2(cell.position+Vector2(0,128*(1-filled)),Vector2(128,128*filled)),Color(0.62,0.72,0.95,1))
 outlined('%d/%d'%[p.mana,total],Rect2(bar.position+Vector2(6,0),Vector2(label_width,bar.size.y)),int(bar.size.y*0.62),Color('bfe6ff'))
 paint_combo(p)
 paint_crystals()

func layout_hand_origin() -> Vector2:
 var index=int(game.drag.get('index',0))
 return hand_views[index].base_rect.get_center()-Vector2(0,hand_views[index].base_rect.size.y*0.4) if index<hand_views.size() else layout.player_hero.get_center()

func energy_bar() -> Rect2:
 var width=minf(layout.w*0.80,600.0)
 return Rect2((layout.w-width)/2+(38 if game.portrait else 0),layout.h*0.954,width,clampf(layout.h*0.036,34,52))

func line_glow(a: Vector2,b: Vector2,color: Color,width=3.0) -> void:
 canvas.draw_line(a,b,Color(color,0.14),width*5)
 canvas.draw_line(a,b,Color(color,0.5),width*2)
 canvas.draw_line(a,b,color.lightened(0.5),width)

func paint_drop_preview() -> void:
 var player=game.rules.players[0]
 var index=int(game.drag.index)
 var card=game.cards[game.drag.id]
 if game.rules.card_cost(0,game.drag.id)>player.mana:return
 var rim=Color(0.55,1,0.76,0.8)
 var landing=Rect2()
 if card.kind=='minion' and game.rules.can_play(0,index).ok:
  var count=player.board.size()
  var first=floori((game.rules.MAX_BOARD-count-1)/2.0)
  for offset in range(count+1):
   canvas.draw_rect(layout.slots[0][first+offset],rim,false,3,true)
  if layout.player_drop.has_point(game.pointer):
   landing=layout.slots[0][first+game.drop_position(game.pointer)]
 elif card.kind=='spell':
  var target=game.target_at(game.pointer)
  if game.rules.can_play(0,index,target).ok and (card.get('target','none')=='none' or not game.target_locked(target)):
   if card.get('target','none')=='none':
    canvas.draw_rect(layout.board_zone,rim,false,3,true)
   if not target.is_empty() or layout.board_zone.has_point(game.pointer):
    var center=target_center(target) if not target.is_empty() else game.pointer
    landing=Rect2(center-layout.slot_sizes[0]/2,layout.slot_sizes[0])
 if landing.has_area():
  canvas.draw_rect(landing,Color(0.04,0.09,0.11,0.68))
  canvas.draw_rect(landing,rim,false,4,true)
  var creature=card.kind=='minion'
  var picture=slice(creatures if creature else spells,int(card.art),5 if creature else 4,5 if creature else 4)
  draw_card_picture(picture,landing.grow(-4),Color(1,1,1,0.40))

# How strongly each half calls for the blow, how far down the rival cloth it goes, and the aim on it.
var great_heart
var body
var calling=[0.0,0.0]
var call_reach=0.27
var call_heat=0.0

# The halves that the current selection can reach.
func called_sides() -> Array:
 if game.screen!='battle' or not game.panel.is_empty() or not game.inspect_id.is_empty() or game.rules.done:return []
 var hero=[{'side':0,'hero':true},{'side':1,'hero':true}]
 var drag: Dictionary=game.drag
 var index=int(drag.index) if drag.get('kind','')=='card' else game.selected_card if drag.is_empty() else -1
 if index>=0:
  var hand: Array=game.rules.players[0].hand
  if index>=hand.size() or game.cards[hand[index]].get('target','none')=='none':return []
  return [0,1].filter(func(side):return not game.target_locked(hero[side]) and game.rules.can_play(0,index,hero[side]).ok)
 if drag.get('kind','')=='power':
  return [0,1].filter(func(side):return not game.target_locked(hero[side]) and game.rules.can_power(0,hero[side]).ok)
 return [1] if manual_attack_targets().any(func(target):return target.get('hero',false)) else []

func aimed_side() -> int:
 if game.drag.is_empty():return -1
 var target=game.target_at(game.pointer)
 return int(target.side) if target.get('hero',false) else -1

func advance_call(delta: float) -> void:
 var sides=called_sides() if not layout.is_empty() else []
 var calm: bool=game.reduced_motion
 for side in range(2):
  var wanted=1.0 if side in sides else 0.0
  calling[side]=wanted if calm else move_toward(calling[side],wanted,delta*5.0)
 # Without creatures in the way, the whole half is the target.
 var open: bool=game.screen=='battle' and game.rules.players[1].board.is_empty()
 call_reach=lerpf(call_reach,0.40 if open else 0.27,1.0 if calm else 1.0-exp(-delta*8.0))
 var aim=aimed_side()
 call_heat=move_toward(call_heat,1.0 if aim in sides else 0.0,1.0 if calm else delta*7.0)
 if not layout.is_empty():room.call_table(Vector2(calling[0],calling[1]),call_reach,layout.great_heart,Color('ffc23d').lerp(Color('ff4a24') if aim!=0 else Color('7dff9a'),call_heat),0.0 if calm else clock,table.material)
 great_heart.advance(delta*game.speed)
 room.middle.material.set_shader_parameter('heart_beat',great_heart.beat)

# The free cloth of the rival, its heart, and the empty slots when nobody defends them.
func on_rival_table(point: Vector2) -> bool:
 if layout.enemy_hero.grow(8).has_point(point):return true
 if layout.great_heart.has_point(point) or layout.great_wings.has_point(point):return true
 return game.rules.players[1].board.is_empty() and Rect2(layout.w*0.06,layout.h*0.146,layout.w*0.88,layout.h*0.27).has_point(point)

# What the waving cloth means: the life above it is what the blow takes.
func paint_table_call() -> void:
 if calling[1]<=0.01:return
 var power: float=calling[1]
 var aimed=aimed_side()==1
 var tone=Color('ffdf74').lerp(Color('ff6a42'),call_heat)
 var still: bool=game.reduced_motion
 var bounds: Rect2=layout.enemy_hero
 if not aimed:
  var size=clampf(bounds.size.y*0.27,26,44)
  var sway=0.0 if still else sin(clock*4.0)*bounds.size.y*0.03
  var middle=bounds.position.y+bounds.size.y*0.64+sway
  outlined('ATACAR A MESA',Rect2(bounds.position.x,middle-size*0.65,bounds.size.x,size*1.3),int(size),Color(tone.lightened(0.55),power))
  # Chevrons climb from the words to the heart, where the screen has room for them.
  for i in range(3 if game.portrait else 0):
   var run=(i+(0.5 if still else fposmod(clock*1.3,1.0)))/3.0
   var y=lerpf(middle-size*0.85,bounds.position.y+bounds.size.y*0.10,run)
   var wing=size*0.42
   var line=PackedVector2Array([Vector2(bounds.get_center().x-wing,y+wing*0.55),Vector2(bounds.get_center().x,y),Vector2(bounds.get_center().x+wing,y+wing*0.55)])
   var seen=power*sin(run*PI)
   canvas.draw_polyline(line,Color(0.10,0.02,0.02,seen*0.7),9,true)
   canvas.draw_polyline(line,Color(tone,seen),5,true)

# The river takes the colour of the last card played and slowly returns to water.
const RIVER_SECONDS=5.0
var river_tint=Color('3fc4ff')
var river_left=0.0

func dye_river(element: String) -> void:
 river_tint=element_color(element)
 river_left=RIVER_SECONDS

func advance_river(delta: float) -> void:
 river_left=maxf(0.0,river_left-delta)
 var surface: ShaderMaterial=room.middle.material
 surface.set_shader_parameter('river_tint',river_tint)
 surface.set_shader_parameter('river_power',smoothstep(0.0,RIVER_SECONDS*0.6,river_left))
 surface.set_shader_parameter('river_clock',0.0 if game.reduced_motion else clock)

func manual_attack_targets() -> Array:
 if game.screen!='battle' or not game.panel.is_empty() or not game.inspect_id.is_empty():return []
 var uid=int(game.drag.uid) if game.drag.get('kind','')=='unit' else game.selected_attacker
 if uid<0 or not game.player_attack_readiness(uid).ok:return []
 return game.rules.enemy_targets(0).filter(func(target):return game.aim_target_check(uid,target).ok)

func paint_attack_targets() -> void:
 for target in manual_attack_targets():
  # The table answers with its own cloth, never with a frame.
  if target.get('hero',false) or not unit_views.has(target.uid):continue
  var bounds: Rect2=unit_views[target.uid].rect
  var pointed=bounds.grow(8).has_point(game.pointer) and not game.drag.is_empty()
  var beat=1.0 if game.reduced_motion or pointed else 0.72+0.28*sin(clock*6)
  var rim=Color('ff5b3a') if pointed else Color('ffdf74')
  var corner=int(card_radius(bounds))+4
  for band in range(4):
   canvas.draw_style_box(style(Color.TRANSPARENT,Color(rim,snappedf(beat*(0.95-band*0.24),0.05)),corner+band*4,5),bounds.grow(5+band*4))

func paint_targets(selection: Dictionary) -> void:
 var candidates=[]
 for uid in unit_views:candidates.append({'side':unit_views[uid].side,'uid':uid})
 for target in candidates:
  if game.target_locked(target):continue
  var valid=false
  if selection.kind=='card' and game.cards[selection.id].get('target','none')!='none':valid=game.rules.can_play(0,int(selection.index),target).ok
  elif selection.kind=='power':valid=game.rules.can_power(0,target).ok
  if valid:
   var center=target_center(target)
   canvas.draw_arc(center,67 if game.portrait else 72,0,TAU,48,Color(1,0.87,0.45,0.65 if game.reduced_motion else 0.65+sin(clock*7)*0.2),4)

func element_color(element: String) -> Color:
 return ELEMENT_COLORS.get(Rules.canonical_element(element),Color('b28bff'))

# A curved ribbon with chevrons that run towards the target.
func arrow(a: Vector2,b: Vector2,color: Color) -> void:
 var length=a.distance_to(b)
 if length<4:return
 var lift=clampf(length*0.16,12,80)
 var curve=func(t: float) -> Vector2:return a.lerp(b,t)-Vector2(0,sin(t*PI)*lift)
 var tip_direction: Vector2=(b-curve.call(0.94)).normalized()
 var neck=1.0-minf(0.3,30.0/length)
 var points=PackedVector2Array()
 for i in range(25):points.append(curve.call(neck*i/24.0))
 canvas.draw_polyline(points,Color(0.10,0.02,0.02,0.55),22,true)
 canvas.draw_polyline(points,color.darkened(0.25),14,true)
 canvas.draw_polyline(points,color.lightened(0.25),5,true)
 var count=clampi(int(length/46),2,14)
 var run=0.0 if game.reduced_motion else fposmod(clock*1.6,1.0)
 for i in range(count):
  var t=(i+run)/count*neck
  var at: Vector2=curve.call(t)
  var way: Vector2=(curve.call(minf(1.0,t+0.02))-at).normalized()
  var side=way.orthogonal()
  canvas.draw_polyline(PackedVector2Array([at-way*7+side*8,at+way*4,at-way*7-side*8]),Color(1,0.95,0.80,0.9),3.5,true)
 var normal=tip_direction.orthogonal()
 canvas.draw_colored_polygon(PackedVector2Array([b+tip_direction*7,b-tip_direction*38+normal*27,b-tip_direction*28,b-tip_direction*38-normal*27]),Color(0.10,0.02,0.02,0.75))
 canvas.draw_colored_polygon(PackedVector2Array([b,b-tip_direction*33+normal*20,b-tip_direction*25,b-tip_direction*33-normal*20]),color.lightened(0.15))

func collection_sprite(key: String,rect: Rect2,tint=Color.WHITE) -> void:
 var source: Rect2=COLLECTION_SPRITES[key]
 var edge=COLLECTION_HEADING_EDGE if key=='heading' else COLLECTION_BUTTON_EDGE
 var points=PackedVector2Array()
 var uvs=PackedVector2Array()
 var texture_size=COLLECTION_CONTROLS.get_size()
 for point in edge:
  points.append(rect.position+point*rect.size)
  uvs.append((source.position+point*source.size)/texture_size)
 canvas.draw_polygon(points,PackedColorArray([tint]),uvs,COLLECTION_CONTROLS)

func collection_card(info: Dictionary) -> void:
 var rect: Rect2=info.rect
 var size=rect.size
 paint_card(info.id,rect)
 if info.count>0:
  var copies=Rect2(rect.position+size*Vector2(0.40,0.845),size*Vector2(0.20,0.105))
  canvas.draw_style_box(style(Color('153354'),Color('bd9b50'),5,1),copies)
  outlined('×'+str(info.count),copies,maxi(9,int(size.x*0.12)))

func paint_collection() -> void:
 var w: float=layout.w
 var h: float=layout.h
 var header_height=minf(116.0,h*0.114)
 var heading_width=minf(460.0,w*0.49)
 collection_sprite('heading',Rect2((w-heading_width)/2,h*0.024,heading_width,header_height))
 var banner_width=minf(620.0,w*0.83)
 var banner=Rect2((w-banner_width)/2,h*0.136,banner_width,minf(41.0,h*0.038))
 canvas.draw_style_box(style(Color('2b180f'),Color('da9a39'),16,2),banner)
 var summary='%d / 30 cartas · até 2 cópias · lendárias únicas'%game.profile.deck.size()
 text(summary,Rect2(banner.position+Vector2(0,banner.size.y*0.13),banner.size),clampi(int(banner.size.y*0.57),14,23),Color('f9d781'),true,true)
 var guidance=Rect2(banner.position+Vector2(0,banner.size.y+4),Vector2(banner.size.x,minf(36.0,h*0.030)))
 collection_sprite('instructions',guidance)
 for item in collection_views:
  if game.card_unlocked(item.id):
   collection_card(item)
   collection_sprite('remove' if item.count>0 else 'add',item.action)
  else:
   var rect: Rect2=item.rect
   var card: Dictionary=game.cards[item.id]
   var minion=card.kind=='minion'
   var grid=5 if minion else 4
   rounded_card_picture(slice(creatures if minion else spells,int(card.art),grid,grid),rect,card_radius(rect),Color(0.36,0.34,0.42))
   var center=rect.get_center()
   var lock_size=rect.size.x*0.22
   canvas.draw_arc(center-Vector2(0,lock_size*0.15),lock_size*0.33,PI,TAU,16,GOLD,2,true)
   canvas.draw_rect(Rect2(center-Vector2(lock_size*0.5,0),Vector2(lock_size,lock_size*0.68)),GOLD)
   text('BLOQUEADA',item.action,maxi(9,int(rect.size.x*0.10)),PAPER,true,true)

func paint_collection_button(info: Dictionary) -> void:
 var rect: Rect2=info.rect
 var tint=Color.WHITE if info.enabled else Color(0.68,0.65,0.65,0.82)
 collection_sprite(info.id,rect,tint)
 if info.id=='filter' and game.collection_filter!=0:
  var label=Rect2(rect.position+rect.size*Vector2(0.32,0.19),rect.size*Vector2(0.63,0.58))
  canvas.draw_rect(label,Color('342117'))
  var font_size=mini(int(label.size.x*0.14),int(label.size.y*0.76))
  text(info.label,Rect2(label.position+Vector2(0,(label.size.y-font_size)/2),label.size),font_size,PAPER,true,true)

func paint_button(info: Dictionary) -> void:
 if game.screen=='collection' and COLLECTION_SPRITES.has(info.id):
  paint_collection_button(info)
  return
 var rect: Rect2=info.rect
 var enabled=info.enabled
 var primary=info.primary
 if info.id in ['opponent_tip','combo','clock']:return
 if info.id=='solar':
  var bar=energy_bar()
  canvas.draw_style_box(style(Color('703515'),Color('ffce60').lerp(Color.WHITE,0.25 if game.reduced_motion else 0.25+0.2*sin(clock*4)),8,2),bar)
  var spacing=(bar.size.x-12)/game.rules.players[0].max_mana
  for i in range(game.rules.players[0].max_mana):
   canvas.draw_rect(Rect2(bar.position.x+6+i*spacing,bar.end.y-6,spacing-2,3),GOLD)
  if energy_pulse_end>clock:canvas.draw_rect(bar.grow(2),Color(1,0.85,0.5,(energy_pulse_end-clock)/0.6),false,4,true)
  text('10/10   ·   '+info.label,Rect2(bar.position+Vector2(0,1),bar.size),int(bar.size.y*0.58),Color('fff0ba'),true,true)
  return
 if info.id=='power':
  var center=rect.get_center()
  var radius=rect.size.x/2
  var glow=0.0 if not enabled else 0.8 if game.reduced_motion else 0.55+0.35*sin(clock*4)
  if enabled:
   for band in range(3):canvas.draw_arc(center,radius+3+band*3,0,TAU,48,Color(1,0.62,0.22,glow*(0.8-band*0.25)),3.5,true)
  ui_icon('fire',center,rect.size.x*1.08,Color.WHITE if enabled else Color(0.42,0.40,0.48))
  var wait: float=game.rules.players[0].power_delay
  if wait>0:canvas.draw_arc(center,radius*0.80,-PI/2,-PI/2+TAU*(1-wait/game.rules.REUSE_SECONDS),40,Color('80e6ff'),6,true)
  var cost_at=rect.position+rect.size*Vector2(0.88,0.12)
  ui_icon('cost',cost_at,rect.size.x*0.46,Color.WHITE if enabled else Color(0.6,0.6,0.7))
  outlined('2',Rect2(cost_at-rect.size*0.2,rect.size*0.4),int(rect.size.x*0.25))
  return
 if info.id in ['settings','help','pause','emotes'] and game.screen=='battle' and game.panel.is_empty():
  var center=rect.get_center()
  var radius=rect.size.x/2
  canvas.draw_circle(center,radius,Color(0.07,0.04,0.10,0.86),true,-1,true)
  canvas.draw_arc(center,radius-1,0,TAU,40,GOLD,2.5,true)
  match info.id:
   'pause':
    for x in [-1,1]:canvas.draw_style_box(style(Color('f1dfb6ff'),Color.TRANSPARENT,2,0),Rect2(center+Vector2(x*radius*0.24-radius*0.12,-radius*0.38),Vector2(radius*0.24,radius*0.76)))
   'emotes':
    canvas.draw_colored_polygon(PackedVector2Array([center+Vector2(-0.30,0.12)*radius,center+Vector2(-0.34,0.60)*radius,center+Vector2(0.08,0.20)*radius]),PAPER)
    canvas.draw_style_box(style(Color('f1dfb6ff'),Color.TRANSPARENT,int(radius*0.3),0),Rect2(center+Vector2(-0.54,-0.46)*radius,Vector2(1.08,0.74)*radius))
    for x in [-1,0,1]:canvas.draw_circle(center+Vector2(x*0.26,-0.09)*radius,radius*0.085,Color('2a1a2e'),true,-1,true)
   _:outlined(info.label,Rect2(rect.position+Vector2(0,-1),rect.size),int(radius*1.08),PAPER)
  return
 var fill=Color('c9a362') if primary else Color('382a25')
 if not enabled:fill=fill.darkened(0.35)
 canvas.draw_style_box(style(fill,Color('e0c185') if enabled else Color('7f7162'),12,3),rect)
 canvas.draw_line(rect.position+Vector2(12,5),rect.position+Vector2(rect.size.x-12,5),Color(1,0.92,0.65,0.35),2)
 var font_size=25 if primary else 19
 if info.id=='settings': font_size=28
 if info.id=='power': font_size=13
 var lines=info.label.split('\n').size()
 var y=rect.position.y+(rect.size.y-font_size*1.16*lines)/2
 text(info.label,Rect2(rect.position.x+6,y,rect.size.x-12,rect.size.y),font_size,Color('35251b') if primary else PAPER,true,true)

# ------------------------------------------------------------------ result
# Boxes measured on the supplied paintings: [box on the painting, top in the plate atlas].
const RESULT_BUTTONS_AT=1.0
const RESULT_ART={
 'win':{'back':preload("res://tavern_assets/result/victory.jpg"),'plates':preload("res://tavern_assets/result/victory_plates.webp"),
  'head':Rect2(20,172,900,514),'middle':Vector2(700,1180),'first':684.0,'last':1528.0,
  'boxes':{'trophies':[Rect2(46,684,850,118),0],'rewards':[Rect2(54,802,836,408),122],'chest':[Rect2(88,1208,764,176),534],'home':[Rect2(154,1390,632,138),714]},
  'change':Rect2(205,709,79,52),'total':Rect2(604,708,72,54),'coins':Rect2(190,1040,210,66),'xp':Rect2(542,1040,210,66),'chest':Rect2(366,1238,300,56)},
 'lose':{'back':preload("res://tavern_assets/result/defeat.jpg"),'plates':preload("res://tavern_assets/result/defeat_plates.webp"),
  'head':Rect2(36,56,950,560),'middle':Vector2(630,1140),'first':624.0,'last':1332.0,
  'boxes':{'trophies':[Rect2(94,624,836,130),0],'rewards':[Rect2(134,754,756,432),134],'home':[Rect2(150,1186,722,146),570]},
  'change':Rect2(238,656,92,54),'total':Rect2(637,656,74,54),'coins':Rect2(256,1006,204,62),'xp':Rect2(568,1006,204,62)},
}
const RESULT_RIBBON=preload("res://tavern_assets/result/ribbon.webp")

func result_art() -> Dictionary:
 return RESULT_ART['win' if game.rules.outcome=='win' else 'lose']

# The background fills the window. The plates keep their proportions and share the spare height.
func result_layout() -> Dictionary:
 var art_info=result_art()
 var native: Vector2=art_info.back.get_size()
 var screen_rect: Rect2=game.board_transform.affine_inverse()*Rect2(Vector2.ZERO,game.size)
 var keys=['trophies','rewards','chest','home'] if game.chest_reward>=0 and art_info.boxes.has('chest') else ['trophies','rewards','home']
 var plates={}
 if game.portrait:
  var k=minf(screen_rect.size.x/native.x,layout.h/native.y)
  var origin=Vector2(screen_rect.get_center().x-native.x*k/2,screen_rect.position.y)
  var spare=maxf(0,layout.h-native.y*k)
  # Tall phones: the plates grow as far as the painted frame allows.
  var widest=0.0
  for key in keys:widest=maxf(widest,art_info.boxes[key][0].size.x)
  var zoom=clampf(1.0+0.45*spare/(native.y*k),1.0,maxf(1.0,0.93*native.x/widest))
  for key in keys:spare-=art_info.boxes[key][0].size.y*k*(zoom-1.0)
  # Short wins without a chest leave its room to the other plates.
  var free=maxf(0,spare)
  for key in art_info.boxes:
   if key not in keys:free+=art_info.boxes[key][0].size.y*k
  var y: float=art_info.first*k
  for index in range(keys.size()):
   var box: Rect2=art_info.boxes[keys[index]][0]
   y+=free/(keys.size()+1)
   var shown=box.size*k*zoom
   plates[keys[index]]={'rect':Rect2(origin+Vector2(box.get_center().x*k-shown.x/2,y),shown),'k':k*zoom}
   y+=shown.y
  return {'plates':plates,'screen':screen_rect,'k':k,'origin':origin}
 # Wide screens: the crest on the left, the plates on the right.
 var tall=0.0
 var wide=0.0
 for key in keys:
  tall+=art_info.boxes[key][0].size.y+14
  wide=maxf(wide,art_info.boxes[key][0].size.x)
 var scale_factor=minf(layout.h*0.94/tall,layout.w*0.47/wide)
 var head: Rect2=art_info.head
 var head_scale=minf(layout.w*0.46/head.size.x,layout.h*0.86/head.size.y)
 var y=(layout.h-tall*scale_factor)/2
 for key in keys:
  var box: Rect2=art_info.boxes[key][0]
  plates[key]={'rect':Rect2(Vector2(layout.w*0.745-box.size.x*scale_factor/2,y),box.size*scale_factor),'k':scale_factor}
  y+=(box.size.y+14)*scale_factor
 return {'plates':plates,'screen':screen_rect,'head':Rect2(Vector2(layout.w*0.255-head.size.x*head_scale/2,(layout.h-head.size.y*head_scale)/2),head.size*head_scale)}

func result_number(value: String,box: Rect2,plate: Dictionary,source: Rect2,color: Color,size: float) -> void:
 var rect=Rect2(plate.shown.position+(box.position-source.position)*plate.k,box.size*plate.k)
 outlined(value,rect,int(size*plate.k),color)

func paint_result() -> void:
 var outcome: String=game.rules.outcome
 var art_info=result_art()
 var back: Texture2D=art_info.back
 var native=back.get_size()
 var map=result_layout()
 var full: Rect2=map.screen
 var time=99.0 if game.reduced_motion else result_time
 var ribbon=Rect2(205,372,617,128)
 if game.portrait:
  # Only the band behind the plates absorbs the extra height.
  var k: float=map.k
  var bands: Vector2=art_info.middle
  var top=Rect2(full.position,Vector2(full.size.x,bands.x*k))
  var low=(native.y-bands.y)*k
  canvas.draw_texture_rect_region(back,top,Rect2(0,0,native.x,bands.x))
  canvas.draw_texture_rect_region(back,Rect2(full.position.x,top.end.y,full.size.x,maxf(1,full.size.y-top.size.y-low)),Rect2(0,bands.x,native.x,bands.y-bands.x))
  canvas.draw_texture_rect_region(back,Rect2(full.position.x,full.end.y-low,full.size.x,low),Rect2(0,bands.y,native.x,native.y-bands.y))
  ribbon=Rect2(map.origin+ribbon.position*k,ribbon.size*k)
 else:
  var crop=native.x*full.size.y/full.size.x
  canvas.draw_texture_rect_region(back,full,Rect2(0,clampf(native.y*0.62-crop/2,0,maxf(0,native.y-crop)),native.x,minf(crop,native.y)),Color(0.42,0.38,0.46))
  var head: Rect2=map.head
  canvas.draw_style_box(style(Color(0.05,0.02,0.05,0.7),GOLD,18,3),head.grow(8))
  canvas.draw_texture_rect_region(back,head,art_info.head)
  var ratio=head.size.x/art_info.head.size.x
  ribbon=Rect2(head.position+(ribbon.position-art_info.head.position)*ratio,ribbon.size*ratio)
 if outcome=='draw':
  canvas.draw_texture_rect(RESULT_RIBBON,ribbon,false)
  outlined('EMPATE',ribbon,int(ribbon.size.y*0.92),Color('dfe5ee'))
 if not game.reduced_motion:paint_result_motes(full,outcome=='win')
 if time>0.9:
  var line=Rect2(layout.w*0.5-minf(330,layout.w*0.46),layout.h-42,minf(660,layout.w*0.92),32)
  canvas.draw_style_box(style(Color(0.05,0.02,0.05,0.78),Color(GOLD,0.6),9,1),line)
  text(result_summary(),line,mini(20,fitting_size(result_summary(),line.size-Vector2(20,6))),PAPER,true)
 var order=0
 for key in map.plates:
  var plate: Dictionary=map.plates[key]
  var entry: Array=art_info.boxes[key]
  var t=clampf((time-0.22-order*0.17)/0.34,0,1)
  order+=1
  if t<=0:continue
  # Each plate drops in with a small overshoot; buttons answer the finger.
  var grow=1.0+0.16*pow(1.0-t,2)
  if key in ['chest','home']:
   var held=game.press.get('id','')==('chests' if key=='chest' else 'home')
   if held:grow*=0.965
   elif time>RESULT_BUTTONS_AT and key=='home' and not game.reduced_motion:grow*=1.0+0.010*sin(clock*3.2)
  var rect: Rect2=plate.rect
  var shown=Rect2(rect.get_center()-rect.size*grow/2,rect.size*grow)
  shown.position.y+=26*pow(1.0-t,3)
  var source: Rect2=entry[0]
  canvas.draw_texture_rect_region(art_info.plates,shown,Rect2(source.position.x,entry[1],source.size.x,source.size.y),Color(1,1,1,t))
  if t<1:continue
  plate={'shown':shown,'k':shown.size.x/source.size.x}
  match key:
   'trophies':
    var change: int=game.trophy_change
    result_number('%+d'%change if change!=0 else '0',art_info.change,plate,source,Color('ffe08a') if change>0 else Color('ff5a4d') if change<0 else PAPER,52)
    result_number(str(int(game.profile.trophies)),art_info.total,plate,source,Color('ffe08a'),46)
   'rewards':
    var count=1.0 if game.reduced_motion else smoothstep(0,0.55,time-0.72)
    var coins: int=game.result_coins
    var xp: int=game.result_xp
    result_number('+%d'%roundi(coins*count),art_info.coins,plate,source,Color('ffe791'),58)
    result_number('+%d'%roundi(xp*count),art_info.xp,plate,source,Color('ffe791'),58)
   'chest':
    var box: Rect2=art_info.chest
    var name_rect=Rect2(shown.position+(box.position-source.position)*plate.k,box.size*plate.k)
    var label: String='BAÚ '+game.CHEST_NAMES[game.chest_reward].to_upper()
    var font_size=int(43*plate.k)
    var width=game.title_font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
    outlined(label,Rect2(name_rect.position,Vector2(minf(width+2,name_rect.size.x),name_rect.size.y)),font_size,Color('ffe791'))

# What the player did in the duel, in one line.
func result_summary() -> String:
 var seconds=int(game.rules.elapsed)
 var parts=['%d:%02d de duelo'%[seconds/60,seconds%60]]
 if game.duel_best>0:parts.append('maior golpe %d'%game.duel_best)
 if game.duel_guards>0:parts.append('%d defesa%s'%[game.duel_guards,'' if game.duel_guards==1 else 's'])
 if game.duel_perfect>0:parts.append('%d perfeita%s'%[game.duel_perfect,'' if game.duel_perfect==1 else 's'])
 return ' · '.join(parts)

# Gold falls on a victory; embers rise from a defeat.
func paint_result_motes(full: Rect2,won: bool) -> void:
 for i in range(22):
  var lane=fposmod(i*0.6180,1.0)
  var cycle=fposmod(result_time*(0.10+0.05*fposmod(i*0.37,1.0))+i*0.271,1.0)
  var x=full.position.x+full.size.x*lane+sin(result_time*1.3+i)*14
  var y=full.position.y+full.size.y*(cycle if won else 1.0-cycle)
  var glow_color=Color('ffd86a') if won else Color('ff7a2a')
  glow_color.a=sin(cycle*PI)*0.75
  var size=2.0+2.6*fposmod(i*0.43,1.0)
  canvas.draw_circle(Vector2(x,y),size*2.3,Color(glow_color,glow_color.a*0.22))
  canvas.draw_circle(Vector2(x,y),size,glow_color)

# Carved wood, double gold rim and a crystal on the crest: the same material as the board.
func panel_frame(rect: Rect2) -> void:
 canvas.draw_style_box(style(Color('140d18'),Color('6b4a22'),24,3),rect.grow(9))
 canvas.draw_style_box(style(Color('241722'),Color('e0b45c'),18,3),rect)
 for i in range(10):
  canvas.draw_style_box(style(Color(0.55,0.32,0.20,0.030),Color.TRANSPARENT,16,0),Rect2(rect.position+Vector2.ONE*5,Vector2(rect.size.x-10,(rect.size.y-10)*(1.0-i*0.1))))
 canvas.draw_style_box(style(Color.TRANSPARENT,Color(0.88,0.70,0.36,0.30),13,1),rect.grow(-9))
 for corner in [rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]:
  card_icon('earth',corner,13,Color('e0b45c'))
 ui_icon('crystal',Vector2(rect.get_center().x,rect.position.y-3),54)

func paint_panel() -> void:
 if game.panel=='result':
  paint_result()
  return
 canvas.draw_rect(Rect2(Vector2.ZERO,game.logical_size),Color(0.01,0.02,0.04,0.70))
 var rect=panel_rect()
 panel_frame(rect)
 if game.panel=='pause':text('Partida pausada',Rect2(rect.position+Vector2(25,35),Vector2(rect.size.x-50,45)),30,PAPER,true,true)
 elif game.panel=='settings':text('Configurações',Rect2(rect.position+Vector2(25,35),Vector2(rect.size.x-50,45)),30,PAPER,true,true)
 elif game.panel=='campaign':paint_campaign(rect)
 elif game.panel in HOME_PANELS:
  var heading=Rect2(rect.position+Vector2(35,35),Vector2(rect.size.x-100,52))
  text(HOME_PANELS[game.panel],heading,30,GOLD,true,true)
  var area=Rect2(rect.position+Vector2(45,104),Vector2(rect.size.x-90,104))
  if game.panel in ['rewards','shop']:
   text('%d moedas · %d XP · %d troféus'%[game.profile.coins,game.profile.xp,game.profile.trophies],area,22,GOLD,true,true)
  else:
   var daily: Dictionary=game.profile.daily
   for index in range(3):
    var title: String
    match index:
     0:title='Conclua 3 duelos'
     1:title='Vença usando '+game.DAILY_ELEMENT_NAMES[daily.element]
     _:title='Cause 45 de dano'
    var row=Rect2(rect.position+Vector2(35,110+index*103),Vector2(320,30))
    text(title,row,22,PAPER,false,true)
    row.position.y+=32
    text('%d / %d  ·  +%d moedas'%[daily.progress[index],game.DAILY_GOALS[index],game.DAILY_COINS[index]],row,19,GOLD)
    row.position.y+=26
    text('Baú '+game.CHEST_NAMES[game.DAILY_CHESTS[index]],row,17,PAPER)
 elif game.panel=='chest_reveal':
  var lone: bool=game.chest_cards.size()==1
  text('Carta da campanha' if lone else 'Conteúdo do baú',Rect2(rect.position+Vector2(25,32),Vector2(rect.size.x-50,40)),30,GOLD,true,true)
  for i in range(game.chest_cards.size()):
   var reward=game.chest_cards[i]
   var progress=1.0 if game.reduced_motion else smoothstep(0.0,0.3,game.chest_time-i*0.16)
   var card_rect=Rect2(rect.position+Vector2(209 if lone else 48+i*161,105+(1-progress)*18),Vector2(142,195))
   if progress>0:
    paint_card(reward.id,card_rect,0,Color(1,1,1,progress))
   var label='+%d moedas'%reward.coins if reward.coins>0 else 'NOVA CARTA'
   if progress>=0.99:text(label,Rect2(rect.position+Vector2(205 if lone else 44+i*161,313),Vector2(150,32)),18,GOLD,true,true)
 elif game.panel=='credits':
  text('Créditos',Rect2(rect.position+Vector2(25,30),Vector2(rect.size.x-50,45)),30,GOLD,true,true)
  var y=92.0
  for item in CREDITS:
   text(item[0],Rect2(rect.position+Vector2(45,y),Vector2(rect.size.x-90,26)),19,Color('ffd77a'),false,true)
   wrapped(item[1],Rect2(rect.position+Vector2(45,y+27),Vector2(rect.size.x-90,item[2])),17,PAPER)
   y+=27+item[2]
 for button_info in buttons:
  if button_info.id in game.PANEL_BUTTONS[game.panel]:paint_button(button_info)
