extends SceneTree

class HapticTavern extends "res://scripts/tavern_game.gd":
 var patterns=[]
 func vibrate(pattern: Variant) -> void:
  patterns.append(pattern)

var failures=0
func _initialize() -> void:call_deferred('run')
func run() -> void:
 var game=load('res://scenes/tavern.tscn').instantiate();root.add_child(game)
 await process_frame
 game.speed=2.0
 game.sound_on=false;game.audio_engine.set_enabled(false)
 game.start_match()
 game.reduced_motion=false
 for i in range(18):game.view.burst(Vector2(50,50),Color.GOLD)
 game.view.tick(0.01)
 if game.view.bursts.size()!=6 or game.view.torches.size()!=2:
  push_error('Particle pool exceeded its budget');failures+=1
 game.reduced_motion=true
 game.view.stop_motion()
 game.view.tick(0.01)
 if game.view.bursts.any(func(n):return n.visible or n.emitting) or game.view.torches.any(func(n):return n.emitting):
  push_error('Reduced motion left particles running');failures+=1
 game.reduced_motion=false
 check_summon_attack(game)
 check_elemental_drag(game)
 check_stage(game)
 check_unique(game)
 check_combat_reading(game)
 await check_finale(game)
 var ids=game.cards.keys().filter(func(id):return game.cards[id].kind!='trap')
 for id in ids:
  print("FX CARD: ",id)
  game.start_match();game.rules.players[0].mana=10;game.rules.players[0].max_mana=10
  game.rules.players[0].health=20
  game.rules.players[0].hand=[id]
  game.rules.spawn(0,'stoneguard');game.rules.spawn(1,'stoneguard')
  game.view.prepare()
  var card=game.cards[id];var target={}
  match card.get('target','none'):
   'enemy':target={'side':1,'hero':true}
   'enemy_minion':target={'side':1,'uid':game.rules.players[1].board[0].uid}
   'friendly':target={'side':0,'hero':true}
   'friendly_minion':target={'side':0,'uid':game.rules.players[0].board[0].uid}
  var valid=game.rules.can_play(0,0,target)
  if not valid.ok:push_error('Fixture invalid: '+id);failures+=1;continue
  game.request_play(0,target)
  await finish_animation(game)
  if not game.active_actions.is_empty() or game.view.effect_history[-1].id!=id:push_error('Animation did not complete: '+id);failures+=1
  if card.kind=='minion' and not game.rules.players[0].board.is_empty():
   var unit=game.rules.players[0].board[-1]
   var victim={'side':1,'hero':true} if game.rules.players[1].board.is_empty() else {'side':1,'uid':game.rules.players[1].board[0].uid}
   if game.rules.can_attack(0,unit.uid,victim).ok:
    game.request_attack(unit.uid,victim)
    await finish_animation(game)
  for voice in game.audio_engine.voices:
   if is_instance_valid(voice):voice.stop()
 # Lethal spell effects keep the element that actually killed the target.
 for spell in ['fireball','frost','bolt','vortex']:
  game.start_match();game.rules.players[0].mana=10;game.rules.players[0].hand=[spell]
  var victim=game.rules.spawn(1,'stoneguard');victim.health=1
  victim.shield=false
  game.view.prepare()
  game.request_play(0,{'side':1,'uid':victim.uid})
  game.advance_actions(0.53)
  var remains=game.view.ghosts.filter(func(g):return g.uid==victim.uid)
  var card=game.cards[spell]
  if remains.is_empty() or remains[0].element!=card.element or remains[0].fx!=card.get('fx',card.element):
   push_error('Wrong death element or visual style: '+spell);failures+=1
 print('Fire, ice, lightning and shadow death profiles checked')
 # A multi-kill banner depends on actual enemy deaths in one resolution.
 for count in [1,2,3]:
  game.start_match();game.rules.players[0].mana=10;game.rules.players[0].hand=['meteor']
  for i in range(count):game.rules.spawn(1,'wolf').health=1
  game.view.prepare()
  game.request_play(0,{})
  game.advance_actions(0.53)
  var banners=game.view.floats.filter(func(f):return f.text.begins_with('QUEDA'))
  var expected='QUEDA DUPLA' if count==2 else 'QUEDA MÚLTIPLA'
  if (count==1 and not banners.is_empty()) or (count>1 and (banners.size()!=1 or banners[0].text!=expected)):
   push_error('Wrong defeat banner for '+str(count)+' deaths');failures+=1
 game.start_match();game.rules.players[0].mana=10;game.view.prepare()
 game.request_solar()
 await finish_animation(game)
 if not game.active_actions.is_empty() or game.view.effect_history[-1].id!='solar':
  push_error('Solar timeline did not finish');failures+=1
 # A real lethal action opens the victory panel with live units still on the board.
 game.start_match();game.rules.spawn(0,'dragon');game.rules.spawn(1,'wolf')
 game.rules.players[0].mana=10;game.rules.players[0].hand=['fireball']
 game.rules.players[1].health=1;game.view.prepare()
 game.request_play(0,{'side':1,'hero':true})
 await finish_animation(game)
 if game.panel!='result' or game.rules.outcome!='win':push_error('Victory panel did not open');failures+=1
 for node in game.view.nodes.values():
  if node.z_index>=game.overlay.z_index:push_error('Card art overlaps result');failures+=1
 if game.audio_engine.action_clip('wolf','bite')!='bite_hit' or game.audio_engine.action_clip('golem','earth')!='stone_hit' or game.audio_engine.action_clip('beetle','steel')!='steel_heavy':push_error('Wrong creature sound family');failures+=1
 print('Victory layers and creature audio profiles checked')
 # Rapid hits merge by target. Health warnings must survive a simultaneous first hit.
 game.start_match()
 game.reduced_motion=false
 game.view.prepare()
 var snapshot=game.rules.players.duplicate(true)
 game.rules.players[1].health=9
 var hit={'kind':'damage','amount':3,'element':'fire','target':{'side':1,'hero':true}}
 game.view.ingest([hit,hit],snapshot)
 if game.view.floats.size()!=1 or game.view.floats[0].text!='−6' or game.view.banners!=['PRIMEIRO SANGUE','MESA RIVAL EM PERIGO']:
  push_error('Incorrect damage accumulation or event order');failures+=1
 var advantaged=hit.duplicate()
 advantaged.modifier=1
 game.view.ingest([advantaged],snapshot)
 if game.view.floats.size()!=2 or game.view.floats[1].text!='−3 ▲':
  push_error('Elemental and neutral numbers must retain distinct markers');failures+=1
 if not is_equal_approx(game.view.battle_delta(0.04),0.04):
  push_error('Light hits must not trigger hit-stop, even when their number is combined');failures+=1
 check_hit_feedback(game)
 game.start_match()
 game.view.ingest([hit],game.rules.players.duplicate(true))
 var sprite=game.view.floats[0].sprite
 game.view.tick(2)
 game.view.ingest([hit],game.rules.players.duplicate(true))
 if game.view.floats[0].sprite!=sprite:push_error('Floating number was not reused');failures+=1
 game.activate_button('motion')
 hit.amount=9
 game.view.ingest([hit],game.rules.players.duplicate(true))
 if game.view.battle_delta(0.02)!=0.02 or game.view.camera_offset()!=Vector2.ZERO:
  push_error('Reduced motion still triggers hit-stop or shake');failures+=1
 game.activate_button('motion')
 game.start_match()
 if not game.view.banners.is_empty() or game.view.first_blood:
  push_error('Rematch inherited event banners');failures+=1
 check_haptic_routes()
 check_status_feedback(game)
 check_environment(game)
 check_signatures(game)
 if game.view.element_hint('wind')!='Vento  ▲ Água  ▼ Terra' or game.view.element_color('water')==game.view.element_color('wind'):
  push_error('Inspect must show the canonical element, matchup names and color');failures+=1
 # Run the review loop through normal card scheduling, including random targets.
 game.active_actions.clear()
 for id in game.QA_SPELLS:
  game.advance_spell_preview(1.0)
  if game.active_actions.size()!=1 or game.active_actions[0].id!=id:
   push_error('Preview skipped '+id);failures+=1;break
  game.advance_spell_preview(0.53)
  if not game.active_actions[0].resolved:
   push_error('Preview missed impact for '+id);failures+=1
  game.advance_spell_preview(1.0)
 if game.qa_spell_index!=0:
  push_error('Spell preview failed to loop');failures+=1
 print('FX RESULT: ',ids.size(),' card timelines completed; ',failures,' failures')
 game.queue_free();await process_frame;quit(1 if failures else 0)

