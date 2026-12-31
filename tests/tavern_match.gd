extends SceneTree
# Mechanics that give the match its shape: defence, the quickening clock and the awakenings.
const Rules=preload('res://scripts/tavern_rules.gd')
var failures=0

func check(condition: bool,message: String) -> void:
 if not condition:
  failures+=1
  push_error(message)

func _initialize() -> void:call_deferred('run')

func fresh(game,foe=0) -> void:
 game.start_match()
 game.rules.opponent=foe
 game.opponent_id=foe
 game.rules.players[1].hand=[]
 game.rules.players[0].mana=5
 game.view.prepare()

# Leaves the rival's wolf announcing its blow against the target.
func announce(game,target: Dictionary) -> Dictionary:
 var wolf=game.rules.spawn(1,'wolf')
 game.view.prepare()
 game.rival_intent={'kind':'attack','uid':wolf.uid,'target':target}
 game.rival_elapsed=game.rival_interval()-0.5
 return wolf

func run() -> void:
 var game=load('res://scenes/tavern.tscn').instantiate();root.add_child(game)
 await process_frame
 game.set_process(false)
 game.sound_on=false;game.audio_engine.set_enabled(false)
 game.profile.guard_seen=true
 var hero={'side':0,'hero':true}
 check_guard(game,hero)
 check_clock(game)
 check_awakenings(game)
 check_unique(game)
 check_motion(game)
 print('Match mechanics: %d failures'%failures)
 game.queue_free()
 quit(1 if failures else 0)

# Touches the screen as a finger does; ends where it began unless `to` is given.
func tap(game,at: Vector2) -> void:
 game.pointer=at
 game.pointer_down()
 game.pointer_up()

