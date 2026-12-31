extends SceneTree

var failures=0

func check(condition: bool,message: String) -> void:
 if not condition:
  failures+=1
  push_error(message)

func _initialize() -> void:
 call_deferred('run')

func run() -> void:
 var perf=preload('res://scripts/tavern_perf.gd').new()
 var stamp=1
 perf.sample(stamp)
 for i in range(100):
  stamp += 10_000 if i < 50 else 20_000
  perf.sample(stamp)
 var timing: Vector3=perf.metrics()
 check(absf(timing.x-100.0/1.5)<0.01,'FPS must use total elapsed time')
 check(is_equal_approx(timing.y,20.0),'p95 must reflect the slower frame intervals')
 check(is_equal_approx(timing.z,50.0),'Worst second must capture the slow window')
 var game=load('res://scenes/tavern.tscn').instantiate()
 root.add_child(game)
 await process_frame
 game.audio_engine.set_enabled(false)
 game.difficulty=game.rules.DEFAULT_AI_LEVEL
 game.start_match()
 var player=game.rules.players[0]
 var rival=game.rules.players[1]
 player.hand=['ember_spark','bolt']
 player.mana=10
 var unit=game.rules.spawn(0,'wolf')
 rival.hand=['ember_spark']
 rival.mana=1
 game.view.prepare()
 var enemy={'side':1,'hero':true}
 # Here the engine itself is tested: actions of both sides overlapping.
 game.in_turns=false
 game.request_attack(unit.uid,enemy)
 game.request_play(0)
 game.request_play(0)
 game.request_attack(unit.uid,enemy)
 game.request_play(1,enemy)
 game.rival_elapsed=game.rival_interval()
 game.advance_battle(0.01)
 check(game.active_actions.size()==3,'Expected one attack and two independent casts')
 check(rival.health==30 and player.board.size()==1 and rival.board.is_empty(),'Rules changed before impact')
 game.advance_battle(0.38)
 check(rival.health==30-unit.attack and rival.board.is_empty() and player.board.size()==1,'Only attack should have hit')
 game.advance_battle(0.15)
 check(player.board.size()==2 and rival.board.size()==1,'Both summons should have landed')
 check(game.queued.get('id','')=='bolt','A second card dropped in flight must wait instead of being cancelled')
 game.queued={}
 game.advance_battle(1)
 check(game.active_actions.is_empty(),'Finished actions retained their locks')
 game.in_turns=true

 # Area damage can remove an explicitly targeted creature between cast and impact.
 game.start_match()
 player=game.rules.players[0]
 player.mana=10
 player.hand=['meteor','bolt']
 var victim=game.rules.spawn(1,'wolf')
 victim.health=1
 game.view.prepare()
 game.request_play(0)
 game.advance_battle(0.1)
 game.request_play(1,{'side':1,'uid':victim.uid})
 game.advance_battle(0.53)
 check(game.rules.find_unit(1,victim.uid)==null,'Meteor should kill the target')
 for i in range(12):game.advance_battle(0.1)
 check(player.hand[1]=='bolt' and game.toast_text=='O alvo saiu do campo.','Missing fizzle feedback or spell consumed')
 check(game.active_actions.is_empty(),'Fizzle retained a lock')


 # Equal real time yields equal rule clocks, even during visual hit-stop.
 var reference=[]
 for speed in [1.0,1.5,2.0]:
  game.start_match()
  game.speed=speed
  game.rules.players[0].hand=['ember_spark']
  game.rules.players[0].mana=1
  game.view.prepare()
  game.request_play(0)
  game.view.freeze_left=0.09
  game._process(0.25)
  var action=game.active_actions[0]
  var snapshot=[action.age,game.energy_elapsed,game.rival_elapsed]
  if reference.is_empty():reference=snapshot
  check(snapshot==reference and is_equal_approx(action.age,0.25),'Animation speed and hit-stop must not advance or freeze rules')
  check(is_equal_approx(game.view.visual_action_age(action),minf(0.25*speed,action.impact-0.001)),'Visual windup should use animation speed')
  game._process(0.28)
  check(game.rules.players[0].board.size()==1,'Impact time must be independent of animation speed')
 game.speed=1.0

 check_manual_targets(game)
 check_table_call(game)
 check_great_heart(game)
 check_one_at_a_time(game)
 check_weight(game)
 check_card_layout(game)
 check_match_controls(game)
 check_quick_controls(game)
 check_fluid_combat(game)

 # Run the normal battle clock from opening hand through the result and rematch.
 game.start_match()
 game.rules.start(game.profile.deck,[],42,true)
 for step in range(12000):
  game.advance_battle(0.1)
  game.view.prepare()
  if game.rules.done:break
 check(game.rules.done and game.rewarded and game.panel=='result' and game.active_actions.is_empty(),'Match did not settle')
 game.start_match()
 check(not game.rules.done and game.panel.is_empty() and game.active_actions.is_empty(),'Rematch inherited a pending action')
 game.view.prepare()
 game.reduced_motion=false
 game.advance_load_preview(0)
 check(game.rules.players[0].board.size()==5 and game.rules.players[1].board.size()==5,'Load must start with five creatures per side')
 check(game.active_actions.size()==2,'Load spells must overlap')
 game.advance_load_preview(0.53)
 check(game.view.ghosts.size()==2 and game.qa_load_cycles==1,'Load must render both deaths')
 game.start_match()
 var manual=game.rules.spawn(0,'wolf')
 game.view.prepare()
 game.advance_battle(1.0)
 check(not game.active_actions.any(func(a):return a.side==0 and a.kind=='attack'),'Ready creature must wait for a manual command')
 check(manual.attacks>0,'Waiting must preserve the ready attack')
 game.request_attack(manual.uid,{'side':1,'hero':true})
 check(game.active_actions.any(func(a):return a.uid==manual.uid),'Manual attack must still schedule')
 game.panel='settings'
 game.view.prepare()
 check(not game.view.buttons.any(func(button):return button.id=='auto_attack'),'Settings must not offer automatic attacks')
 game.panel=''

 game.screen='home'
 game.profile.unlocked_cards=game.rules.starter_collection()
 game.profile.deck=game.rules.DEFAULT_DECK.duplicate()
 game.profile.deck[0]='phoenix'
 game.start_match()
 check(game.screen=='home','Locked card must block match entry')
 game.profile.deck.pop_back()
 var deck_before=game.profile.deck.duplicate()
 game.cycle_card('archmage')
 check(game.profile.deck==deck_before,'Locked card must not be added from collection')
 game.profile.deck=game.rules.DEFAULT_DECK.duplicate()
 game.start_match()
 game.rules.players[0].health=25
 game.rules.players[1].health=0
 game.rules.check_end()
 game.profile.chests=[0,0,0]
 game.check_result()
 game.check_result()
 check(game.profile.chests==[0,0,1],'Victory must award exactly one chest')
 for info in [[Vector2(390,844),true],[Vector2(390,664),true],[Vector2(844,390),false]]:
  game.size=info[0]
  game.layout_board()
  game.view.result_time=0
  game.view.prepare()
  check(game.view.buttons.filter(func(b):return b.id in ['home','chests']).all(func(b):return not b.enabled),'Result buttons must wait for the reveal')
  game.view.result_time=3
  game.view.prepare()
  var plates: Dictionary=game.view.result_layout().plates
  var order: Array=plates.values().map(func(p):return p.rect)
  var fits=true
  for i in range(order.size()):
   fits=fits and Rect2(Vector2.ZERO,game.logical_size).grow(1).encloses(order[i]) and (i==0 or order[i].position.y>=order[i-1].end.y-1)
  check(fits and plates.has('chest'),'Result plates must fit without overlap at '+str(info[0]))
  check(game.view.buttons.filter(func(b):return b.id in ['home','chests'] and b.enabled).size()==2,'Result must offer the chest and the way back')
 game.activate_button('chests')
 game.activate_button('close')
 check(game.panel=='result','Rewards opened after victory must return to the result')
 game.activate_button('chests')
 game.reduced_motion=true
 game.activate_button('open_2')
 check(game.panel=='chest_reveal' and game.profile.chests[2]==0 and game.chest_cards.size()==3,'Opening spends one chest and reveals three cards')
 check(game.chest_cards.all(func(reward):return game.card_unlocked(reward.id)),'Chest cards must be unlocked on reveal')
 game.view.prepare()
 check(game.view.buttons.any(func(button):return button.id=='close_chest' and button.enabled),'Reduced motion must reveal rewards immediately')
 game.activate_button('close_chest')
 game.activate_button('close')
 game.activate_button('home')
 game.activate_button('shop')
 game.profile.coins=99
 game.activate_button('buy_0')
 check(game.profile.coins==99 and game.profile.chests[0]==0,'Unaffordable chest must not charge coins')
 game.profile.coins=100
 game.activate_button('buy_0')
 check(game.profile.coins==0 and game.profile.chests[0]==1,'Shop must charge the listed price and store one chest')
 game.profile.unlocked_cards=game.cards.keys().filter(func(id):return game.rules.collectible(id))
 game.activate_button('close')
 game.activate_button('rewards')
 game.activate_button('open_0')
 check(game.profile.coins==45 and game.chest_cards.all(func(reward):return reward.coins==15),'Duplicate rewards must convert to coins')
 check_daily_missions(game)
 game.profile.trophies=135
 game.start_match()
 game.view.prepare()
 check(game.opponent_id==4,'Trophies must choose the water opponent')
 game.activate_button('opponent_tip')
 check(game.toast_text==game.rules.OPPONENTS[4].tip,'Opponent plaque must show its strategy tip')
 game.rules.players[1].health=0
 game.rules.check_end()
 game.check_result()
 game.check_result()
 check(game.profile.trophies==150,'Victory awards trophies only once')
 game.start_match()
 check(game.opponent_id==5,'Crossing the trophy threshold must change the opponent')
 game.profile.trophies=5
 game.rules.players[0].health=0
 game.rules.check_end()
 game.check_result()
 check(game.profile.trophies==0,'Defeat must remove trophies without going below zero')
 game.profile.unlocked_cards.sort()
 var original: Dictionary=game.profile.duplicate(true)
 var backup: String=game.export_profile()
 check(not game.import_profile('{bad json') and game.profile==original,'Malformed backup leaves profile untouched')
 var corrupt: Dictionary=JSON.parse_string(backup)
 corrupt.profile.deck[0]='token_wolf'
 check(not game.import_profile(JSON.stringify(corrupt)) and game.profile==original,'Invalid deck leaves profile untouched')
 game.profile.coins=0
 game.profile.trophies=999
 game.profile.chests=[0,0,0]
 check(game.import_profile(backup) and game.profile==original,'Backup must restore complete profile and progression')
 var legacy: Dictionary=JSON.parse_string(backup)
 legacy.profile.deck[0]='trap_spring'
 legacy.profile.unlocked_cards.append('trap_spring')
 check(game.import_profile(JSON.stringify(legacy)) and game.profile==original,'Importing an old trap preserves the deck, collection and progression')
 # Campaign: ordered stages, one time prizes and no trophies.
 var before_road: Dictionary=game.profile.duplicate(true)
 for bad in [-1,2.5,99,'x']:
  var wrong: Dictionary=JSON.parse_string(backup)
  wrong.profile.campaign=bad
  check(not game.import_profile(JSON.stringify(wrong)) and game.profile==before_road,'Invalid campaign progress leaves profile untouched')
 var older: Dictionary=JSON.parse_string(backup)
 older.profile.erase('campaign')
 check(game.import_profile(JSON.stringify(older)) and game.profile.campaign==0,'A copy made before the campaign starts it from the first duel')
 game.activate_button('home')
 game.activate_button('campaign')
 check(game.panel=='campaign' and game.campaign_road==0,'Campaign must open on the current road')
 game.activate_button('stage_1')
 check(game.screen=='home','A closed stage must not start')
 game.profile.campaign=3
 game.profile.unlocked_cards.erase('saboteur')
 game.activate_button('stage_3')
 check(game.screen=='battle' and game.campaign_stage==3 and game.rules.players[1].board.size()==1,'The stage starts with its own condition')
 var trophies:int=game.profile.trophies
 var purse:int=game.profile.coins
 game.rules.players[1].health=0
 game.rules.check_end()
 game.check_result()
 game.check_result()
 check(game.profile.campaign==4 and game.profile.trophies==trophies and game.profile.coins==purse+110 and game.card_unlocked('saboteur'),'First victory pays the stage prize once and unlocks its card')
 game.activate_button('home')
 check(game.panel=='chest_reveal' and game.chest_cards[0].id=='saboteur','The card won must be shown')
 game.activate_button('close_chest')
 check(game.panel=='campaign' and game.campaign_road==1 and game.campaign_stage==-1,'The map returns on the next road')
 purse=game.profile.coins
 game.start_match(3)
 game.rules.players[1].health=0
 game.rules.check_end()
 game.check_result()
 check(game.profile.campaign==4 and game.profile.coins==purse+50,'Replaying a stage pays only the common prize')
 game.activate_button('home')
 game.start_match(4)
 game.rules.players[0].health=0
 game.rules.check_end()
 game.check_result()
 check(game.profile.campaign==4 and game.profile.trophies==trophies,'A defeat keeps the road and the trophies')
 # The back gesture of a phone walks the screens one step at a time.
 game.activate_button('home')
 game.panel=''
 game.start_match();game.go_back()
 check(game.panel=='pause','Back in a duel must pause, never leave')
 game.go_back()
 check(game.panel.is_empty() and game.screen=='battle','Back again resumes')
 game.activate_button('home');game.panel='credits';game.go_back()
 check(game.panel=='settings','Back from the credits returns to the settings')
 game.go_back();game.activate_button('collection');game.go_back()
 check(game.screen=='home','Back from the collection returns home')
 game.queue_free()
 await process_frame
 print('Concurrent actions: %d failures'%failures)
 quit(1 if failures else 0)