func finish_animation(game) -> void:
 for frame in range(600):
  if game.active_actions.is_empty():return
  await process_frame
 push_error('Animation timed out')
 failures+=1

func check_summon_attack(game) -> void:
 game.start_match()
 game.rules.players[0].mana=10
 game.rules.players[0].hand=['wolf']
 game.view.prepare()
 game.request_play(0)
 game.advance_actions(0.53)
 var unit=game.rules.players[0].board[-1]
 var hero={'side':1,'hero':true}
 game.request_attack(unit.uid,hero)
 if game.active_actions.size()!=2 or unit.delay!=0:
  push_error('Summon must schedule an immediate hero attack without starting cooldown before impact');failures+=1
 game.advance_actions(0.39)
 if game.rules.players[1].health!=30-unit.attack or unit.delay!=game.rules.REUSE_SECONDS or game.view.effect_history[-1].kind!='attack':
  push_error('Immediate hero attack must deal damage and start cooldown at impact');failures+=1


# Each half of the table is the life of its player.
func check_living_table(game) -> void:
 game.start_match()
 game.view.prepare()
 var struck=game.rules.players.duplicate(true)
 game.rules.players[0].health=18
 game.view.ingest([{'kind':'damage','amount':12,'element':'fire','target':{'side':0,'hero':true}}],struck)
 if game.view.table.hits[0]<=0 or game.view.table.skins[0].x!=12 or game.view.table.skins[1]!=Vector4.ZERO:
  push_error('A blow must light and burn only the half that was struck');failures+=1
 for step in range(60):game.view.table.advance(0.05)
 if absf(game.view.table.harm[0]-0.4)>0.01 or game.view.table.harm[1]!=0 or game.view.table.hits[0]!=0:
  push_error('The cracks must follow the lost life');failures+=1
 game.view.life_level=[0.2,0.3]
 game.start_match()
 if game.view.life_level!=[1.0,1.0] or game.view.life_trail!=[1.0,1.0] or game.view.table.harm[0]!=0:
  push_error('A new match must start with whole tables and full life plates');failures+=1