func check_guard(game,hero: Dictionary) -> void:
 # One rule: 2 points less, no energy, at any moment of the threat.
 fresh(game)
 announce(game,hero)
 game.rules.players[0].mana=0
 tap(game,game.view.layout.life[0])
 check(game.rival_intent.get('guard',0)==2 and game.rules.players[0].mana==0,'A touch on the heart defends for free')
 check(not game.try_guard(hero) and game.duel_guards==1,'One defence for each blow')
 game.advance_battle(0.51);game.advance_battle(0.35)
 check(game.rules.players[0].health==29,'The defended wolf must deal 1')
 check(game.view.floats.any(func(n):return n.text=='BARROU 2'),'The contact must tell how much was stopped')
 check(game.view.guard.leaving.any(func(r):return r.kind=='hit'),'The blow must meet the shield')
 # The exact instant is only celebrated: the same 2 points.
 fresh(game)
 announce(game,hero)
 game.advance_battle(0.51)
 check(game.active_actions.size()==1 and game.try_guard(hero),'A blow in flight can still be defended')
 game.advance_battle(0.35)
 check(game.rules.players[0].health==29 and game.duel_perfect==1 and game.rival_intent.is_empty(),'A perfect defence takes the same 2')
 check(game.view.floats.any(func(n):return n.text.begins_with('PERFEITA')),'The perfect defence must be named')
 # The margin of the finger, never over another creature.
 fresh(game)
 var side=game.rules.spawn(0,'wolf')
 var middle=game.rules.spawn(0,'wolf')
 announce(game,{'side':0,'uid':side.uid})
 var slot: Rect2=game.view.unit_views[side.uid].rect
 check(game.threatened_at(Vector2(slot.get_center().x,slot.position.y-14)).get('uid',-1)==side.uid,'The touch area must have a margin')
 check(game.threatened_at(Vector2(game.view.unit_views[middle.uid].rect.position.x+2,slot.get_center().y)).is_empty(),'The margin must not cover another creature')
 # A stopped plan returns the defence.
 fresh(game)
 var wolf=announce(game,hero)
 game.try_guard(hero)
 game.rules.freeze_unit(1,wolf.uid)
 game.advance_battle(0.01)
 check(game.rival_intent.is_empty() and game.guard_left==0 and game.duel_guards==0,'An avoided blow must return its defence')
 # The recharge: a second blow right after finds the shield down, and nothing invites the touch.
 fresh(game)
 announce(game,hero)
 game.try_guard(hero)
 var second=game.rules.spawn(1,'wolf')
 game.rival_intent={'kind':'attack','uid':second.uid,'target':hero}
 check(not game.can_guard(game.rival_intent) and game.threatened_at(game.view.layout.life[0]).is_empty(),'While it recharges there is no false invitation')
 tap(game,game.view.layout.life[0])
 check(not game.rival_intent.has('guard') and game.toast_text.begins_with('Defesa recarregando'),'The recharge must be explained')
 game.guard_left=0.0
 check(game.try_guard(hero),'The defence must come back')
 # The fixed button: the nearest blow, at the touch. Without a blow it spends nothing.
 fresh(game)
 var knob: Vector2=game.view.guard.button_rect().get_center()
 tap(game,knob)
 check(game.guard_left==0 and game.toast_text.begins_with('Defesa pronta'),'The button without a threat only explains itself')
 var mine=game.rules.spawn(0,'wolf')
 announce(game,{'side':0,'uid':mine.uid})
 game.pointer=knob
 game.pointer_down()
 check(game.rival_intent.get('guard',0)==2,'The button must defend at the touch')
 game.pointer_up()
 game.rules.players[0].hand=['wolf','wolf','bolt','bolt','frost']
 for wide in [Vector2(1422,800),Vector2(1280,800),Vector2(900,800),Vector2(760,1407),Vector2(760,1100)]:
  var held=game.logical_size
  game.logical_size=wide;game.portrait=wide.y>wide.x
  # The hand opens to five cards; the place is measured once it is at rest.
  game.view.prepare()
  game.view.reflow_from.clear();game.view.deal_started.clear()
  game.view.prepare()
  var area: Rect2=game.view.guard.button_rect()
  check(Rect2(Vector2.ZERO,wide).encloses(area) and not area.intersects(game.view.layout.power) and not game.view.unit_views.values().any(func(u):return u.rect.intersects(area)),'The button needs its own place: '+str(wide))
  check(not game.view.hand_views.any(func(h):return h.base_rect.intersects(area)),'The button must not cover the hand: '+str(wide))
  game.logical_size=held;game.portrait=held.y>held.x
 game.view.prepare()
 # The space bar.
 fresh(game)
 announce(game,hero)
 var key=InputEventKey.new();key.keycode=KEY_SPACE;key.pressed=true
 game._input(key)
 check(game.rival_intent.get('guard',0)==2,'The space bar must defend')
 # Creatures: a real tap, and a complete defence keeps the shield and stops the poison.
 fresh(game)
 var guard=game.rules.spawn(0,'stoneguard')
 var snake=game.rules.spawn(1,'serpent')
 snake.attack=2;guard.shield=false;guard.health=1
 guard.attacks=0;guard.delay=5.0
 game.view.prepare()
 game.request_attack(snake.uid,{'side':0,'uid':guard.uid},1)
 tap(game,game.view.target_center({'side':0,'uid':guard.uid}))
 check(game.active_actions[0].get('guard',0)==2,'A tap on the creature must defend it')
 game.advance_battle(0.35)
 check(game.rules.find_unit(0,guard.uid)!=null,'A venomous blow fully defended cannot kill')
 # A creature ready to attack defends at the touch, before the release, and is not selected.
 fresh(game)
 var ready=game.rules.spawn(0,'wolf')
 var target={'side':0,'uid':ready.uid}
 var foe=announce(game,target)
 var at: Vector2=game.view.target_center(target)
 game.pointer=at
 game.pointer_down()
 check(game.rival_intent.get('guard',0)==2,'A ready creature must defend at the touch')
 game.pointer=at+Vector2(16,12)
 game.pointer_move();game.pointer_up()
 check(game.rival_intent.get('guard',0)==2 and game.selected_attacker<0 and game.drag.is_empty(),'A shaky tap is still a defence')
 tap(game,at)
 check(game.selected_attacker==ready.uid,'Once defended, the next tap selects the creature')
 # Leaving the card is an attack order: the drag goes on and the defence comes back.
 fresh(game)
 ready=game.rules.spawn(0,'wolf')
 foe=announce(game,{'side':0,'uid':ready.uid})
 game.pointer=game.view.target_center({'side':0,'uid':ready.uid})
 game.pointer_down()
 game.pointer=game.view.target_center({'side':1,'uid':foe.uid})
 game.pointer_move()
 check(game.drag.get('kind','')=='unit' and not game.rival_intent.has('guard') and game.guard_left==0,'Dragging a threatened creature attacks and keeps the defence')
 game.pointer_up()
 check(game.active_actions.any(func(a):return a.side==0 and a.kind=='attack'),'The drag must attack')
 # A selected spell for allies is cast on the threatened creature; any other card waits.
 fresh(game)
 ready=game.rules.spawn(0,'wolf')
 target={'side':0,'uid':ready.uid}
 announce(game,target)
 game.rules.players[0].hand=['rune_blade','bolt'];game.rules.players[0].mana=10
 game.view.prepare()
 check(game.cards.rune_blade.target in ['friendly','friendly_minion'],'The test needs a spell for allies')
 game.selected_card=0
 tap(game,game.view.target_center(target))
 check(not game.rival_intent.has('guard') and game.active_actions.any(func(a):return a.kind=='card'),'A spell for allies must reach the threatened creature')
 game.active_actions.clear();game.selected_card=1
 tap(game,game.view.target_center(target))
 check(game.rival_intent.get('guard',0)==2 and game.selected_card==1,'Another card must not stop the defence')
 game.selected_card=-1
 # Time to react, also when the creature of the rival recovers late.
 check(game.INTENT_SECONDS>=1.3 and game.INTENT_SECONDS<Rules.AI_LEVELS[2].interval,'The warning must leave time to react')
 fresh(game)
 var late=game.rules.spawn(1,'wolf')
 game.rival_elapsed=game.rival_interval()-0.05
 game.advance_battle(0.01)
 check(game.rival_intent.get('uid',-1)==late.uid and game.blow_left(game.rival_intent)>=game.MIN_INTENT_SECONDS,'A late attack still needs a warning')
 # The first time there is a hint and more time.
 fresh(game)
 game.profile.guard_seen=false
 game.tutorial_visible=false
 game.announce({'kind':'attack','uid':game.rules.spawn(1,'wolf').uid,'target':hero})
 check(game.toast_text.begins_with('Ataque!') and game.blow_left(game.rival_intent)>game.INTENT_SECONDS+game.ATTACK_IMPACT,'The first threat must teach the defence without haste')
 game.view.prepare()
 game.try_guard(hero)
 check(game.profile.guard_seen and game.toast_time==0,'The hint leaves with the first defence')
 # The number shown before the blow already counts the defence.
 var plain: String=game.rules.health_preview(1,{'kind':'unit','uid':game.rival_intent.uid},hero)
 var kept: String=game.rules.health_preview(1,{'kind':'unit','uid':game.rival_intent.uid,'guard':2},hero)
 check(plain=='−3' and kept=='−1','The preview must count the defence')
 # Reduced motion hides the effects, never the numbers.
 game.reduced_motion=true
 game.view.prepare()
 check(game.view.vfx.words.visible and not game.view.vfx.top.visible,'Reduced motion must keep the numbers of the blows')
 game.reduced_motion=false
 # Three ideas, three signs.
 check(game.view.ability_icon(game.cards.barrier)=='plate' and game.view.ability_icon(game.cards.stoneguard)=='shield','Armour and Celestial Shield need different icons')
 check(game.view.guard.pieces({'text':'−3 ARM · −2 PV','marker':''})==[['plate','−3'],['heart','−2']],'The badge must tell armour and life apart')