func check_manual_targets(game) -> void:
 var trophies: int=game.profile.trophies
 for encounter in [
  {'trophies':0,'opponent':0,'defender':'drake'},
  {'trophies':60,'opponent':2,'defender':'stoneguard'},
  {'trophies':150,'opponent':5,'defender':'necro'},
 ]:
  game.profile.trophies=encounter.trophies
  game.start_match()
  game.view.prepare()
  check(game.opponent_id==encounter.opponent,'Expected encounter from trophies')
  var attacker=game.rules.spawn(0,'wolf')
  var defender=game.rules.spawn(1,encounter.defender)
  game.view.prepare()
  var hero={'side':1,'hero':true}
  var enemy={'side':1,'uid':defender.uid}
  var ally={'side':0,'uid':attacker.uid}
  game.pointer=game.view.target_center(ally)
  game.pointer_down()
  game.pointer_up()
  check(game.view.manual_attack_targets()==[enemy,hero],'Show only living enemies, including the hero beside a shield')
  game.request_attack(attacker.uid,ally)
  check(game.active_actions.is_empty() and game.toast_text=='Escolha um inimigo.','Reject the friendly target with short feedback')
  game.request_attack(attacker.uid,{'side':1,'uid':-999})
  check(game.active_actions.is_empty(),'A missing enemy cannot be attacked')
  check(game.rules.ai_attack().target.get('side',-1)==0,'The encounter AI chooses a target on the opposing side')
  game.request_attack(defender.uid,ally,1)
  check(game.view.manual_attack_targets().is_empty(),'A locked attacker has no highlighted targets')
  game.active_actions.clear()
  game.request_attack(defender.uid,{'side':0,'hero':true},1)
  check(game.view.manual_attack_targets()==[hero],'A target in action is blocked while the other enemy stays available')
  game.pointer=game.view.target_center(enemy)
  game.pointer_down()
  check(game.queued_attacks.size()==1 and game.active_actions.size()==1,'Tap on a busy enemy must keep the order for the next instant')
  game.queued_attacks.clear()
  game.active_actions.clear()
  game.selected_attacker=attacker.uid
  defender.health=0
  check(game.view.manual_attack_targets()==[hero] and not game.rules.can_attack(0,attacker.uid,enemy).ok,'A dead target disappears before the next layout')
  game.rules.resolve_deaths()
  if encounter.opponent==5:
   check(game.view.manual_attack_targets().size()>1,'Boss death summons new valid targets')
  game.pointer=Vector2.ZERO+Vector2(10,game.logical_size.y/2)
  game.pointer_down()
  check(game.selected_attacker==-1 and game.view.manual_attack_targets().is_empty(),'Tap on empty space cancels the selection')
  game.view.prepare()
  game.pointer=game.view.target_center(ally)
  game.pointer_down()
  game.pointer_up()
  game.pointer=game.view.target_center(hero)
  game.pointer_down()
  check(game.selected_attacker==-1 and game.active_actions.size()==1,'A valid second tap schedules the attack and clears targets')
 game.profile.trophies=trophies