# The bar goes round the arena: both wings end halfway, where the rival's begin, and mirror each other.
func check_life_border(game) -> void:
 game.start_match()
 game.view.prepare()
 var layout=game.view.layout
 for side in range(2):
  var right=game.view.life_border(side,0)
  var left=game.view.life_border(side,1)
  var gate: Vector2=right.points[-1]
  # It leaves from the heart of its owner, with no gap.
  var root: Rect2=layout.great_heart.grow_individual(layout.w,8,layout.w,8) if side==1 else Rect2(layout.life[0],Vector2.ZERO).grow(70*layout.life_scale[0])
  if not root.has_point(right.points[0]):
   push_error('Each life border must be born from its heart');failures+=1
  if absf(gate.y/layout.h-0.4475)>0.05 or absf(gate.x+left.points[-1].x-layout.w)>1 or absf(right.total-left.total)>1:
   push_error('Each life bar must run both sides up to the middle of the arena');failures+=1

func check_hit_feedback(game) -> void:
 check_living_table(game)
 check_life_border(game)
 game.start_match()
 var attacker=game.rules.spawn(0,'golem')
 var unit=game.rules.spawn(1,'dragon')
 var target={'side':1,'uid':unit.uid}
 game.view.prepare()
 var idle_portrait: TextureRect=game.view.nodes['unit'+str(attacker.uid)]
 if idle_portrait.material.get_shader_parameter('breath_phase')<0:
  push_error('Idle units must breathe');failures+=1
 game.reduced_motion=true
 game.view.prepare()
 if idle_portrait.material.get_shader_parameter('breath_phase')>=0:
  push_error('Reduced motion must disable breathing');failures+=1
 game.reduced_motion=false
 var attacker_width: float=game.view.unit_views[attacker.uid].draw_rect.size.x
 var target_height: float=game.view.unit_views[unit.uid].draw_rect.size.y
 game.request_attack(attacker.uid,target)
 game.advance_actions(0.06)
 game.view.prepare()
 if game.view.unit_views[attacker.uid].draw_rect.size.x<=attacker_width:
  push_error('Attack anticipation must squash the sprite');failures+=1
 game.advance_actions(0.25)
 game.view.prepare()
 if game.view.unit_views[attacker.uid].draw_rect.size.x>=attacker_width:
  push_error('Attack lunge must stretch the sprite');failures+=1
 var before=game.rules.players.duplicate(true)
 var hit={'kind':'damage','amount':5,'element':'steel','target':target}
 game.view.ingest([hit],before)
 game.view.prepare()
 var portrait: TextureRect=game.view.nodes['unit'+str(unit.uid)]
 var label: Label=game.view.floats[0].sprite
 if portrait.material.get_shader_parameter('effect')!=game.view.UNIT_FLASH or game.view.unit_views[unit.uid].draw_rect.size.y>=target_height:
  push_error('A hit must flash white and compress the target');failures+=1
 if label.get_theme_font_size('font_size')!=62 or label.get_theme_color('font_color')!=Color('ffe27a'):
  push_error('Heavy damage must use the larger amber number');failures+=1
 if not is_equal_approx(game.view.freeze_left,0.06) or not is_zero_approx(game.view.battle_delta(0.06)):
  push_error('Heavy hits must freeze the battle for 60 ms');failures+=1
 hit.amount=8
 game.view.ingest([hit],before)
 if not is_equal_approx(game.view.freeze_left,0.09) or not is_equal_approx(game.view.battle_delta(0.10),0.01):
  push_error('Critical hits must freeze the battle for at most 90 ms');failures+=1
 if label.get_theme_font_size('font_size')!=74 or label.get_theme_color('font_color')!=Color('ffd23f'):
  push_error('Critical damage must use the larger gold number');failures+=1
 game.view.tick(0.08)
 game.view.prepare()
 if portrait.material.get_shader_parameter('effect')!=game.view.UNIT_NORMAL:
  push_error('The hit sprite must release its white material');failures+=1
 game.reduced_motion=true
 game.view.ingest([hit],before)
 game.view.prepare()
 if portrait.material.get_shader_parameter('effect')!=game.view.UNIT_NORMAL or not is_zero_approx(game.view.freeze_left):
  push_error('Reduced motion must suppress the flash and hit-stop');failures+=1
 game.reduced_motion=false