func check_clock(game) -> void:
 fresh(game)
 var rules=game.rules
 check(rules.phase()==0 and rules.energy_seconds()==3.0,'The match starts at the calm pace')
 rules.elapsed=Rules.SURGE_SECONDS-0.05
 game.advance_battle(0.1)
 check(rules.phase()==1 and rules.energy_seconds()==2.0 and 'MARÉ DE ENERGIA' in game.view.banners,'The surge must arrive and be announced')
 game.set_match_paused(true)
 var held=rules.elapsed
 game.advance_battle(5.0)
 check(rules.elapsed==held,'The pause must stop the clock')
 game.set_match_paused(false)
 rules.elapsed=Rules.STORM_SECONDS-0.05
 game.advance_battle(0.1)
 check(rules.phase()==2 and rules.energy_seconds()==1.5,'The storm must arrive')
 for strike in [1,2]:
  rules.storm_left=0.01
  game.advance_battle(0.02)
 check(rules.players[0].health==27 and rules.players[1].health==27,'The storm grows by one at each strike, on both sides')
 # Whoever is ahead wins a storm that would end both.
 rules.players[0].health=2;rules.players[1].health=1;rules.storm_strikes=4
 rules.players[0].awakened=true;rules.players[1].awakened=true
 rules.storm_left=0.01
 game.advance_battle(0.02)
 check(rules.done and rules.outcome=='win' and game.panel=='result','The storm must end the match for the one ahead')
 # Unlimited patience cannot make an endless match.
 rules.start(Rules.DEFAULT_DECK,[],7,true)
 for i in range(2000):
  if rules.done:break
  if rules.advance_clock(0.25)=='strike':rules.storm_strike()
 check(rules.done and rules.elapsed<260,'Two idle heroes must reach an end')
 # The turn based rules have no clock.
 rules.start(Rules.DEFAULT_DECK,[],7,false)
 check(rules.advance_clock(500.0)=='' and rules.phase()==0,'Only the live match quickens')

