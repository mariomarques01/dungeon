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
 game.profile.auto_attack=false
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
 game.request_attack(unit.uid,enemy)
 game.request_play(0)
 game.request_play(0)
 game.place_support(0,0)
 game.request_attack(unit.uid,enemy)
 game.request_play(1,enemy)
 game.rival_elapsed=game.rival_interval()
 game.advance_battle(0.01)
 check(game.active_actions.size()==3,'Expected one attack and two independent casts')
 check(rival.health==30 and player.board.size()==1 and rival.board.is_empty(),'Rules changed before impact')
 check(player.supports[0].id=='','Support consumed a casting card')
 game.advance_battle(0.38)
 check(rival.health==30-unit.attack and rival.board.is_empty() and player.board.size()==1,'Only attack should have hit')
 game.advance_battle(0.15)
 check(player.board.size()==2 and rival.board.size()==1,'Both summons should have landed')
 game.advance_battle(1)
 check(game.active_actions.is_empty(),'Finished actions retained their locks')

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
 check(player.hand[1]=='bolt' and game.toast_text.begins_with('Ação cancelada'),'Missing fizzle feedback or spell consumed')
 game.advance_battle(1)
 check(game.active_actions.is_empty(),'Fizzle retained a lock')

 # The twelve-second pulse resolves support without drawing a card.
 game.start_match()
 player=game.rules.players[0]
 player.supports[0].id='ember_spark'
 player.supports[0].defense=true
 var opening_hand=player.hand.duplicate()
 var opening_deck=player.deck.duplicate()
 game.support_elapsed=game.SUPPORT_SECONDS-0.05
 game.advance_battle(0.1)
 check(player.armor>0,'Support pulse must still resolve')
 check(player.hand==opening_hand and player.deck==opening_deck,'Support pulse must not draw')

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
  var snapshot=[action.age,game.energy_elapsed,game.rival_elapsed,game.support_elapsed]
  if reference.is_empty():reference=snapshot
  check(snapshot==reference and is_equal_approx(action.age,0.25),'Animation speed and hit-stop must not advance or freeze rules')
  check(is_equal_approx(game.view.visual_action_age(action),0.25*speed),'Visual windup should use animation speed')
  game._process(0.28)
  check(game.rules.players[0].board.size()==1,'Impact time must be independent of animation speed')
 game.speed=1.0

 check_match_controls(game)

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
 game.profile.auto_attack=true
 var automatic=game.rules.spawn(0,'wolf')
 game.view.prepare()
 game.advance_auto_attacks(0.59)
 check(game.active_actions.is_empty(),'Automatic attack must wait 0.6 s')
 game.press={'kind':'unit','uid':automatic.uid}
 game.advance_auto_attacks(1.0)
 check(game.active_actions.is_empty(),'Automatic attack must wait for manual targeting')
 game.press={}
 game.advance_auto_attacks(0.02)
 check(game.active_actions.size()==1 and game.active_actions[0].uid==automatic.uid,'Ready creature must attack automatically')
 game.start_match()
 game.profile.auto_attack=false
 game.rules.spawn(0,'wolf')
 game.view.prepare()
 game.advance_auto_attacks(1.0)
 check(game.active_actions.is_empty(),'Manual setting must disable automatic attacks')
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
 game.profile.unlocked_cards=game.cards.keys().filter(func(id):return not game.cards[id].get('token',false))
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
 game.queue_free()
 await process_frame
 print('Concurrent actions: %d failures'%failures)
 quit(1 if failures else 0)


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
 var before=[game.active_actions[0].age,game.energy_elapsed,game.rival_elapsed,game.support_elapsed,player.play_delay,game.emote_time,game.view.clock]
 game.activate_button('pause')
 game._process(7)
 game.advance_actions(7)
 game.request_play(1)
 check(game.panel=='pause' and game.view.buttons.any(func(b):return b.id=='resume'),'Pause panel did not offer resume')
 check(game.active_actions.size()==1 and player.board.is_empty() and player.mana==1,'A move resolved or was added while paused')
 check(before==[game.active_actions[0].age,game.energy_elapsed,game.rival_elapsed,game.support_elapsed,player.play_delay,game.emote_time,game.view.clock],'A timer advanced while paused')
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