func check_haptic_routes() -> void:
 var game=HapticTavern.new()
 game.size=Vector2(1280,800)
 root.add_child(game)
 game.audio_engine.set_enabled(false)
 game.start_match()
 var hit={'kind':'damage','amount':6,'element':'steel','target':{'side':1,'hero':true}}
 var summon={'kind':'summon','id':'ember_spark'}
 game.play_events([summon],'steel')
 game.play_events([hit],'steel')
 game.play_events([hit,summon],'steel')
 game.rules.players[1].health=0
 game.rules.check_end()
 game.play_events([hit],'steel')
 game.check_result()
 game.check_result()
 if game.patterns!=[20,36,[20,30,36],[45,45,85]]:
  push_error('Haptics must distinguish summon, damage and victory without duplicate pulses');failures+=1
 game.queue_free()


func expect(good: bool,message: String) -> void:
 if good:return
 push_error(message);failures+=1

# The table and the room answer to the cards, and always recover.
func check_stage(game) -> void:
 var stage=game.view.stage
 var signs=game.view.vfx.signs
 for id in game.cards:
  if game.cards[id].kind=='spell':expect(stage.SPELLS.has(id),'Spell without a scenery reaction: '+id)
  if game.cards[id].kind!='trap':expect(stage.TONE_MARK.has(signs.sheet(id).tone),'Card tone leaves no trace: '+id)
 game.start_match()
 game.view.prepare()
 var middle=game.view.room.middle
 stage.frame_load=0.0
 var at: Vector2=game.view.layout.board_zone.get_center()
 for i in range(30):stage.mark(stage.SCORCH,at+Vector2(i*70,0),90,'fire')
 expect(stage.marks.size()==stage.MAX_MARKS,'Table marks exceeded their budget')
 game.view.tick(0.01)
 game.view.stop_motion()
 expect(stage.marks.is_empty() and stage.free_marks.size()==stage.MAX_MARKS,'Cleared marks must return to the pool')
 stage.mark(stage.FROST,at,120,'ice')
 stage.mark(stage.SCORCH,at,120,'fire')
 expect(stage.marks[0].seconds-stage.marks[0].age<=0.5,'Fire must melt the ice below it')
 stage.cast({'kind':'card','id':'vortex','destination':at})
 stage.impact({'kind':'card','id':'meteor','destination':at})
 game.view.tick(0.3)
 expect(stage.air.visible and middle.material.get_shader_parameter('whirl').z>0,'The vortex must darken the room and bend the table')
 expect(middle.material.get_shader_parameter('wave_a').w>0,'The meteor must ripple the table')
 for i in range(60):game.view.tick(0.2)
 expect(stage.marks.is_empty() and not stage.air.visible and middle.material.get_shader_parameter('whirl').z==0,'The scenery must recover after the effects')
 var torch: Vector2=game.view.room.torch_position(0)
 expect(stage.poke(torch) and stage.torch_doused[0],'A touch must put the torch out')
 for i in range(5):game.view.tick(0.2)
 expect(stage.poke(torch) and not stage.torch_doused[0],'A second touch must light the torch again')
 expect(stage.strained(),'Slow frames must be noticed')
 for i in range(8):stage.mark(stage.SCORCH,at+Vector2(i*70,0),90,'fire')
 stage.cast({'kind':'card','id':'vortex','destination':at})
 expect(stage.marks.size()<=stage.LIGHT_MARKS and not stage.air.visible,'Slow devices must get a lighter scenery')
 game.view.stop_motion()
 expect(stage.strained(),'A slow device stays slow after the effects are cleared')
 for i in range(400):game.view.tick(1.0/60)
 expect(not stage.strained(),'Recovered frames must be noticed')
 stage.cast({'kind':'card','id':'vortex','destination':at})
 stage.mark(stage.SCORCH,at,120,'fire')
 expect(stage.air.visible,'The full scenery must return')
 game.reduced_motion=true
 game.view.tick(0.1)
 stage.cast({'kind':'card','id':'meteor','destination':at})
 expect(stage.marks.is_empty() and not stage.air.visible and middle.material.get_shader_parameter('whirl').z==0 and not stage.poke(at),'Reduced motion must keep the scenery still')
 game.reduced_motion=false
 # The preview announces a kill only when the target really falls.
 var rival=game.rules.spawn(1,'wolf')
 rival.health=3
 var target={'side':1,'uid':rival.uid}
 expect(game.view.lethal_preview('−3',target) and game.view.lethal_preview('−3 ▲',target) and not game.view.lethal_preview('−2',target) and not game.view.lethal_preview('ESCUDO',target),'Lethal preview is wrong for creatures')
 game.rules.players[1].health=2
 var hero={'side':1,'hero':true}
 expect(game.view.lethal_preview('−3 ARM · −2 PV',hero) and not game.view.lethal_preview('−3 ARM · −1 PV',hero) and not game.view.lethal_preview('−3 ARM',hero),'Lethal preview is wrong for heroes')