func check_awakenings(game) -> void:
 var rules=game.rules
 for foe in range(Rules.AWAKENINGS.size()):
  fresh(game,foe)
  var mine=rules.spawn(0,'dragon')
  var weak=rules.spawn(0,'wolf')
  var theirs=rules.spawn(1,'golem')
  theirs.shield=false;theirs.attacks=0;theirs.delay=5.0
  rules.players[1].health=15
  rules.players[1].mana=0
  game.view.prepare()
  game.advance_battle(0.01)
  check(game.awakening.get('side',-1)==1 and not rules.players[1].awakened,'The awakening must be announced first: %d'%foe)
  game.advance_battle(0.5)
  check(game.rival_intent.is_empty() and game.active_actions.is_empty(),'The rival does not act while it awakens')
  for i in range(12):game.advance_battle(0.1)
  check(rules.players[1].awakened and game.awakening.is_empty(),'The awakening must happen once: %d'%foe)
  match Rules.AWAKENINGS[foe].key:
   'brasa':check(mine.health==6 and weak.health==0,'Brasa burns the creatures of the player')
   'musgar':check(rules.players[1].health==20 and theirs.attack==7 and theirs.health==8,'Musgár heals and grows')
   'granito':check(rules.players[1].armor==6 and theirs.shield,'Granito hardens')
   'zefira':check(theirs.delay==0 and theirs.attacks==1 and rules.players[1].mana>=3,'Zéfira readies its creatures')
   'nevia':check(mine.frozen==1 and weak.frozen==1 and mine.health==5 and rules.players[1].armor==4,'Névia freezes the two strongest')
   'malgruk':check(rules.players[0].health==28 and rules.players[1].health==17 and rules.players[1].board.size()==3,'Malgruk drains and raises the dead')
 # The pact cannot end the match by itself.
 fresh(game,5)
 rules.players[0].health=1;rules.players[0].awakened=true;rules.players[1].health=10
 rules.awaken(1)
 check(not rules.done and rules.players[0].health==1,'The pact must never kill the hero')
 # The player's own.
 fresh(game)
 rules.players[0].health=15;rules.players[0].mana=2
 rules.players[1].awakened=true
 game.energy_elapsed=0
 for i in range(17):game.advance_battle(0.1)
 check(rules.players[0].awakened and rules.players[0].armor==3 and rules.players[0].mana==4,'Elyra receives energy and armour')
 # A hero that falls at once does not awaken.
 fresh(game)
 rules.players[1].health=0
 check(not rules.awakening_due(1),'The defeated do not awaken')

