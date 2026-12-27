extends RefCounted
# Recorded, element-specific sound events and a licensed orchestral dungeon score.
const ROUTES = {"sword":"steel","blade":"steel","fire":"fire","shield":"shield","ice":"ice","lightning":"lightning","storm":"storm","earth":"earth","water":"water","heal":"heal","spark":"shield","steel":"steel","arcane":"arcane","nature":"nature","dark":"shadow","bite":"beast"}
# Synthesized layers: an elemental body plus an explosion sized by the damage.
const PREMIUM=['boom_1','boom_2','boom_3','boom_4','hit_fire','hit_ice','hit_lightning','hit_arcane','hit_shadow','hit_nature','hit_earth','hit_steel','hit_bite','cast_fire','cast_ice','cast_lightning','cast_arcane','cast_shadow','cast_nature','cast_earth','cast_steel','bless','armor_up','slam_light','slam_heavy','legendary','resonance','energy_full','victory','defeat']
const FAMILIES={'fire':'fire','ice':'ice','water':'ice','lightning':'lightning','storm':'lightning','wind':'lightning','arcane':'arcane','dark':'shadow','nature':'nature','heal':'nature','earth':'earth','steel':'steel','shield':'steel','bite':'bite'}
const BODY_GAIN=[-11.0,-8.0,-5.0,-3.0]
const BOOM_GAIN=[-15.0,-10.0,-6.0,-2.5]
const BODY_PITCH=[1.18,1.05,0.96,0.86]
const MAX_VOICES=16
var game
var streams: Dictionary = {}
var music: AudioStreamPlayer
var voices: Array = []
var next_voice=0
var history: Array = []
var enabled = true
var duck = 0.0
var music_level = -14.0

func _init(owner) -> void:
 game=owner
 if AudioServer.get_bus_effect_count(0)==0:
  var limiter=AudioEffectLimiter.new()
  limiter.ceiling_db=-1.0
  limiter.threshold_db=-1.0
  AudioServer.add_bus_effect(0,limiter)
 for kind in ["steel","fire","ice","lightning","water","earth","storm","charge","shield","heal","hurt","armor","freeze","ui","card_soft","beast","shadow","arcane","nature","summon_stone","death_soft","steel_light","steel_heavy","wood_hit","stone_hit","bite_hit","ward_break"]:
  streams[kind]=load("res://assets/v2/audio/"+kind+".ogg")
 for kind in PREMIUM:streams[kind]=load("res://tavern_assets/premium/sfx/"+kind+".ogg")
 music=AudioStreamPlayer.new()
 music.stream=load("res://assets/v2/audio/dungeon-score.ogg")
 music.stream.loop=true
 music.volume_db=music_level
 game.add_child(music)

func update(delta: float) -> void:
 duck=maxf(0,duck-delta)
 if is_instance_valid(music): music.volume_db=lerpf(music.volume_db,music_level-(5.0 if duck>0 else 0.0),minf(1,delta*7))

func set_enabled(value: bool) -> void:
 enabled=value
 if not value:
  music.stream_paused=true
  for voice in voices:
   voice.stop()
 elif game.screen=="battle" and not game.done: start_music()

func start_music() -> void:
 if not enabled: return
 music.stream_paused=false
 if not music.playing: music.play()
 music_level=-14.0

func set_match_paused(paused: bool) -> void:
 music.stream_paused=paused or not enabled
 for voice in voices:voice.stream_paused=paused

func finish_music() -> void:
 music_level=-25.0

func stop_music() -> void:
 music.stop()

func clip_for(art: String) -> String:
 return ROUTES.get(art,"steel")

func play(kind: String, volume = -3.0, pitch = 1.0,context: Dictionary={}) -> void:
 if not enabled or not streams.has(kind): return
 if next_voice==voices.size():
  var added=AudioStreamPlayer.new()
  game.add_child(added)
  voices.append(added)
 var voice=voices[next_voice]
 next_voice=(next_voice+1)%MAX_VOICES
 voice.stop()
 voice.stream=streams[kind]
 voice.volume_db=volume
 voice.pitch_scale=pitch
 voice.play()
 var entry={"kind":kind,"tick":Time.get_ticks_msec()};entry.merge(context,true);history.append(entry)
 if history.size()>64: history.pop_front()
 if kind!="ui": duck=0.75

func charge(style: String) -> void:
 play("card_soft",-10.0)
 play('cast_'+FAMILIES.get(style,'arcane'),-11.0,randf_range(0.96,1.05))

func hit(style: String,tier: int,context: Dictionary={}) -> void:
 var level=clampi(tier,1,4)-1
 play('hit_'+FAMILIES.get(style,'steel'),BODY_GAIN[level],BODY_PITCH[level]*randf_range(0.96,1.04),context)
 play('boom_'+str(level+1),BOOM_GAIN[level],randf_range(0.95,1.05))
 # The score steps back for longer after a bigger hit.
 duck=0.5+0.35*level

func land(card: Dictionary) -> void:
 var heavy=int(card.cost)>=5
 play('slam_heavy' if heavy else 'slam_light',-4.0 if heavy else -8.0,randf_range(0.94,1.05))
 if card.id in ['wolf','panther','gryphon','dragon','demon','wyrm','token_wolf']:play('beast',-10.0,0.72 if heavy else 1.0)

func action_clip(id: String,element: String) -> String:
 if id in ['wolf','panther','serpent','gryphon','token_wolf']:return 'bite_hit'
 if id in ['treant']:return 'wood_hit'
 if id in ['stoneguard','golem']:return 'stone_hit'
 if id in ['knight','beetle']:return 'steel_heavy'
 if id=='token_skeleton':return 'steel_light'
 return clip_for(element)