# Every card owns its effects: the shapes are compared, never the colours.
func check_unique(game) -> void:
 game.start_match()
 game.view.prepare()
 var x=game.view.vfx
 var s=x.signs
 var a: Vector2=game.view.layout.slots[0][2].get_center()
 var b: Vector2=game.view.layout.slots[1][2].get_center()
 var way=(b-a).normalized()
 var seen={}
 var gaits={}
 for id in game.cards:
  var card: Dictionary=game.cards[id]
  if card.kind=='trap':continue
  var action={'id':id,'kind':'attack' if card.kind=='minion' else 'card','side':0,'origin':a,'destination':b,'impact':0.34,'defender':'wolf','target':{'side':1,'uid':1},'age':0.0,'resolved':false,'duration':0.8}
  var moments={'spell':func():
   s.spell(action)
   for kind in ['damage','freeze','heal','armor','buff','debuff','stun','destroy','insight','mana']:s.touch(action,kind,b,3,0)}
  if card.kind=='minion':
   moments={
    'attack':s.attack.bind(action),'strike':s.strike.bind(action,b,4),'finish':s.finish.bind(action,'wolf',b),
    'guard':s.brace.bind(id,Rect2(b,Vector2(120,180)),way,0.1),'counter':s.counter.bind(id,b,3,way),
    'herald':s.herald.bind(id,a,0.4),'arrive':s.arrive.bind(id,a),'clash':s.clash.bind(id,b,3),
   }
   if s.Recipes.DOME_DRAWING.has(id):moments.shield=s.shatter.bind(id,b,way)
   if not card.get('token',false):moments.ability=func():
    s.ability(id,a,0)
    for kind in ['damage','freeze','stun','shield_gain']:s.reach(id,kind,a,b,2,0)
   expect(not gaits.has(str(s.Recipes.GAIT.get(id))),'Two creatures move alike: '+id)
   gaits[str(s.Recipes.GAIT.get(id))]=true
   expect(not ('shield' in card.keywords) or s.Recipes.DOME_DRAWING.has(id),'Shield without its own drawing: '+id)
  for moment in moments:
   x.probe=[]
   moments[moment].call()
   var shapes=[]
   for shape in x.probe:
    # The numbered shock wave is always unique, so it does not count for the strike.
    var name: String=shape.get_slice('.',0) if moment=='strike' else shape
    if not shapes.has(name):shapes.append(name)
   shapes.sort()
   var key=moment+str(shapes)
   expect(not shapes.is_empty(),'Moment without an effect: %s of %s'%[moment,id])
   expect(not seen.has(key),'Same %s for %s and %s'%[moment,id,seen.get(key,'')])
   seen[key]=id
 for id in s.Recipes.ARMOR:
  x.probe=[]
  s.arm_hero(id,a)
  expect(not seen.has('armor'+str(x.probe)),'Same armour: '+id)
  seen['armor'+str(x.probe)]=id
 for id in game.cards:
  if game.cards[id].kind!='trap' and (game.cards[id].get('effect','')=='armor' or game.cards[id].has('armor')):expect(s.Recipes.ARMOR.has(id),'Armour without its own drawing: '+id)
 x.probe=null
 var airs={}
 for book in [game.view.stage.SPELLS,game.view.stage.ABILITIES]:
  for id in book:
   if not book[id].has('air'):continue
   var key=str([book[id].air,book[id].get('from',0)])
   expect(not airs.has(key),'Same scenery for %s and %s'%[id,airs.get(key,'')])
   airs[key]=id
 x.clear()