# Every awakening has its own shapes, compared without the colours.
func check_unique(game) -> void:
 fresh(game)
 game.rules.spawn(0,'wolf');game.rules.spawn(1,'wolf');game.view.prepare()
 game.reduced_motion=false
 var seen={}
 for power in Rules.AWAKENINGS+[Rules.HERO_AWAKENING]:
  var side=0 if power.key=='elyra' else 1
  for moment in ['herald','now']:
   game.view.vfx.probe=[]
   if moment=='herald':game.view.vfx.signs.awaken_herald(power.key,Vector2(300,100),side,1.6)
   else:game.view.vfx.signs.awaken(power.key,Vector2(300,100),side)
   var shapes: Array=game.view.vfx.probe.duplicate()
   shapes.sort()
   var print_=str(shapes)
   check(not shapes.is_empty(),'Awakening without effect: '+power.key)
   check(not seen.has(print_),'%s repeats the effect of %s'%[power.key,seen.get(print_,'')])
   seen[print_]=power.key+' '+moment
  check(game.view.stage.AWAKENINGS.has(power.key),'The room must answer to '+power.key)
  seen_scene(game,seen,power.key+' downfall',func():game.view.vfx.signs.downfall(power.key,Vector2(300,100)))
 for element in ['fire','water','earth','wind','nature']:
  seen_scene(game,seen,'combo '+element,func():game.view.vfx.signs.combo(element,0))
 game.view.vfx.probe=null

func seen_scene(game,seen: Dictionary,label: String,scene: Callable) -> void:
 game.view.vfx.probe=[]
 scene.call()
 var shapes: Array=game.view.vfx.probe.duplicate()
 shapes.sort()
 check(not shapes.is_empty(),'Without effect: '+label)
 check(not seen.has(str(shapes)),'%s repeats the effect of %s'%[label,seen.get(str(shapes),'')])
 seen[str(shapes)]=label

# The opening, the energy in flight and the echoes start, end and never block the match.
func check_motion(game) -> void:
 game.reduced_motion=false
 fresh(game)
 check(not game.view.versus.is_empty(),'The duel must open with both rivals')
 game.pointer=Vector2(5,400);game.pointer_down();game.pointer_up()
 check(game.view.versus.is_empty(),'A touch must open the table')
 game.rules.players[0].hand=['wolf','bolt','bolt','bolt']
 game.view.prepare()
 game.request_play(0)
 check(game.view.crystals.size()==3,'Each point of energy must fly to the card')
 for i in range(40):game._process(0.03)
 check(game.view.crystals.is_empty() and game.rules.players[0].board.size()==1,'The crystals must arrive and the card must land')
 var wolf=game.rules.players[0].board[0]
 game.request_attack(wolf.uid,{'side':1,'hero':true})
 for i in range(12):game._process(0.03)
 check(game.view.echo_wait.has(wolf.uid),'A fast blow must leave echoes')
 game.reduced_motion=true
 fresh(game)
 game.request_play(0)
 check(game.view.versus.is_empty() and game.view.crystals.is_empty(),'Reduced motion must stay calm')
 game.reduced_motion=false