func check_table_call(game) -> void:
 game.start_match()
 var wolf=game.rules.spawn(0,'wolf')
 game.view.prepare()
 var hero={'side':1,'hero':true}
 var heart: Vector2=game.view.layout.life[1]
 var slot: Vector2=game.view.layout.slots[1][0].get_center()
 check(game.view.called_sides().is_empty(),'The table is still while nothing is selected')
 game.selected_attacker=wolf.uid
 check(game.view.called_sides()==[1],'The rival table waves when it can be struck')
 check(game.target_at(heart)==hero,'The heart of the rival is part of the target')
 check(game.target_at(slot)==hero,'Without creatures the whole rival half is the target')
 game.rules.spawn(1,'stoneguard')
 game.view.prepare()
 check(game.target_at(slot).is_empty(),'With creatures an empty slot still cancels')
 game.selected_attacker=-1
 game.drag={'kind':'unit','uid':wolf.uid,'origin':Vector2.ZERO}
 game.pointer=heart
 check(game.view.aimed_side()==1,'The aim over the heart is seen')
 game.pointer_up()
 check(game.active_actions.size()==1 and game.active_actions[0].target==hero,'Releasing on the heart strikes the table')
 game.active_actions.clear()

func check_great_heart(game) -> void:
 var calm: bool=game.reduced_motion
 game.reduced_motion=false
 game.start_match()
 game.view.prepare()
 var heart=game.view.great_heart
 var whole=func():return heart.gone.count(0.0)
 heart.advance(0.01)
 check(heart.shards.size()==30 and whole.call()==30,'The heart starts whole, with one shard for each point of life')
 check(heart.shards.all(func(shard):return not shard.pieces.is_empty()),'Every shard is seen')
 var covered=0.0
 for shard in heart.shards:
  for piece in shard.pieces:covered+=heart.area_of(piece)
 check(absf(covered/heart.area_of(heart.outline)-1.0)<0.005,'The whole heart has no gaps between shards')
 var beats=[]
 for i in range(40):
  heart.advance(0.03)
  beats.append(heart.beat)
 check(beats.max()>0.8 and beats.min()<0.1,'The heart beats during the whole duel')
 var level=func():return heart.borders[1][0].material.get_shader_parameter('level')
 heart.queue_redraw()
 game.reduced_motion=true
 heart.advance(0.03)
 heart.advance(0.03)
 var still=[heart.material,heart.halo.material,heart.shoulders.material,heart.borders[0][0].material]
 check(heart.beat==0.0 and still.all(func(skin):return skin.get_shader_parameter('clock')==0.0 and skin.get_shader_parameter('beat')==0.0),'Reduced motion keeps the crystal and its borders still')
 game.reduced_motion=false
 game.rules.players[1].health=18
 heart.advance(0.05)
 check(whole.call()==18,'Twelve of damage tears twelve shards at once')
 for i in range(60):heart.advance(0.05)
 check(heart.gone.count(1.0)==12,'The torn shards disappear')
 game.view.life_level[1]=18/30.0
 heart.advance(0.05)
 check(absf(level.call()-0.6)<0.01 and absf(heart.shoulders.material.get_shader_parameter('level')-0.6)<0.01,'The border is the life: it empties with the wound')
 check(heart.case.visible,'The dark case is seen where the shards were')
 game.rules.players[1].health=21
 for i in range(60):heart.advance(0.05)
 check(whole.call()==21,'Healing brings shards back')
 game.rules.players[1].health=-4
 for i in range(60):heart.advance(0.05)
 check(heart.gone.count(1.0)==30 and heart.beat==0.0,'Nothing is left at the defeat, and the heart stops')
 game.start_match()
 game.view.prepare()
 heart.advance(0.01)
 check(whole.call()==30,'A new duel starts with the whole heart')
 check_heart_place(game)
 game.reduced_motion=calm