# The player reads the fight before it happens and can answer it.
func check_combat_reading(game) -> void:
 game.start_match()
 var rules=game.rules
 rules.players[1].hand=[]
 rules.players[1].mana=0
 var foe=rules.spawn(1,'golem')
 game.view.prepare()
 game.rival_elapsed=game.rival_interval()-game.INTENT_SECONDS-0.05
 game.advance_battle(0.1)
 expect(game.rival_intent.get('uid',-1)==foe.uid and game.active_actions.is_empty(),'The rival must announce its attack')
 rules.freeze_unit(1,foe.uid)
 game.advance_battle(0.1)
 expect(game.rival_intent.is_empty() and game.view.floats.any(func(n):return n.text=='ATAQUE EVITADO'),'Freezing the attacker must avoid the blow')
 game.advance_battle(1.0)
 expect(rules.players[0].health==30,'An avoided blow must not hurt')
 foe.frozen=0;foe.delay=0;foe.attacks=1
 game.rival_elapsed=game.rival_interval()-game.INTENT_SECONDS
 game.profile.guard_seen=true
 for i in range(20):game.advance_battle(0.1)
 expect(rules.players[0].health==24,'An announced blow must land on the usual cadence')
 # Orders given a moment before the creature is ready.
 game.start_match()
 rules.players[1].hand=[];rules.players[1].mana=0;game.rival_elapsed=-99.0
 var unit=rules.spawn(0,'wolf')
 unit.attacks=0;unit.delay=1.0
 var hero={'side':1,'hero':true}
 game.request_attack(unit.uid,hero)
 expect(game.queued_attacks.size()==1 and game.active_actions.is_empty(),'An early order must be kept')
 for i in range(16):game.advance_battle(0.1)
 expect(rules.players[1].health==27 and game.queued_attacks.is_empty(),'The prepared attack must start by itself')
 unit.attacks=0;unit.delay=4.0
 game.request_attack(unit.uid,hero)
 expect(game.queued_attacks.is_empty(),'An order far too early must be refused')
 # The announced price of the trade is the price paid.
 for pair in [['wolf','golem'],['panther','golem'],['knight','wolf'],['dragon','serpent'],['drake','treant'],['wolf','apprentice']]:
  game.start_match()
  var mine=rules.spawn(0,pair[0])
  var other=rules.spawn(1,pair[1])
  var target={'side':1,'uid':other.uid}
  var told: Dictionary=rules.counter_preview(0,mine.uid,target)
  var life=int(mine.health)
  var shield: bool=mine.shield
  rules.attack(0,mine.uid,target)
  var suffered=0
  for event in rules.events:
   if event.kind=='damage' and event.target.get('uid',-1)==mine.uid:suffered+=int(event.amount)
  if told.text.begins_with('−'):expect(suffered>0 and told.lethal==(mine.health<=0) and (told.lethal or suffered==-told.text.replace('−','-').to_int()),'Wrong trade preview: '+str(pair))
  else:expect(suffered==0,'Unannounced damage: '+str(pair))
  expect((told.text=='ESCUDO')==(shield and not mine.shield),'Wrong shield preview: '+str(pair))

