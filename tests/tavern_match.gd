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

func check_guard(game,hero: Dictionary) -> void:
 # Early: costs energy, takes two points.
 fresh(game)
 announce(game,hero)
 check(game.try_guard(hero),'An announced blow must accept a defence')
 check(game.rules.players[0].mana==4 and game.rival_intent.guard==2,'An early defence costs 1 and takes 2')
 check(not game.try_guard(hero) and game.rules.players[0].mana==4,'One defence for each blow')
 game.energy_elapsed=0
 game.advance_battle(0.51);game.advance_battle(0.35)
 check(game.rules.players[0].health==29,'The defended wolf must deal 1')
 # At the instant of the blow: free and stronger, without any energy.
 fresh(game)
 announce(game,hero)
 game.rules.players[0].mana=0
 check(game.try_guard(hero) and not game.rival_intent.has('guard'),'Without energy an early defence is refused')
 game.energy_elapsed=0
 game.advance_battle(0.51)
 check(game.guard_left==0,'A refused defence must not recharge')
 check(game.active_actions.size()==1,'The blow must be on its way')
 check(game.try_guard(hero) and game.rules.players[0].mana==0,'The perfect defence is free')
 game.advance_battle(0.35)
 check(game.rules.players[0].health==29 and game.duel_perfect==1 and game.rival_intent.is_empty(),'A perfect defence takes 2')
 check(game.view.floats.any(func(n):return n.text.begins_with('DEFESA PERFEITA')),'The perfect defence must be named')
 # A stopped plan returns the energy.
 fresh(game)
 var wolf=announce(game,hero)
 game.try_guard(hero)
 game.energy_elapsed=0
 game.rules.freeze_unit(1,wolf.uid)
 game.advance_battle(0.01)
 check(game.rival_intent.is_empty() and game.rules.players[0].mana==5 and game.guard_left==0,'An avoided blow must return its defence')
 # The recharge: a second blow right after finds the shield down.
 fresh(game)
 announce(game,hero)
 game.try_guard(hero)
 var second=game.rules.spawn(1,'wolf')
 game.rival_intent={'kind':'attack','uid':second.uid,'target':hero}
 check(game.try_guard(hero) and not game.rival_intent.has('guard') and game.rules.players[0].mana==4,'The defence must recharge between blows')
 # Creatures: a real tap, and a complete defence keeps the shield and stops the poison.
 fresh(game)
 var guard=game.rules.spawn(0,'stoneguard')
 var snake=game.rules.spawn(1,'serpent')
 snake.attack=2;guard.shield=false;guard.health=1
 guard.attacks=0;guard.delay=5.0
 game.view.prepare()
 game.request_attack(snake.uid,{'side':0,'uid':guard.uid},1)
 game.pointer=game.view.target_center({'side':0,'uid':guard.uid})
 game.pointer_down();game.pointer_up()
 check(game.active_actions[0].get('guard',0)==2,'A tap on the creature must defend it')
 game.advance_battle(0.35)
 check(game.rules.find_unit(0,guard.uid)!=null,'A venomous blow fully defended cannot kill')
 # A creature able to act still drags to attack while it is threatened.
 fresh(game)
 var ready=game.rules.spawn(0,'wolf')
 var foe=announce(game,{'side':0,'uid':ready.uid})
 game.pointer=game.view.target_center({'side':0,'uid':ready.uid})
 game.pointer_down()
 game.pointer=game.view.target_center({'side':1,'uid':foe.uid})
 game.pointer_move()
 check(game.drag.get('kind','')=='unit' and not game.rival_intent.has('guard'),'Dragging a threatened creature must attack, not defend')
 game.drag={};game.press={}
 # The number shown before the blow already counts the defence.
 var plain: String=game.rules.health_preview(1,{'kind':'unit','uid':foe.uid},hero)
 var kept: String=game.rules.health_preview(1,{'kind':'unit','uid':foe.uid,'guard':2},hero)
 check(plain=='−3' and kept=='−1','The preview must count the defence')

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