# On any screen the crystal goes from side to side and hides no card, name or button.
func check_heart_place(game) -> void:
 var view=game.view
 var size: Vector2=game.logical_size
 var upright: bool=game.portrait
 for screen in [Vector2(760,1647),Vector2(760,1351),Vector2(1422,800),Vector2(1733,800)]:
  game.logical_size=screen
  game.portrait=screen.y>screen.x
  view.prepare()
  view.great_heart.advance(0.05)
  var heart: Rect2=view.layout.great_heart
  check(absf(heart.size.x/heart.size.y-528.0/290.0)<0.01,'The heart is never stretched')
  check(heart.position.y>0 and heart.end.y<view.layout.slots[1][0].position.y,'The whole heart is seen above the creatures')
  var stone=Array(view.great_heart.outline).map(func(point):return view.great_heart.place(point))
  check(not stone.any(func(point):return view.layout.settings.has_point(point) or view.clock_rect().has_point(point)),'The heart hides neither the corner nor the name of the rival')
  var bounds: AABB=view.great_heart.shoulders.mesh.get_aabb()
  check(bounds.position.x<screen.x*0.05 and bounds.end.x>screen.x*0.95 and bounds.end.y<view.layout.slots[1][0].position.y,'The shoulders reach both borders, above the creatures')
  var line: Dictionary=view.life_border(1,0)
  check(bounds.grow(2).has_point(Vector3(line.points[0].x,line.points[0].y,0)),'The border is born inside the shoulder')
  check(line.points[-1].distance_to(view.life_border(0,0).points[-1])<screen.y*0.05,'Both borders meet at the river')
  game.selected_attacker=-1
  check(game.target_at(Vector2(screen.x*0.2,screen.y*0.19))=={'side':1,'hero':true},'The shoulders are part of the target')
 game.logical_size=size
 game.portrait=upright
 view.prepare()