func check_finale(game) -> void:
 game.start_match()
 await process_frame
 game.rules.players[1].health=0
 game.rules.check_end()
 game.check_result()
 expect(game.panel=='result' and game.view.falling(),'The hero must fall before the result')
 game.view.tick(game.view.FALL_SECONDS+0.1)
 expect(not game.view.falling(),'The result must follow the fall')
 game.start_match()
 game.reduced_motion=true
 game.rules.players[1].health=0
 game.rules.check_end()
 game.check_result()
 expect(not game.view.falling(),'Reduced motion must show the result at once')
 game.reduced_motion=false
 game.start_match()

func check_elemental_drag(game) -> void:
 game.start_match()
 game.rules.players[0].mana=10
 game.rules.players[0].hand=['frost']
 var friendly=game.rules.spawn(0,'ember_spark')
 var fire=game.rules.spawn(1,'firelord')
 var wind=game.rules.spawn(1,'gryphon')
 var water=game.rules.spawn(1,'frostling')
 game.view.prepare()
 game.drag={'kind':'card','index':0,'id':'frost'}
 for fixture in [[fire,'▲'],[wind,'▼'],[water,'']]:
  game.pointer=game.view.unit_views[fixture[0].uid].rect.get_center()
  if game.view.drag_preview().get('marker','?')!=fixture[1]:
   push_error('Dragged spell must display the applicable elemental marker');failures+=1
 game.drag={'kind':'unit','uid':friendly.uid}
 game.pointer=game.view.unit_views[water.uid].rect.get_center()
 if game.view.drag_preview().get('marker','')!='▼':
  push_error('Dragged attacker must display elemental disadvantage');failures+=1
 game.drag={}


func check_status_feedback(game) -> void:
 game.start_match()
 game.reduced_motion=false
 var attacker=game.rules.spawn(0,'phoenix')
 attacker.health+=1 # Survive the guard's advantaged counterattack for the second hit.
 var guard=game.rules.spawn(1,'knight')
 var poisonous=game.rules.spawn(1,'serpent')
 var target={'side':1,'uid':guard.uid}
 game.view.prepare()
 if game.view.fx.unit_statuses(guard)!=[&"shield"] or game.view.fx.unit_statuses(poisonous)!=[&"poison"]:
  push_error('Unit badges must reflect active battle statuses');failures+=1
 game.rules.players[0].health=20
 var before=game.rules.players.duplicate(true)
 game.rules.attack(0,attacker.uid,target)
 game.view.ingest(game.rules.events,before)
 if game.rules.players[0].health!=20 or game.rules.events.any(func(e):return e.has('drained_from')):
  push_error('A shielded attack must not create a life drain');failures+=1
 var cracks=game.view.particles.filter(func(p):return p.kind=='shield_break')
 if cracks.size()!=1 or cracks[0].bubble_radius.x<=0 or game.view.fx.unit_statuses(guard)!=[]:
  push_error('Shield break must preserve the bubble shape and remove the persistent badge');failures+=1
 game.rules.advance_cooldowns(game.rules.REUSE_SECONDS)
 game.rules.events=[]
 game.rules.freeze_unit(1,guard.uid)
 game.view.ingest(game.rules.events,game.rules.players.duplicate(true))
 game.view.prepare()
 var portrait: TextureRect=game.view.nodes['unit'+str(guard.uid)]
 var initial_growth: float=game.view.unit_views[guard.uid].ice_growth
 game.view.tick(0.12)
 game.view.prepare()
 if portrait.material.get_shader_parameter('effect')!=game.view.UNIT_FROZEN or initial_growth>=game.view.unit_views[guard.uid].ice_growth:
  push_error('Frozen creature must grow ice and use the desaturated sprite');failures+=1
 game.reduced_motion=true
 if game.view.fx.unit_statuses(guard)!=[&"frozen"] or game.view.fx.unit_statuses(attacker)!=[&"lifesteal"]:
  push_error('Frozen and lifesteal badges must persist with reduced motion');failures+=1
 game.reduced_motion=false
 game.rules.advance_cooldowns(game.rules.REUSE_SECONDS)
 game.view.prepare()
 if portrait.material.get_shader_parameter('effect')!=game.view.UNIT_NORMAL or &"frozen" in game.view.fx.unit_statuses(guard):
  push_error('Thaw must remove the status and restore the portrait');failures+=1
 before=game.rules.players.duplicate(true)
 game.rules.attack(0,attacker.uid,target)
 game.view.ingest(game.rules.events,before)
 var drains=game.view.particles.filter(func(p):return p.has('drain_origin'))
 if drains.size()!=1 or drains[0].drain_origin!=game.view.target_center(target) or game.rules.players[0].health<=20:
  push_error('Life thread must connect the drained target to the hero when health is restored');failures+=1
 # A defender's life steal must drain the attacker, using the defending hero.
 game.start_match()
 var rival=game.rules.spawn(1,'phoenix')
 var challenger=game.rules.spawn(0,'golem')
 challenger.shield=false
 game.rules.players[1].health=20
 game.view.prepare()
 game.rules.attack(0,challenger.uid,{'side':1,'uid':rival.uid})
 var restored=game.rules.events.filter(func(e):return e.kind=='heal' and e.has('drained_from'))
 if restored.size()!=1 or restored[0].target.side!=1 or restored[0].drained_from.uid!=challenger.uid:
  push_error('Retaliation must send life steal to the defending hero');failures+=1


