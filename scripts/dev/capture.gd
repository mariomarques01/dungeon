extends SceneTree
# Used by capture.sh. Needs --fixed-fps: drawing is only on for the frames that are saved.
func _initialize() -> void:call_deferred('run')

func run() -> void:
 seed(5)
 var game=load('res://scenes/tavern.tscn').instantiate()
 root.add_child(game)
 for i in range(3):await process_frame
 game.sound_on=false
 game.audio_engine.set_enabled(false)
 game.start_match()
 game.reduced_motion=OS.get_environment('STILL')=='1'
 game.tutorial_visible=false
 game.view.versus.clear()
 game.profile.guard_seen=OS.get_environment('NEW')!='1'
 game.view.first_blood=true
 var rules=game.rules
 rules.players[0].hand=['dragon','wolf','bolt','frost']
 rules.players[0].mana=10
 var wolf=rules.spawn(0,'wolf')
 var knight=rules.spawn(0,'knight')
 var victim=rules.spawn(1,'treant')
 victim.shield=false
 rules.spawn(1,'beetle').shield=false
 # The rival stays quiet during the shot.
 game.rival_elapsed=-99.0
 RenderingServer.render_loop_enabled=false
 for i in range(20):await process_frame
 var move=OS.get_environment('MOVE')
 var foe={'side':1,'uid':victim.uid}
 # Frame of the touch on the threatened target.
 var tap_at=-1
 var tapped={}
 match move:
  'attack':game.request_attack(wolf.uid,foe)
  'kill':
   victim.health=1
   game.request_attack(knight.uid,foe)
  'hero':game.request_attack(wolf.uid,{'side':1,'hero':true})
  'summon':game.request_play(1)
  'legend':game.request_play(0)
  'bolt':game.request_play(2,foe)
  'idle':pass
  'armor':
   for player in rules.players:player.armor=7
   rules.players[0].hand=['treant','knight','barrier','frostling','golem']
  'threat_card','threat_heart','tap_card','tap_heart','late_card','late_heart','wait_card','wait_heart':
   if OS.get_environment('NEW')=='1':rules.players[0].armor=2
   game.guard_left=6.0 if move.begins_with('wait') else 0.0
   rules.players[1].hand=[]
   for u in rules.players[1].board:u.attacks=1;u.delay=0.0
   rules.players[1].board[1].attacks=0
   # The announcement begins on frame 0.
   game.rival_elapsed=game.rival_interval()-game.INTENT_SECONDS
   var t={'side':0,'uid':wolf.uid} if move.ends_with('_card') else {'side':0,'hero':true}
   game.announce({'kind':'attack','uid':victim.uid,'target':t})
   tap_at=40 if move.begins_with('tap') else 90 if move.begins_with('late') else -1
   tapped=t
  _:
   var id=move.trim_prefix('card.')
   if not move.begins_with('card.') or not game.cards.has(id):
    push_error('Unknown move '+move)
    quit(1)
    return
   rules.players[0].hand[0]=id
   match game.cards[id].get('target','none'):
    'none':game.request_play(0)
    'friendly_minion':game.request_play(0,{'side':0,'uid':wolf.uid})
    _:game.request_play(0,foe)
 var frames=Array(OS.get_environment('FRAMES').split(',')).map(func(value):return int(value))
 var screen=Vector2i(root.get_texture().get_size())/(1 if OS.get_environment('FULL')=='1' else 2)
 var columns=6 if screen.y>screen.x else 3
 var sheet=Image.create(screen.x*mini(columns,frames.size()),screen.y*ceili(frames.size()/float(columns)),false,Image.FORMAT_RGB8)
 var count=0
 for i in range(int(frames.max())+1):
  if i==tap_at:
   game.pointer=game.view.target_center(tapped)
   game.pointer_down();game.pointer_up()
  await process_frame
  if i+1 in frames:RenderingServer.render_loop_enabled=true
  if i in frames:
   await RenderingServer.frame_post_draw
   var shot=root.get_texture().get_image()
   shot.convert(Image.FORMAT_RGB8)
   shot.resize(screen.x,screen.y)
   sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,screen),Vector2i(count%columns,count/columns)*screen)
   count+=1
   if not i+1 in frames:RenderingServer.render_loop_enabled=false
 sheet.save_png(OS.get_environment('OUT'))
 quit()