# At rest a card shows only its cost; its numbers come with the card that is raised.
func check_card_layout(game) -> void:
 game.start_match()
 var calm: bool=game.reduced_motion
 game.reduced_motion=false
 var view=game.view
 game.rules.players[0].hand=['wolf','drake']
 view.prepare()
 check(not view.hand_faces[0].raised and not view.hand_faces[1].raised,'Cards at rest hide attack and health')
 game.selected_card=0
 for i in range(20):
  view.tick(0.05)
  view.prepare()
 check(view.hand_faces[0].raised and not view.hand_faces[1].raised,'The raised card shows attack and health')
 game.selected_card=-1
 for id in game.cards:
  if game.cards[id].kind!='trap':check(view.card_medal(game.cards[id])=='plate' or view.card_medal(game.cards[id]) in view.UI_CELLS,'Every card has a medal: '+id)
 game.reduced_motion=calm

# Cards have weight: they land whole, shake their neighbours, recoil and break in their own way.
func check_weight(game) -> void:
 game.start_match()
 var calm: bool=game.reduced_motion
 game.reduced_motion=false
 var view=game.view
 var near=game.rules.spawn(0,'wolf')
 var foe=game.rules.spawn(1,'treant')
 view.prepare()
 var slot: Rect2=view.unit_views[near.uid].rect
 var landing: Rect2=view.body.landing(slot,0.0,false)
 check(landing.size.x>=slot.size.x and is_equal_approx(landing.end.y,slot.end.y),'The card becomes the creature at full size, standing on its slot')
 check(view.body.landing(slot,9.0,false).is_equal_approx(slot),'A landed creature rests exactly on its slot')
 view.body.pound(slot.get_center()+Vector2(slot.size.x,0),1.0)
 view.body.kick(foe.uid,Vector2.UP,6)
 view.body.advance(0.05)
 check(view.body.offset(near.uid).y<0 and absf(view.body.tilt(foe.uid))>0.0,'Neighbours hop and the victim turns')
 for i in range(120):view.body.advance(1.0/30)
 check(view.body.springs.is_empty(),'Everything comes back to rest')
 var broken=view.break_lines(7)
 var area=0.0
 for piece in broken:
  for k in range(1,piece.size()-1):area+=absf((piece[k]-piece[0]).cross(piece[k+1]-piece[0]))/2
 check(absf(area-1.0)<0.01,'The pieces add up to the whole card')
 check(broken!=view.break_lines(38),'Each creature breaks along its own lines')
 game.reduced_motion=true
 view.body.pound(slot.get_center(),1.0)
 view.body.kick(foe.uid,Vector2.UP,6)
 view.body.advance(0.05)
 check(view.body.springs.is_empty() and view.body.rims.is_empty(),'Reduced motion keeps the cards still')
 game.reduced_motion=calm