func check_environment(game) -> void:
 game.start_match()
 game.reduced_motion=false
 var room=game.view.room
 var textures={}
 for theme in range(room.THEMES.size()):
  for is_portrait in [false,true]:
   var size=Vector2(760,1350) if is_portrait else Vector2(1280,800)
   room.configure(size,theme,is_portrait,true)
   textures[room.back.texture.resource_path]=true
   if room.middle.position!=size/2 or (room.back.texture.get_width()<room.back.texture.get_height())!=is_portrait:
    push_error('Theme must use orientation-specific art with a fixed playing surface');failures+=1
 if textures.size()!=6 or room.lights.size()!=2 or room.smoke.size()!=2:
  push_error('Expected six theme variants and two torches with light and smoke');failures+=1
 game.view.prepare()
 game.parallax_contact=true
 game.pointer=game.logical_size*Vector2(0.8,0.5)
 game.view.tick(0.2)
 if room.offset.x<=0 or room.back.position.x>=room.middle.position.x:
  push_error('Touch must shift scenery layers without moving the board');failures+=1
 game.parallax_contact=false
 game.view.begin({'kind':'card','card_kind':'spell','element':'fire'})
 game.view.tick(0.12)
 if room.room_light.r<=1 or not room.motes.emitting or not room.smoke[0].emitting:
  push_error('A fire cast must brighten the scenery while ambient emitters are active');failures+=1
 game.view.begin({'kind':'card','card_kind':'spell','element':'earth'})
 game.view.tick(0.2)
 if room.room_light.r>=1:
  push_error('An earth cast must dim the scenery');failures+=1
 game.reduced_motion=true
 game.view.tick(0.01)
 if room.offset!=Vector2.ZERO or room.room_light!=Color.WHITE or room.motes.emitting or room.smoke[0].emitting:
  push_error('Reduced motion must neutralize scenery motion and flashes');failures+=1
 game.reduced_motion=false


# Every card owns its choreography and its sounds, started on the gesture.
func check_signatures(game) -> void:
 var streams: Dictionary=game.audio_engine.streams
 var book: Dictionary=game.view.vfx.signs.BOOK
 for id in game.cards:
  var card: Dictionary=game.cards[id]
  if card.kind=='trap':continue
  var needed=['in_','atk_','def_'] if card.kind=='minion' else ['sp_']
  if card.kind=='minion' and not card.get('token',false) and (card.has('battlecry') or card.has('deathrattle') or card.has('on_attack') or card.has('on_kill') or card.has('on_break') or card.has('on_spell')):needed.append('abl_')
  for kind in needed:
   if not streams.has(kind+id):push_error('Missing sound '+kind+id);failures+=1
  if card.kind=='minion' and not book.has(id):push_error('Missing choreography '+id);failures+=1
  # The recorded contact must fit inside the clip.
  var lead='atk_' if card.kind=='minion' else 'sp_'
  var contact: float=game.ATTACK_IMPACT if card.kind=='minion' else game.CAST_IMPACT
  if streams.has(lead+id) and streams[lead+id].get_length()<contact+0.15:push_error('Clip ends before the contact: '+id);failures+=1
 game.start_match()
 game.reduced_motion=false
 game.audio_engine.set_enabled(true)
 var attacker=game.rules.spawn(0,'wolf')
 game.view.prepare()
 game.audio_engine.history.clear()
 game.request_attack(attacker.uid,{'side':1,'hero':true})
 if not game.audio_engine.history.any(func(e):return e.kind=='atk_wolf'):
  push_error('The attack must sound on the gesture, not after the rules resolve');failures+=1
 game.audio_engine.set_enabled(false)
 game.active_actions.clear()