func check_one_at_a_time(game) -> void:
 game.start_match()
 game.profile.guard_seen=true
 var calm: bool=game.reduced_motion
 game.reduced_motion=false
 game.rules.players[1].hand=[];game.rules.players[1].mana=0
 var wolf=game.rules.spawn(0,'wolf')
 game.view.prepare()
 for foe in game.rules.players[1].board:foe.delay=9.0
 game.rival_wait=0.0
 game.rival_elapsed=1.0
 game.request_attack(wolf.uid,{'side':1,'hero':true})
 game.advance_battle(0.1)
 check(is_equal_approx(game.rival_elapsed,1.0),'The rival waits while the blow of the player lands')
 game.rival_wait=game.RIVAL_PATIENCE
 game.advance_battle(0.1)
 check(game.rival_elapsed>1.0,'A chain of orders does not hold the rival forever')
 game.active_actions.clear()
 # Orders on different targets also leave one by one, and none is lost.
 var squad=[]
 for i in range(4):squad.append(game.rules.spawn(0,'wolf'))
 var foes=[]
 for i in range(4):
  foes.append(game.rules.spawn(1,'golem'))
  foes[i].shield=false
 for foe in foes:foe.delay=9.0
 game.view.prepare()
 game.rival_elapsed=-99.0
 for i in range(4):game.request_attack(squad[i].uid,{'side':1,'uid':foes[i].uid})
 check(game.active_actions.size()==1 and game.queued_attacks.size()==3,'Each blow is seen on its own')
 for i in range(125):
  game.advance_battle(1.0/60)
  check(game.active_actions.filter(func(a):return not a.resolved).size()<=1,'Two blows of the player at the same time')
 check(game.queued_attacks.is_empty() and foes.all(func(foe):return foe.health<foe.max_health),'Every order in the row must land')
 game.active_actions.clear()
 game.view.advance_numbers(9.0)
 game.view.waiting_words.clear()
 for i in range(5):game.view.add_number({'position':Vector2(200,200),'text':'PALAVRA %d'%i,'color':Color.WHITE,'age':0.0})
 check(game.view.floats.size()==game.view.WORDS_AT_ONCE and game.view.waiting_words.size()==3,'Words take turns')
 game.view.add_number({'position':Vector2(200,200),'kind':'damage','text':'−3','amount':3,'color':Color.WHITE,'age':0.0})
 check(game.view.floats.size()==3,'Damage is always shown at once')
 for i in range(12):
  game.view.advance_numbers(0.1)
  game.view.release_words(0.1)
 check(game.view.waiting_words.is_empty(),'No word waits after its moment')
 game.reduced_motion=calm

func check_match_controls(game) -> void:
 for level in range(3):
  game.difficulty=level
  game.start_match()
  check(game.rules.ai_level==level and game.rival_interval()==[4.5,3.0,2.0][level],'Selected level must set rival cadence')
  var rival=game.rules.players[1]
  rival.hand=['ember_spark']
  rival.mana=1
  game.advance_battle(game.rival_interval()-0.01)
  check(game.active_actions.is_empty(),'Rival acted before its interval')
  game.advance_battle(0.02)
  check(game.active_actions.size()==1 and game.active_actions[0].side==1,'Rival did not act at its interval')
 game.difficulty=game.rules.DEFAULT_AI_LEVEL
 game.start_match()
 game.view.prepare()
 check(game.view.buttons.any(func(b):return b.id=='pause'),'Pause control is missing')
 for i in range(game.EMOTES.size()):
  game.activate_button('emotes')
  game.view.prepare()
  check(game.view.buttons.filter(func(b):return b.id.begins_with('emote_')).size()==4,'Expected four available emotes')
  game.activate_button('emote_%d'%i)
  check(game.emote_text==game.EMOTES[i] and game.emote_time==2 and not game.emotes_open,'Emote did not display or close selector')
 var player=game.rules.players[0]
 player.hand=['ember_spark','ember_spark']
 player.mana=1
 game.view.prepare()
 game.request_play(0)
 game.advance_battle(0.25)
 var before=[game.active_actions[0].age,game.energy_elapsed,game.rival_elapsed,player.play_delay,game.emote_time,game.view.clock]
 game.activate_button('pause')
 game._process(7)
 game.advance_actions(7)
 game.request_play(1)
 check(game.panel=='pause' and game.view.buttons.any(func(b):return b.id=='resume'),'Pause panel did not offer resume')
 check(game.active_actions.size()==1 and player.board.is_empty() and player.mana==1,'A move resolved or was added while paused')
 check(before==[game.active_actions[0].age,game.energy_elapsed,game.rival_elapsed,player.play_delay,game.emote_time,game.view.clock],'A timer advanced while paused')
 game.activate_button('resume')
 game._process(0.30)
 check(game.panel.is_empty() and player.board.size()==1 and player.mana==0,'Resume did not continue the pending move')
 check(game.emote_time<2 and player.play_delay==game.rules.GLOBAL_PLAY_DELAY,'Resume should resolve the card and start the global delay')
 game.advance_battle(0.1)
 check(player.play_delay<game.rules.GLOBAL_PLAY_DELAY,'Global delay should decrease while the battle runs')


func check_daily_missions(game) -> void:
 var today: String=game.local_mission_day()
 game.refresh_daily('2000-01-01')
 game.daily_progress(0,3)
 check(game.refresh_daily(today) and game.profile.daily.progress==[0,0,0],'Local date rollover must reset daily progress')
 game.profile.daily.erase('element')
 check(game.refresh_daily(today) and game.profile.daily.has('element'),'A damaged stored mission must be rebuilt')
 game.start_match()
 game.play_events([{'kind':'damage','target':{'side':0,'hero':true},'amount':8}],'fire')
 game.play_events([{'kind':'damage','target':{'side':1,'hero':true},'amount':15}],'fire')
 check(game.profile.daily.progress[2]==15,'Only damage to the enemy counts toward the mission')
 game.profile.daily.element=0
 game.record_duel_element('fireball')
 game.rules.players[1].health=0
 game.rules.check_end()
 game.check_result()
 game.check_result()
 check(game.profile.daily.progress==[1,1,15],'Only one completed duel and matching win should count')
 var coins:int=game.profile.coins
 var rare:int=game.profile.chests[1]
 game.claim_daily(1)
 game.claim_daily(1)
 game.claim_daily(0)
 check(game.profile.coins==coins+60 and game.profile.chests[1]==rare+1,'Only a completed and unclaimed mission grants its coins and chest')
 check(not game.refresh_daily(today) and game.profile.daily.claimed[1],'Same-day refresh must preserve claims')


func check_fluid_combat(game) -> void:
 # Three creatures ordered at once on one target: every order lands, one after the other.
 game.start_match()
 var hero={'side':1,'hero':true}
 var squad=[]
 for i in range(3):squad.append(game.rules.spawn(0,'wolf'))
 var expected=30
 game.view.prepare()
 for unit in squad:
  expected-=game.rules.effective_attack(0,unit)
  game.request_attack(unit.uid,hero)
 check(game.active_actions.size()==1 and game.queued_attacks.size()==2,'Orders on a busy target must wait')
 for i in range(15):game.advance_battle(0.1)
 check(game.rules.players[1].health==expected and game.queued_attacks.is_empty(),'Every queued attack must land within a moment')
 # Energy of a card in the air cannot be spent twice.
 game.start_match()
 var player=game.rules.players[0]
 player.hand=['wolf','crystal','bolt','barrier'];player.mana=4;game.rival_elapsed=-99.0
 game.view.prepare()
 game.request_play(0)
 player.mana=3
 game.request_power(hero)
 player.mana=4
 check(game.active_actions.size()==1,'The power cannot use energy already promised to a card')
 game.request_play(2,hero)
 check(game.queued.get('id','')=='bolt','An affordable second card waits for the first')
 for i in range(30):game.advance_battle(0.1)
 check(game.rules.players[1].health==28 and player.board.size()==1,'Both cards must resolve')
 # The new card of a slot can be used as soon as the old one has left it.
 game.start_match()
 player=game.rules.players[0];player.hand[0]='wolf';player.mana=10
 game.view.prepare();game.request_play(0);game.advance_battle(0.5)
 check(not game.card_locked(0,0),'A resolved card must free its slot')
 # Trouble of the rival is not told to the player.
 game.toast_text=''
 game.request_attack(-5,hero,1)
 check(game.toast_text=='','Rival failures must stay silent')
 # Ability effects start from the creature of this match, not from an old one.
 game.start_match()
 game.rules.players[0].hand[0]='drake';game.rules.players[0].mana=10
 game.view.last_spots[game.rules.next_uid]=Vector2(-999,-999)
 game.view.prepare();game.request_play(0);game.advance_battle(0.5)
 var names=game.view.floats.filter(func(n):return n.text=='Cuspe Flamejante')
 check(names.size()==1 and names[0].position.x>0,'Ability must start at the summoned creature')
 game.view.reset_effects()
 check(game.view.last_spots.is_empty(),'Positions must not survive the match')
 # State changes are named over the creature.
 game.start_match()
 player=game.rules.players[0];player.hand[0]='blessing';player.mana=10
 var ally=game.rules.spawn(0,'wolf')
 game.view.prepare();game.request_play(0,{'side':0,'uid':ally.uid});game.advance_battle(0.5)
 check(game.view.floats.any(func(n):return n.text=='+2/+2'),'A blessing must show what it gave')
 # A whole row frozen at once keeps each word inside its own slot.
 var row=[]
 for i in range(3):row.append(game.rules.spawn(1,'treant'))
 game.view.prepare()
 for unit in row:game.view.ingest([{'kind':'freeze','target':{'side':1,'uid':unit.uid}}],game.rules.players)
 var pitch: float=game.view.layout.slots[0][1].position.x-game.view.layout.slots[0][0].position.x
 var words=game.view.floats.filter(func(n):return n.text=='CONGELADA')
 check(words.size()==3 and words.all(func(n):return game.title_font.get_string_size(n.text,HORIZONTAL_ALIGNMENT_LEFT,-1,n.sprite.get_theme_font_size('font_size')).x<=pitch),'State words must not overlap their neighbours')
 # Reading a card stops rules and effects together.
 player.hand[0]='wolf';player.play_delay=0
 for i in range(20):game.advance_battle(0.1)
 game.request_play(0)
 game.inspect_id='wolf'
 var still=[game.clock,game.active_actions[0].age,game.view.clock]
 game._process(0.5)
 check(still==[game.clock,game.active_actions[0].age,game.view.clock],'Inspection must hold rules and effects in step')
 game.inspect_id=''
 game._process(0.1)
 check(not game.scene_held and game.clock>still[0],'Closing the card must resume the match')
 # Giving up takes two taps and counts as one defeat.
 var losses: int=game.profile.losses
 game.activate_button('pause')
 game.activate_button('surrender')
 check(not game.rules.done and game.surrender_armed,'One tap must not give up')
 game.activate_button('surrender')
 check(game.rules.done and game.rules.outcome=='lose' and game.panel=='result' and game.profile.losses==losses+1,'Giving up must settle the match')

func check_quick_controls(game) -> void:
 game.start_match()
 var player=game.rules.players[0]
 player.hand=['wolf','ember_spark','bolt','barrier']
 player.mana=10
 game.view.prepare()
 var tap=func(index):
  game.pointer=game.view.hand_views[index].base_rect.get_center()
  game.pointer_down()
  game.pointer_up()
 tap.call(0)
 check(game.selected_card==0 and game.active_actions.is_empty(),'First tap must only select the card')
 tap.call(0)
 check(game.active_actions.size()==1,'Second tap must play the creature')
 game.advance_battle(0.6)
 check(player.board.size()==1 and player.play_delay>0,'Creature must land')
 game.advance_battle(0.2)
 game.request_play(1)
 check(game.active_actions.all(func(a):return a.id!='ember_spark') and not game.queued.is_empty(),'A card dropped during the delay must wait in the queue')
 for i in range(20):game.advance_battle(0.1)
 check(player.board.size()==2 and game.queued.is_empty(),'The queued card must be played when the delay ends')
 # A release close to a target counts as that target.
 var foe=game.rules.spawn(1,'treant')
 game.view.prepare()
 var near=game.view.target_center({'side':1,'uid':foe.uid})+Vector2(game.view.layout.slot_sizes[1].x*0.62,0)
 var target=game.assisted_target(near,func(t):return t.side==1)
 check(target.get('uid',-1)==foe.uid,'Release beside a creature must snap to it')
