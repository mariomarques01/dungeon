extends Control
const Rules=preload('res://scripts/tavern_rules.gd')
const View=preload('res://scripts/tavern_view.gd')
const ArenaRoom=preload("res://scripts/tavern_environment.gd")
const Audio=preload('res://scripts/combat_audio.gd')
const Cloud=preload('res://scripts/tavern_cloud.gd')
const Dialog=preload('res://scripts/tavern_dialog.gd')
const STORAGE='dungeon_tavern_v3'
const EMOTES=['Olá!','Boa jogada!','Obrigado!','Belo duelo!']
const PANEL_BUTTONS={'pause':['resume','surrender'],'settings':['mute','speed','motion','credits','theme','tilt','difficulty','backup','cloud','close'],'credits':['close','licenses'],'result':['home','chests'],'rewards':['close','open_0','open_1','open_2'],'chest_reveal':['close_chest'],'missions':['close','claim_0','claim_1','claim_2'],'shop':['close','buy_0','buy_1','buy_2'],'campaign':['close','road_previous','road_next','stage_0','stage_1','stage_2','stage_3','stage_4','stage_5','stage_6','stage_7','stage_8','stage_9','stage_10','stage_11']}
var title_font=preload('res://assets/title.ttf')
var body_font=preload('res://tavern_assets/reading.ttf')
var cards: Dictionary
var rules
var view
var audio_engine
var art_layer: Control
var overlay: Node2D
var screen='home'
var panel=''
var difficulty=Rules.DEFAULT_AI_LEVEL
var emotes_open=false
var emote_text=''
var emote_time=0.0
var profile={'deck':Rules.DEFAULT_DECK.duplicate(),'coins':0,'xp':0,'wins':0,'losses':0,'intro_seen':false,'guard_seen':false,'reduced_motion':false}
var reduced_motion=false
var arena_theme=0
var parallax_contact=false
var tilt_available=false
var tilt_enabled=false
var tilt_home=Vector2.ZERO
var tilt_value=Vector2.ZERO
var tilt_calibrated=false
var web_tilt_callback
var sound_on=true
var speed=1.0
var active_actions: Array[Dictionary]=[]
var next_action_id=0
var portrait=false
var logical_size=Vector2(1280,800)
var board_transform=Transform2D.IDENTITY
var pointer=Vector2.ZERO
var press={}
var drag={}
var selected_card=-1
var selected_attacker=-1
var hover_card=-1
var inspect_id=''
var collection_page=0
var collection_filter=0
var toast_text=''
var toast_time=0.0
var clock=0.0
var match_serial=0
var rewarded=false
const QA_SPELLS=['fireball','meteor','bolt','missiles','tide','frost','blizzard','healing','blessing','roots','pack','barrier','vortex','rune_blade','crystal','wisdom']
var qa_spell_preview=false
var qa_load_preview=false
var qa_load_elapsed=INF
var qa_load_cycles=0
var qa_spell_index=0
var qa_spell_delay=0.0
const PerfMonitor = preload("res://scripts/tavern_perf.gd")
var perf: PerfMonitor
var qa_enabled=false
var qa_seed=-1
var qa_sample_start=0
var qa_frames=0
var qa_frame_label=''
var previous_viewport=Vector2.ZERO
var backdrop_screen=''
var web_touch_callback
var done: bool:
 get: return rules!=null and rules.done
class TopLayer extends Node2D:
 var game
 func _draw() -> void:
  game.view.paint_overlay(self)

func _exit_tree() -> void:
 if OS.has_feature('web'):
  if perf:JavaScriptBridge.eval("document.getElementById('dungeon-perf')?.remove()")
  JavaScriptBridge.eval("window.dungeonClassicActive=false; window.dungeonSetTilt?.(false); delete window.dungeonTilt; delete window.dungeonSetTilt; delete window.dungeonImportProfile; delete window.dungeonBackupRestored; document.getElementById('dungeon-backup')?.remove();")

func _ready() -> void:
 if OS.has_feature('web'):JavaScriptBridge.eval('window.dungeonClassicActive=true;')
 # iPhones route page audio as a ringtone by default: quieter, and mute with the side switch.
 if OS.has_feature('web'):JavaScriptBridge.eval("try{if(navigator.audioSession)navigator.audioSession.type='playback'}catch(_){}")
 title_font.fallbacks=[preload('res://assets/symbols.ttf')]
 body_font.fallbacks=[preload('res://assets/symbols.ttf')]
 cards=JSON.parse_string(FileAccess.get_file_as_string('res://tavern_assets/cards.json'))
 rules=Rules.new(cards)
 load_profile()
 dialog=Dialog.new();add_child(dialog)
 dialog.chosen.connect(func(id,value):
  if dialog_answer.is_valid():dialog_answer.call(id,value))
 cloud=Cloud.new();add_child(cloud);cloud.setup(self)
 art_layer=Control.new();art_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(art_layer)
 overlay=TopLayer.new();overlay.z_index=100;overlay.game=self;add_child(overlay)
 view=View.new(self)
 audio_engine=Audio.new(self);audio_engine.set_enabled(sound_on)
 if OS.has_feature('web'):
  install_web_touch()
  install_web_tilt()
 else:tilt_available=OS.has_feature('mobile')
 if OS.has_feature('web'):
  var mode=str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('qa') || ''"))
  if JavaScriptBridge.eval("new URLSearchParams(location.search).get('perf') === '1'"):
   perf = PerfMonitor.new()
   perf.attach()
  else:
   qa_load_preview=mode=='load'
   qa_enabled=mode in ['1','fx']
   qa_spell_preview=mode=='fx'
 if qa_enabled:
  var seed_text=str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('seed') || ''"))
  if seed_text.is_valid_int():qa_seed=seed_text.to_int()
 layout_board();view.prepare();queue_redraw();overlay.queue_redraw()

func install_web_touch() -> void:
 web_touch_callback=JavaScriptBridge.create_callback(web_touch)
 JavaScriptBridge.get_interface('window').dungeonTouch=web_touch_callback
 JavaScriptBridge.eval("""
 (() => {
  const canvas=document.getElementById('canvas');
  let finger=null;
  canvas.style.touchAction='none';
  for(const type of ['touchstart','touchmove','touchend','touchcancel']) {
   canvas.addEventListener(type,event=>{
    if(!window.dungeonClassicActive)return;
    event.preventDefault();event.stopImmediatePropagation();
    if(type==='touchstart' && finger===null) finger=event.changedTouches[0].identifier;
    const touch=Array.from(event.changedTouches).find(t=>t.identifier===finger);
    if(!touch)return;
    const rect=canvas.getBoundingClientRect();
    window.dungeonTouch(type,(touch.clientX-rect.left)/rect.width,(touch.clientY-rect.top)/rect.height);
    if(type==='touchend'||type==='touchcancel')finger=null;
   },{capture:true,passive:false});
  }
 })();
 """)

func web_touch(args: Array) -> void:
 if not view or args.size()<3:return
 pointer=board_transform.affine_inverse()*(Vector2(float(args[1]),float(args[2]))*size)
 match str(args[0]):
  'touchstart':pointer_down()
  'touchmove':pointer_move()
  'touchend':pointer_up()
  'touchcancel':press={};drag={};hover_card=-1;parallax_contact=false

func install_web_tilt() -> void:
 tilt_available=str(JavaScriptBridge.eval("window.isSecureContext && typeof window.DeviceOrientationEvent !== 'undefined' && navigator.maxTouchPoints > 0 ? 'yes' : 'no'"))=='yes'
 if not tilt_available:return
 web_tilt_callback=JavaScriptBridge.create_callback(web_tilt)
 JavaScriptBridge.get_interface('window').dungeonTilt=web_tilt_callback
 JavaScriptBridge.eval("""
 (() => {
  function sample(event) {
   if (event.gamma == null || event.beta == null) return;
   const angle=(screen.orientation?.angle ?? window.orientation ?? 0)*Math.PI/180;
   const x=event.gamma/90, y=event.beta/90;
   window.dungeonTilt?.(x*Math.cos(angle)+y*Math.sin(angle),-x*Math.sin(angle)+y*Math.cos(angle));
  }
  let ticket=0;
  window.dungeonSetTilt=async enabled=>{
   const current=++ticket;
   window.removeEventListener('deviceorientation',sample);
   if (!enabled) return;
   try {
    const Device=window.DeviceOrientationEvent;
    const allowed=typeof Device.requestPermission!=='function' || await Device.requestPermission()==='granted';
    if (current!==ticket) return;
    if (allowed) window.addEventListener('deviceorientation',sample,{passive:true});
    else window.dungeonTilt?.('denied');
   } catch (_) {
    if (current===ticket) window.dungeonTilt?.('denied');
   }
  };
 })();
 """)

func web_tilt(args: Array) -> void:
 if not tilt_enabled or args.is_empty():return
 if args.size()==1:
  tilt_enabled=false
  notify('Inclinação indisponível. O parallax por toque continua ativo.')
  return
 record_tilt(Vector2(float(args[0]),float(args[1])))

func record_tilt(sample: Vector2) -> void:
 if not tilt_calibrated:
  tilt_home=sample
  tilt_calibrated=true
 tilt_value=((sample-tilt_home)*2.4).limit_length()

func toggle_tilt() -> void:
 if not tilt_available or reduced_motion:return
 tilt_enabled=not tilt_enabled
 tilt_calibrated=false
 tilt_value=Vector2.ZERO
 if OS.has_feature('web'):
  JavaScriptBridge.eval("window.dungeonSetTilt("+str(tilt_enabled)+");")

func environment_lean() -> Vector2:
 if reduced_motion or screen!='battle' or not panel.is_empty():return Vector2.ZERO
 if tilt_enabled and not OS.has_feature('web'):
  var gravity=Input.get_gravity()
  if gravity.length_squared()>0.01:record_tilt(Vector2(gravity.x,-gravity.y)/9.81)
 var touch=Vector2.ZERO
 if parallax_contact and logical_size.x>0 and logical_size.y>0:
  touch=(pointer/logical_size*2.0-Vector2.ONE).limit_length()
 return (touch*0.74+(tilt_value if tilt_enabled else Vector2.ZERO)).limit_length()

const CHEST_NAMES=['Comum','Raro','Épico']
const CHEST_PRICES=[100,200,350]
const DUPLICATE_COINS=[15,25,40]
var opponent_id=0
# Stage of the campaign being played, -1 in a free duel.
var campaign_stage=-1
var campaign_road=0
var campaign_card=''
var result_coins=0
var result_xp=0
var trophy_change=0
var chest_reward=-1
var chest_cards: Array=[]
var chest_return='rewards'
var chest_time=0.0

func victory_chest(health: int) -> int:
 return 2 if health>=25 else 1 if health>=15 else 0

func buy_chest(tier: int) -> void:
 if tier<0 or tier>=CHEST_PRICES.size() or profile.coins<CHEST_PRICES[tier]:return
 profile.coins-=CHEST_PRICES[tier]
 profile.chests[tier]+=1
 save_profile()
 notify('Baú '+CHEST_NAMES[tier]+' enviado para Recompensas.')

func open_chest(tier: int) -> void:
 if tier<0 or tier>=CHEST_NAMES.size() or profile.chests[tier]<=0:return
 var normal=[]
 var legendary=[]
 for id in cards:
  if not rules.collectible(id):continue
  if cards[id].get('legendary',false):legendary.append(id)
  else:normal.append(id)
 normal.shuffle()
 legendary.shuffle()
 chest_cards.clear()
 profile.chests[tier]-=1
 for slot in range(3):
  var pool=legendary if slot==0 and tier==2 else normal
  var choice=pool.size()-1
  if tier>0:
   for index in range(pool.size()):
    if not card_unlocked(pool[index]):
     choice=index
     break
  var id=pool.pop_at(choice)
  var duplicate=card_unlocked(id)
  var coins=DUPLICATE_COINS[tier] if duplicate else 0
  if duplicate:profile.coins+=coins
  else:profile.unlocked_cards.append(id)
  chest_cards.append({'id':id,'coins':coins})
 profile.unlocked_cards.sort()
 save_profile()
 chest_return=panel
 chest_time=0.0
 panel='chest_reveal'

const DAILY_ELEMENTS=['fire','nature','earth','wind','water']
const DAILY_ELEMENT_NAMES=['Fogo','Natureza','Terra','Vento','Água']
const DAILY_GOALS=[3,1,45]
const DAILY_COINS=[35,60,45]
const DAILY_CHESTS=[0,1,0]
var duel_elements=0

func local_mission_day() -> String:
 return Time.get_date_string_from_system()

func refresh_daily(day: String) -> bool:
 var daily: Variant=profile.get('daily')
 if daily is Dictionary and daily.get('day')==day and valid_backup_count(daily.get('element')) and daily.element<DAILY_ELEMENTS.size() and daily.get('progress') is Array and daily.progress.size()==3 and daily.get('claimed') is Array and daily.claimed.size()==3:
  return false
 profile.daily={'day':day,'element':posmod(day.hash(),DAILY_ELEMENTS.size()),'progress':[0,0,0],'claimed':[false,false,false]}
 return true

func claim_daily(index: int) -> void:
 var changed=refresh_daily(local_mission_day())
 var daily: Dictionary=profile.daily
 if index<0 or index>=DAILY_GOALS.size() or daily.claimed[index] or daily.progress[index]<DAILY_GOALS[index]:
  if changed:save_profile()
  return
 daily.claimed[index]=true
 profile.coins+=DAILY_COINS[index]
 profile.chests[DAILY_CHESTS[index]]+=1
 save_profile()
 notify('Recompensa resgatada. Baú em Recompensas.')

func daily_progress(index: int,amount: int) -> bool:
 var progress: Array=profile.daily.progress
 var next=mini(DAILY_GOALS[index],int(progress[index])+amount)
 if next==progress[index]:return false
 progress[index]=next
 return true

func record_duel_element(id: String) -> void:
 var index=DAILY_ELEMENTS.find(rules.canonical_element(cards[id].element))
 if index>=0:duel_elements|=1<<index

var backup_callback

func export_profile() -> String:
 return JSON.stringify({'format':'dungeon-tavern','version':1,'profile':profile})

func valid_backup_count(value: Variant) -> bool:
 return (value is int or value is float) and value>=0 and value<=2147483647 and value==floor(value)

func import_profile(raw: String) -> bool:
 if raw.length()>65536:return false
 var parser=JSON.new()
 if parser.parse(raw)!=OK:return false
 var backup=parser.data
 if not backup is Dictionary or backup.get('format')!='dungeon-tavern' or backup.get('version')!=1:return false
 var data: Variant=backup.get('profile')
 if not data is Dictionary:return false
 # Absent in copies made before the campaign.
 if data.has('campaign') and (not valid_backup_count(data.campaign) or data.campaign>Rules.CAMPAIGN.size()):return false
 for key in ['coins','xp','wins','losses','trophies']:
  if not valid_backup_count(data.get(key)):return false
 var unlocked: Variant=data.get('unlocked_cards')
 if not unlocked is Array or unlocked.size()>cards.size():return false
 for id in unlocked:
  if not id is String or not cards.has(id) or cards[id].get('token',false):return false
 var deck: Variant=data.get('deck')
 if not deck is Array or deck.size()>Rules.DECK_SIZE:return false
 var copies={}
 for id in deck:
  if not id is String or not unlocked.has(id):return false
  copies[id]=copies.get(id,0)+1
  if copies[id]>(1 if cards[id].get('legendary',false) else 2):return false
 var chests: Variant=data.get('chests')
 if not chests is Array or chests.size()!=3:return false
 for count in chests:
  if not valid_backup_count(count):return false
 var daily: Variant=data.get('daily')
 if not daily is Dictionary or not daily.get('day') is String:return false
 if not valid_backup_count(daily.get('element')) or daily.element>=DAILY_ELEMENTS.size():return false
 if not daily.get('progress') is Array or daily.progress.size()!=3 or not daily.get('claimed') is Array or daily.claimed.size()!=3:return false
 for i in range(3):
  if not valid_backup_count(daily.progress[i]) or daily.progress[i]>DAILY_GOALS[i] or not daily.claimed[i] is bool:return false
 data.daily.element=int(data.daily.element)
 for i in range(3):data.daily.progress[i]=int(data.daily.progress[i])
 apply_profile(data)
 save_profile()
 queue_redraw()
 return true

func receive_backup(args: Array) -> void:
 var restored=screen=='home' and panel=='settings' and args.size()==1 and import_profile(str(args[0]))
 JavaScriptBridge.get_interface('window').dungeonBackupRestored=restored

func show_backup() -> void:
 backup_callback=JavaScriptBridge.create_callback(receive_backup)
 JavaScriptBridge.get_interface('window').dungeonImportProfile=backup_callback
 JavaScriptBridge.eval("""
 (() => {
   if (document.getElementById('dungeon-backup')) return;
   const dialog=document.createElement('dialog');
   dialog.id='dungeon-backup';
   dialog.style.cssText='width:min(90vw,480px);box-sizing:border-box;max-height:85vh;overflow:auto;background:#17202b;color:#fff4db;border:1px solid #bb9453;border-radius:12px;padding:16px;font:16px system-ui;touch-action:auto;user-select:text;-webkit-user-select:text';
   dialog.innerHTML='<h2>Cópia do perfil</h2><p>Copie o texto e guarde-o fora do jogo. Para restaurar, cole uma cópia salva e toque em Restaurar.</p><textarea aria-label="Texto da cópia do perfil" rows="6" style="box-sizing:border-box;width:100%;font-size:16px;touch-action:auto"></textarea><p role="status"></p>';
   const area=dialog.querySelector('textarea');
   const status=dialog.querySelector('[role=status]');
   area.value=BACKUP_TEXT;
   function button(label, action) {
     const btn=document.createElement('button');
     btn.textContent=label;
     btn.style.cssText='min-height:44px;margin:4px;font-size:16px';
     btn.onclick=action;
     dialog.append(btn);
   }
   button('Copiar',async()=>{
     try { await navigator.clipboard.writeText(area.value);status.textContent='Texto copiado.'; }
     catch (_) { area.focus();area.select();area.setSelectionRange(0,area.value.length);status.textContent='Use Copiar no menu de seleção.'; }
   });
   button('Restaurar',()=>{
     if (!confirm('Substituir o perfil atual pela cópia colada?')) return;
     window.dungeonBackupRestored=false;
     window.dungeonImportProfile(area.value);
     status.textContent=window.dungeonBackupRestored
       ? 'Perfil restaurado.' : 'Cópia inválida. O perfil atual foi preservado.';
   });
   button('Fechar',()=>dialog.close());
   dialog.addEventListener('close',()=>dialog.remove());
   document.body.append(dialog);
   dialog.showModal();
 })();
 """.replace('BACKUP_TEXT',JSON.stringify(export_profile())))

# Outside the browser the sound and the speed belong to the device, not to the profile.
const DEVICE_FILE='user://device.cfg'
func save_device() -> void:
 if OS.has_feature('web'):return
 var device=ConfigFile.new()
 device.set_value('device','sound',sound_on)
 device.set_value('device','speed',speed)
 device.save(DEVICE_FILE)

# Phones: the back gesture walks the screens, and a call or another app pauses the duel.
func _notification(what: int) -> void:
 if what==NOTIFICATION_WM_GO_BACK_REQUEST:go_back()
 elif what==NOTIFICATION_APPLICATION_PAUSED and screen=='battle' and panel.is_empty() and rules and not rules.done:set_match_paused(true)

func go_back() -> void:
 if dialog and dialog.shown:dialog.close()
 elif panel=='credits':panel='settings'
 elif screen=='home' and panel.is_empty():get_tree().quit()
 elif screen=='collection' and panel.is_empty() and inspect_id.is_empty():activate_button('home')
 else:escape()

var cloud
var dialog
var dialog_answer=Callable()

func open_dialog(view_info: Dictionary,answer=Callable()) -> void:
 dialog_answer=answer
 drag={};press={}
 dialog.open(view_info)

# The project's own list and everything the engine asks to be shown with the game.
func license_text() -> String:
 var lines=[FileAccess.get_file_as_string('res://tavern_assets/licenses.txt'),'\n\n==== GODOT ENGINE ====\n',Engine.get_license_text(),'\n==== COMPONENTES DO GODOT ====\n']
 for part in Engine.get_copyright_info():
  lines.append('\n'+str(part.name))
  for piece in part.parts:lines.append('  (c) '+'\n  (c) '.join(piece.copyright)+'\n  Licença: '+str(piece.license))
 var texts=Engine.get_license_info()
 for title in texts:lines.append('\n---- '+str(title)+' ----\n'+str(texts[title]))
 return '\n'.join(lines)

func load_profile() -> void:
 var raw=''
 if OS.has_feature('web'):
  raw=str(JavaScriptBridge.eval("localStorage.getItem('"+STORAGE+"') || ''"))
  sound_on=str(JavaScriptBridge.eval("localStorage.getItem('dungeon_sound') || 'on'"))!='off'
  var saved=str(JavaScriptBridge.eval("localStorage.getItem('dungeon_battle_speed') || '1'")).to_float()
  if saved in [1.0,1.5,2.0]:speed=saved
 else:
  if FileAccess.file_exists('user://tavern-profile.json'):raw=FileAccess.get_file_as_string('user://tavern-profile.json')
  var device=ConfigFile.new()
  if device.load(DEVICE_FILE)==OK:
   sound_on=device.get_value('device','sound',true)==true
   var pace: Variant=device.get_value('device','speed',1.0)
   if pace in [1.0,1.5,2.0]:speed=pace
 var data=JSON.parse_string(raw) if not raw.is_empty() else null
 if not data is Dictionary and OS.has_feature('web'):
  data=JSON.parse_string(str(JavaScriptBridge.eval("localStorage.getItem('dungeon_cards_v15') || '{}'")))
 apply_profile(data)

func apply_profile(data: Variant) -> void:
 if data is Dictionary:
  var saved_level=data.get('difficulty',Rules.DEFAULT_AI_LEVEL)
  if saved_level is float or saved_level is int:difficulty=clampi(int(saved_level),0,Rules.AI_LEVELS.size()-1)
  var saved_theme=data.get('arena_theme','tavern')
  for i in range(ArenaRoom.THEMES.size()):
   if saved_theme==ArenaRoom.THEMES[i].id:arena_theme=i
  reduced_motion=data.get('reduced_motion',false)==true
  profile.reduced_motion=reduced_motion
  profile.intro_seen=data.get('intro_seen',data.get('support_hint_seen',false))==true
  profile.guard_seen=data.get('guard_seen',false)==true
  if data.get('deck',null) is Array:profile.deck=rules.migrate_deck(data.deck)
  for key in ['coins','xp','wins','losses']:profile[key]=maxi(0,int(data.get(key,0)))
 profile.difficulty=difficulty
 profile.arena_theme=ArenaRoom.THEMES[arena_theme].id
 var road: Variant=data.get('campaign',0) if data is Dictionary else 0
 profile.campaign=clampi(int(road),0,Rules.CAMPAIGN.size()) if road is int or road is float else 0

 var saved_chests: Variant=data.get('chests') if data is Dictionary else null
 profile.chests=[0,0,0]
 if saved_chests is Array and saved_chests.size()==3:
  for tier in range(3):
   var count=saved_chests[tier]
   if count is int or count is float:profile.chests[tier]=maxi(0,int(count))
 profile.trophies=maxi(0,int(data.get('trophies',0))) if data is Dictionary else 0
 var stored: Variant=data.get('unlocked_cards') if data is Dictionary else null
 profile.unlocked_cards=rules.migrate_collection(profile,stored)
 profile.daily=data.get('daily') if data is Dictionary else null
 var daily_changed=refresh_daily(local_mission_day())
 if (data is Dictionary and data.get('deck')!=profile.deck) or stored!=profile.unlocked_cards or daily_changed:save_profile()

func card_unlocked(id: String) -> bool:
 return profile.unlocked_cards.has(id)

func save_profile() -> void:
 if cloud:cloud.touched()
 profile.reduced_motion=reduced_motion
 profile.difficulty=difficulty
 profile.arena_theme=ArenaRoom.THEMES[arena_theme].id
 var raw=JSON.stringify(profile)
 if OS.has_feature('web'):JavaScriptBridge.eval("localStorage.setItem('"+STORAGE+"',"+JSON.stringify(raw)+")")
 else:
  var file=FileAccess.open('user://tavern-profile.json',FileAccess.WRITE)
  if file:file.store_string(raw)

var safe_origin=Vector2.ZERO
var safe_margin=Vector2.ZERO

func layout_board() -> void:
 if previous_viewport!=size:
  drag={};press={};hover_card=-1;selected_card=-1;selected_attacker=-1;parallax_contact=false;tilt_calibrated=false;tilt_value=Vector2.ZERO;previous_viewport=size
  queue_redraw()
  if OS.has_feature('web'):
   var raw=JavaScriptBridge.eval("JSON.stringify(['top','right','bottom','left'].map(s=>parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--safe-'+s))||0))")
   var inset=JSON.parse_string(str(raw))
   if inset is Array:
    var ratio=size.x/maxf(1,float(JavaScriptBridge.eval("document.getElementById('canvas').getBoundingClientRect().width")))
    safe_origin=Vector2(inset[3],inset[0])*ratio
    safe_margin=Vector2(inset[1],inset[2])*ratio
  elif OS.has_feature('mobile'):
   # The camera cutout and the rounded corners, in pixels of the window.
   var whole: Vector2=DisplayServer.window_get_size()
   var safe: Rect2=DisplayServer.get_display_safe_area()
   if whole.x>0 and safe.size.x>0 and safe.size.y>0:
    safe_origin=(safe.position/whole*size).max(Vector2.ZERO)
    safe_margin=((whole-safe.end)/whole*size).max(Vector2.ZERO)
 var usable=size-safe_origin-safe_margin
 portrait=usable.y>usable.x*1.05
 var height=760.0*usable.y/maxf(1,usable.x) if portrait else 800.0
 var width=760.0 if portrait else height*usable.x/maxf(1,usable.y)
 logical_size=Vector2(width,height)
 var factor=minf(usable.x/width,usable.y/height)
 board_transform=Transform2D(0,Vector2(factor,factor),0,safe_origin+(usable-logical_size*factor)/2)
 # Shake and zoom move the whole canvas, so touches keep mapping to a still board.
 if is_inside_tree():
  var camera=Transform2D.IDENTITY
  if screen=='battle' and (panel.is_empty() or view and view.falling()) and view:
   var zoom: float=view.vfx.zoom()*view.fall_zoom()
   camera=Transform2D(0,Vector2(zoom,zoom),0,(board_transform*view.fall_focus() if view.falling() else size*0.5)*(1.0-zoom)+view.camera_offset()*factor)
  get_viewport().canvas_transform=camera
 art_layer.position=board_transform.origin;art_layer.scale=Vector2(factor,factor)
 overlay.position=board_transform.origin;overlay.scale=Vector2(factor,factor)

var energy_elapsed=0.0
var rival_elapsed=0.0
var rival_energy=0.0

func advance_battle(delta: float) -> void:
 if screen!='battle' or rules.done or not panel.is_empty() or not inspect_id.is_empty():return
 var player=rules.players[0]
 var charging: bool=player.mana<player.max_mana
 if charging:
  energy_elapsed+=delta
  var pace: float=rules.energy_seconds()
  var earned=floori(energy_elapsed/pace)
  player.mana=mini(player.max_mana,player.mana+earned)
  energy_elapsed=fmod(energy_elapsed,pace)
 if player.mana>=player.max_mana:
  energy_elapsed=0.0
  if charging:audio_engine.play('shimmer',-6.0)
 var player_ready=rules.advance_cooldowns(delta)
 if player_ready and not reduced_motion:
  audio_engine.play('ready',-8.0,1.0,{'event':'cooldown_ready'})
 var rival=rules.players[1]
 rival_energy+=delta
 rival.mana=mini(10,rival.mana+floori(rival_energy/rules.energy_seconds()))
 rival_energy=fmod(rival_energy,rules.energy_seconds())
 # A hero that is awakening does not act.
 # It also waits, for a moment, until the player's action has been seen.
 if stage_taken() and rival_wait<RIVAL_PATIENCE and rival_interval()-rival_elapsed>PERFECT_SECONDS+0.05:rival_wait+=delta
 elif awakening.get('side',-1)!=1:rival_elapsed+=delta
 advance_actions(delta)
 if rules.done:return
 guard_left=maxf(0,guard_left-delta)
 advance_awakening(delta)
 advance_phase(delta)
 if rules.done:return
 release_queued(delta)
 release_attacks(delta)
 advance_rival()

# One thing at a time: the blow of the player lands before the rival goes on. The limit
# keeps a long chain of orders from holding the rival back.
const RIVAL_PATIENCE=0.8
const AFTERMATH=0.22
var rival_wait=0.0

func stage_taken() -> bool:
 return active_actions.any(func(a):return a.side==0 and a.age<a.impact+AFTERMATH)

# The orders of the player leave in a quick row, each one after the contact of the last.
const ORDER_GAP=0.10
var in_turns=true

func order_waits() -> bool:
 return in_turns and active_actions.any(func(a):return a.side==0 and a.age<a.impact+ORDER_GAP)

# The rival shows its attack before it happens. Removing, freezing or stunning the
# attacker in that time avoids the blow; the cadence of the rival stays the same.
# With the flight of the blow there are 1.74 s to see it, decide and touch.
const INTENT_SECONDS=1.4
# A creature that recovers late still gives this much notice.
const MIN_INTENT_SECONDS=0.9
# Until the first defence, the rival waits longer while the player reads the hint.
const LESSON_SECONDS=1.4
const LESSONS=3
var lessons=0
var rival_intent={}

func announce(plan: Dictionary) -> void:
 rival_intent=plan
 rival_elapsed=minf(rival_elapsed,rival_interval()-MIN_INTENT_SECONDS)
 if not profile.guard_seen and guard_left<=0 and not tutorial_visible and lessons<LESSONS:
  lessons+=1
  rival_elapsed-=LESSON_SECONDS
  notify('Ataque! Toque no escudo para tirar 2 do golpe.')
  toast_time=INTENT_SECONDS+LESSON_SECONDS
 plan.total=rival_interval()-rival_elapsed+ATTACK_IMPACT
 audio_engine.play('grab',-9.0,0.72,{'event':'rival_intent'})

# Who awakens, and how long until it happens. The room announces it first.
const AWAKEN_SECONDS=1.6
var awakening={}

func advance_awakening(delta: float) -> void:
 if awakening.is_empty():
  # A hero awakens on a quiet table.
  if active_actions.any(func(a):return not a.resolved):return
  for side in [1,0]:
   if not rules.awakening_due(side):continue
   awakening={'side':side,'left':AWAKEN_SECONDS,'power':rules.awakening(side)}
   if side==1:drop_intent()
   view.herald_awakening(awakening)
   audio_engine.play('legendary',-2.0,0.90 if side==1 else 1.08,{'event':'awaken'})
   vibrate([30,40,30])
   return
  return
 awakening.left-=delta
 if awakening.left>0:return
 var power: Dictionary=awakening.power
 var side: int=awakening.side
 awakening={}
 if side==1:rival_elapsed=0.0
 var at=view.target_center({'side':side,'hero':true})
 happen(rules.awaken.bind(side),{'kind':'awaken','id':power.key,'side':side,'element':power.element,'fx':power.fx,'origin':at,'destination':at})

# A change of the board that no card or creature caused.
func happen(rule: Callable,action: Dictionary) -> void:
 var before=rules.players.duplicate(true)
 var result: Dictionary=rule.call()
 if not result.ok:return
 view.happened(action)
 view.ingest(result.events,before,action)
 play_events(result.events,action.element,before,action)
 check_result()

func advance_phase(delta: float) -> void:
 # The storm does not strike over an awakening.
 if not awakening.is_empty():return
 match rules.advance_clock(delta):
  'surge':
   view.phase_changed(1)
   audio_engine.play('energy_full',0.0,1.0,{'event':'surge'})
  'storm':
   view.phase_changed(2)
   audio_engine.play('hit_lightning',0.0,0.75,{'event':'storm'})
  'strike':
   happen(rules.storm_strike,{'kind':'storm','id':'storm','side':-1,'element':'wind','fx':'storm','origin':view.layout.board_zone.get_center(),'destination':view.layout.board_zone.get_center()})

# ------------------------------------------------------------------ defence
# One rule: a touch on the shield takes 2 from the blow of the rival, always for free. Then
# the defence recharges. The exact instant is only celebrated, it gives nothing more.
const PERFECT_SECONDS=0.10
var guard_left=0.0
var duel_guards=0
var duel_perfect=0
var duel_best=0

# Every blow of the rival on its way, the nearest first.
func incoming_blows() -> Array:
 var blows: Array=active_actions.filter(func(a):return a.kind=='attack' and a.side==1 and not a.resolved)
 blows.sort_custom(func(a,b):return blow_left(a)<blow_left(b))
 if not rival_intent.is_empty():blows.append(rival_intent)
 return blows

# The blow of the rival that is coming to this target: the announced plan or the action.
func incoming_blow(target: Dictionary) -> Dictionary:
 if target.is_empty() or int(target.side)!=0:return {}
 for blow in incoming_blows():
  if same_target(blow.target,target):return blow
 return {}

func same_target(a: Dictionary,b: Dictionary) -> bool:
 return a.get('side')==b.get('side') and a.get('hero',false)==b.get('hero',false) and int(a.get('uid',-1))==int(b.get('uid',-1))

# Seconds until the contact.
func blow_left(blow: Dictionary) -> float:
 return maxf(0.0,blow.impact-blow.age if blow.has('age') else rival_interval()-rival_elapsed+ATTACK_IMPACT)

func perfect_moment(blow: Dictionary) -> bool:
 return blow.has('age') or rival_interval()-rival_elapsed<=PERFECT_SECONDS

func can_guard(blow: Dictionary) -> bool:
 return guard_left<=0 and not blow.is_empty() and not blow.has('guard') and not rules.done

# Returns whether the touch raised the defence.
func try_guard(target: Dictionary) -> bool:
 var blow=incoming_blow(target)
 if not can_guard(blow):return false
 var perfect=perfect_moment(blow)
 blow.guard=Rules.GUARD_AMOUNT
 blow.perfect=perfect
 guard_left=Rules.GUARD_SECONDS
 duel_guards+=1
 if perfect:duel_perfect+=1
 view.raise_guard(blow,perfect)
 audio_engine.play('armor_up',-2.0,1.25 if perfect else 1.0,{'event':'guard'})
 vibrate(18)
 if not profile.guard_seen:
  profile.guard_seen=true
  toast_time=0
  save_profile()
 return true

# The fixed button and the space bar: the nearest blow.
func guard_nearest() -> bool:
 for blow in incoming_blows():
  if try_guard(blow.target):return true
 return false

func press_guard_button() -> void:
 if guard_nearest():return
 var blows=incoming_blows()
 # A second tap on a blow that is already defended says nothing.
 if blows.any(func(blow):return blow.has('guard')):return
 if guard_left>0:
  view.guard.deny()
  notify('Defesa recarregando: %d s.'%ceili(guard_left))
 elif blows.is_empty():notify('Defesa pronta. Quando o rival atacar, toque aqui ou no escudo.')

# The threatened target under this point. Around it there is a margin for the finger, but
# never over another creature or over the hand.
func threatened_at(point: Vector2) -> Dictionary:
 # In landscape the shield of the heart hangs over the top of the hand.
 for blow in incoming_blows():
  if blow.target.get('hero',false) and can_guard(blow) and view.guard.shield_rect(blow.target).has_point(point):return blow.target
 if hand_at(point)>=0:return {}
 var exact=target_at(point)
 if exact.has('uid'):return exact if can_guard(incoming_blow(exact)) else {}
 for blow in incoming_blows():
  if can_guard(blow) and view.guard.touch_area(blow.target).has_point(point):return blow.target
 return {}

# The defence goes back when the blow will not come or when the touch was an attack order.
func return_guard(blow: Dictionary) -> void:
 if not blow.has('guard'):return
 guard_left=0.0
 duel_guards-=1
 if blow.perfect:duel_perfect-=1
 blow.erase('guard')
 blow.erase('perfect')
 view.guard.lower(blow.target)

# A plan that will not happen gives back its defence.
func drop_intent() -> void:
 return_guard(rival_intent)
 rival_intent={}

func advance_rival() -> void:
 if rules.done or awakening.get('side',-1)==1:return
 if not rival_intent.is_empty():
  var plan: Dictionary=rival_intent
  if not rules.can_attack(1,plan.uid,plan.target).ok:
   var stopped=not rules.attack_readiness(1,plan.uid).ok
   drop_intent()
   if stopped:
    # Another plan has to be announced from the beginning.
    rival_elapsed=minf(rival_elapsed,rival_interval()-INTENT_SECONDS)
    view.avoided(plan)
    audio_engine.play('armor_up',-5.0)
    return
 elif rival_elapsed>=rival_interval()-INTENT_SECONDS and rival_elapsed<rival_interval():
  var plan=rules.ai_attack(target_locked)
  if not plan.is_empty():
   announce(plan)
 if rival_elapsed<rival_interval():return
 if not rival_intent.is_empty():
  # A target in the middle of its own blow is awaited for a moment.
  if target_locked(rival_intent.target) and rival_elapsed<rival_interval()+1.0:return
  var plan=rival_intent
  if attack_target_check(1,plan.uid,plan.target).ok:
   rival_intent={}
   rival_elapsed=0
   rival_wait=0.0
   request_attack(plan.uid,plan.target,1)
   for key in ['guard','perfect']:
    if plan.has(key):active_actions.back()[key]=plan[key]
   return
  drop_intent()
 rival_elapsed=0
 rival_wait=0.0
 rival_action()

# A card dropped while another one is flying, or during the short global delay, is kept
# and played as soon as it is legal.
const QUEUE_SECONDS=2.0
var queued={}
# Attack orders against a target that is still being hit wait here, one per creature.
var queued_attacks: Array[Dictionary]=[]

func card_pending(side: int) -> bool:
 return active_actions.any(func(a):return a.side==side and a.kind=='card' and not a.resolved)

# Energy already promised to actions that have not reached their impact.
func reserved_energy(side: int) -> int:
 var total=0
 for action in active_actions:
  if action.side!=side or action.resolved:continue
  if action.kind=='card':total+=rules.card_cost(side,action.id)
  elif action.kind=='power':total+=Rules.SOLAR_COST if action.id=='solar' else 2
 return total

func release_attacks(delta: float) -> void:
 # Waiting for its turn does not wear an order out.
 if order_waits():delta=0.0
 for i in range(queued_attacks.size()-1,-1,-1):
  var order=queued_attacks[i]
  order.left-=delta
  if order.left<=0 or not rules.can_aim(0,order.uid,order.target).ok:queued_attacks.remove_at(i)
 for order in queued_attacks.duplicate():
  if order_waits():return
  if attack_target_check(0,order.uid,order.target).ok:
   queued_attacks.erase(order)
   request_attack(order.uid,order.target)

func release_queued(delta: float) -> void:
 if queued.is_empty():return
 if card_pending(0) or order_waits():return
 queued.left-=delta
 var hand: Array=rules.players[0].hand
 if queued.left<=0 or queued.index>=hand.size() or hand[queued.index]!=queued.id:
  queued={}
  return
 if rules.players[0].play_delay>0 or target_locked(queued.target) or rules.card_cost(0,queued.id)>rules.players[0].mana-reserved_energy(0):return
 var next=queued
 queued={}
 if not next.target.is_empty() and not rules.target_exists(next.target):
  notify('O alvo saiu do campo.')
  return
 request_play(next.index,next.target,next.position,next.origin)

# Second tap on a selected card: play it when there is only one sensible place.
func quick_play(index: int) -> void:
 var card: Dictionary=cards[rules.players[0].hand[index]]
 if card.kind=='minion':
  request_play(index,{},rules.players[0].board.size())
  return
 var rule: String=card.get('target','none')
 if rule=='none':
  request_play(index)
  return
 var options=[]
 for side in range(2):
  for unit in rules.players[side].board:options.append({'side':side,'uid':unit.uid})
  options.append({'side':side,'hero':true})
 options=options.filter(func(target):return rules.can_play(0,index,target).ok)
 if options.size()==1:request_play(index,options[0])
 elif options.is_empty():
  var check=rules.can_play(0,index,{'side':1,'hero':true})
  notify(check.reason if not check.ok else 'Nenhum alvo disponível.')
 else:notify('Toque em um alvo destacado.')

# Forgiving release: the closest legal target within a finger's width counts.
func assisted_target(point: Vector2,accepts: Callable) -> Dictionary:
 var exact=target_at(point)
 if not exact.is_empty():return exact
 var best={}
 var distance=95.0
 var options=[{'side':0,'hero':true},{'side':1,'hero':true}]
 for uid in view.unit_views:options.append({'side':view.unit_views[uid].side,'uid':uid})
 for target in options:
  var gap=point.distance_to(view.target_center(target))
  if gap<distance and accepts.call(target):
   best=target
   distance=gap
 return best

func rival_interval() -> float:
 return Rules.AI_LEVELS[rules.ai_level].interval

func _process(delta: float) -> void:
 if not view:return
 if perf:perf.tick()
 if panel=='chest_reveal':chest_time+=delta*speed
 var rules_delta=0.0
 hold_scene(panel=='pause' or (screen=='battle' and panel.is_empty() and not inspect_id.is_empty()))
 if not scene_held:
  clock+=delta;toast_time=maxf(0,toast_time-delta)
  emote_time=maxf(0,emote_time-delta)
  rules_delta=delta
  view.tick(view.battle_delta(delta))
  audio_engine.update(delta)
 layout_board()
 if qa_load_preview:advance_load_preview(rules_delta)
 elif qa_spell_preview:advance_spell_preview(rules_delta)
 else:advance_battle(rules_delta)
 if selected_attacker>=0 and (not panel.is_empty() or not player_attack_readiness(selected_attacker).ok):
  selected_attacker=-1
 if drag.get('kind','')=='unit' and not player_attack_readiness(drag.uid).ok:
  drag={};press={}
 if not press.is_empty() and drag.is_empty() and clock-float(press.time)>0.6 and not press.get('guarded',false) and press.kind in ['card','unit','collection']:
  inspect_id=press.id;press={};selected_card=-1;selected_attacker=-1
 view.prepare();overlay.queue_redraw()
 if backdrop_screen!=screen:
  backdrop_screen=screen
  queue_redraw()
 if qa_enabled:
  var now=Time.get_ticks_usec()
  if qa_sample_start==0:qa_sample_start=now
  qa_frames+=1
  var elapsed=now-qa_sample_start
  if elapsed>=500000:
   var ms=elapsed/1000.0/qa_frames
   qa_frame_label='%.0f FPS · %.1f ms' % [1000.0/ms,ms]
   qa_sample_start=now
   qa_frames=0
  var hand=[]
  for item in view.hand_views:hand.append({'index':item.index,'id':item.id,'rect':rect_json(item.rect),'angle':item.angle})
  var units=[]
  for uid in view.unit_views:
   var item=view.unit_views[uid];units.append({'uid':uid,'side':item.side,'rect':rect_json(item.rect),'unit':item.unit})
  var buttons=[]
  for item in view.buttons:buttons.append({'id':item.id,'rect':rect_json(item.rect),'enabled':item.enabled})
  var latest={} if active_actions.is_empty() else active_actions.back()
  var snap={'environment':{'theme':profile.arena_theme,'portrait':portrait,'offset':[view.room.offset.x,view.room.offset.y],'light':[view.room.room_light.r,view.room.room_light.g,view.room.room_light.b]},'difficulty':difficulty,'nextCard':rules.next_card(0) if screen=='battle' else '','emote':emote_text if emote_time>0 else '','tutorial':tutorial_visible,'screen':screen,'panel':panel,'busy':not active_actions.is_empty(),'actions':active_actions,'drag':drag,'preview':view.drag_preview(),'selected':selected_card,'attackTargets':view.manual_attack_targets(),'logical':{'x':logical_size.x,'y':logical_size.y},'transform':{'scale':board_transform.x.x,'x':board_transform.origin.x,'y':board_transform.origin.y},'players':rules.players,'active':rules.active,'turn':rules.turn,'done':rules.done,'outcome':rules.outcome,'handViews':hand,'unitViews':units,'heroes':[rect_json(view.layout.player_hero),rect_json(view.layout.enemy_hero)],'drop':rect_json(view.layout.player_drop),'buttons':buttons,'profile':profile,'sound':sound_on,'speed':speed,'musicPlaying':audio_engine.music.playing and not audio_engine.music.stream_paused,'animation':latest,'animationTime':latest.get('age',0),'effectHistory':view.effect_history,'deathProfiles':view.ghosts.map(func(g):return {'id':g.id,'element':g.element}),'scenery':view.scenery.map(func(effect):return {'element':effect.element,'age':effect.age}),'modalRect':rect_json(view.panel_rect()),'overlayZ':overlay.z_index,'audioHistory':audio_engine.history,'toast':toast_text if toast_time>0 else '','collection':view.collection_views.map(func(item):return {'id':item.id,'rect':rect_json(item.rect),'action':rect_json(item.action),'count':item.count}),'inspect':inspect_id,'stage':{'marks':view.stage.marks.map(func(m):return m.kind),'air':view.stage.air.visible,'history':view.stage.history},'reveal':view.reveal.get('id',''),'rivalIntent':rival_intent,'awakening':awakening,'phase':rules.phase(),'elapsed':rules.elapsed,'guards':[duel_guards,duel_perfect,guard_left],'queuedAttacks':queued_attacks}
  JavaScriptBridge.eval('window.__dungeonState='+JSON.stringify(snap))

# Isolated benchmark. Uses the normal cast and death pipelines without the QA JSON snapshot.
func advance_load_preview(delta: float) -> void:
 qa_load_elapsed += delta
 if qa_load_elapsed >= 2.4:
  qa_load_elapsed = 0.0
  active_actions.clear()
  screen = 'battle'
  panel = ''
  rules.start(Rules.DEFAULT_DECK, rules.rival_deck(), 69, true)
  view.reset_effects()
  for side in range(2):
   for id in ['stoneguard','wolf','dragon','treant','beetle']:
    var unit = rules.spawn(side,id)
    unit.health = 1 if id == 'wolf' else 12
    unit.max_health = maxi(unit.health, unit.max_health)
   rules.players[side].mana = 10
  rules.players[0].hand = ['meteor']
  rules.players[1].hand = ['blizzard']
  view.prepare()
  request_play(0)
  request_play(0,{},-1,Vector2.ZERO,1)
  return
 var was_pending = active_actions.size() == 2 and not active_actions[0].resolved
 advance_actions(delta)
 if was_pending and view.ghosts.size() >= 2:
  qa_load_cycles += 1
  if OS.has_feature('web'):
   JavaScriptBridge.get_interface('window').dungeonLoadCycles = qa_load_cycles

func advance_spell_preview(delta: float) -> void:
 if not active_actions.is_empty():
  advance_actions(delta)
  return
 qa_spell_delay-=delta
 if qa_spell_delay>0:return
 screen='battle'
 panel=''
 rules.start(Rules.DEFAULT_DECK,rules.rival_deck(),69,true)
 var ally=rules.spawn(0,'stoneguard')
 var enemy=rules.spawn(1,'stoneguard')
 rules.spawn(1,'wolf')
 var id: String=QA_SPELLS[qa_spell_index]
 rules.players[0].hand=[id]
 rules.players[0].mana=10
 rules.players[0].health=20
 view.reset_effects()
 view.prepare()
 var target={}
 match cards[id].get('target','none'):
  'friendly':target={'side':0,'hero':true}
  'friendly_minion':target={'side':0,'uid':ally.uid}
  'enemy','enemy_minion':target={'side':1,'uid':enemy.uid}
 request_play(0,target)
 notify(cards[id].name)
 qa_spell_index=(qa_spell_index+1)%QA_SPELLS.size()
 qa_spell_delay=0.75

func rect_json(rect: Rect2) -> Dictionary:
 return {'x':rect.position.x,'y':rect.position.y,'w':rect.size.x,'h':rect.size.y}

func _draw() -> void:
 draw_rect(Rect2(Vector2.ZERO,size),Color('17121b'))
 if not view:return
 if screen=='home':view.paint_home_background(self)
 elif screen=='collection':view.paint_collection_background(self)
 elif view.room.back.texture and (safe_origin!=Vector2.ZERO or safe_margin!=Vector2.ZERO):
  draw_texture_rect(view.room.back.texture,Rect2(Vector2.ZERO,size),false,view.room.THEMES[arena_theme].hall)

func notify(message: String) -> void:
 toast_text=message;toast_time=2.1

func collectible_ids() -> Array:
 var ids=cards.keys().filter(func(id):return rules.collectible(id) and (collection_filter==0 or cards[id].kind==['','minion','spell'][collection_filter]))
 ids.sort_custom(func(a,b):return int(cards[a].cost)<int(cards[b].cost) if cards[a].cost!=cards[b].cost else cards[a].name<cards[b].name)
 return ids

func hand_at(point: Vector2) -> int:
 # The resting place wins, so an enlarged card never steals the touch of its neighbours.
 for i in range(view.hand_views.size()-1,-1,-1):
  if view.hand_views[i].base_rect.has_point(point):return i
 for i in range(view.hand_views.size()-1,-1,-1):
  if i==hover_card and i!=selected_card:continue
  var hand=view.hand_views[i]
  var local=(point-hand.rect.get_center()).rotated(-hand.angle)
  if Rect2(-hand.rect.size/2,hand.rect.size).has_point(local):return i
 return -1

func target_at(point: Vector2) -> Dictionary:
 for uid in view.unit_views:
  var item=view.unit_views[uid]
  if item.rect.grow(9).has_point(point):return {'side':item.side,'uid':uid}
 for hero in view.hero_views:
  if hero.rect.grow(8).has_point(point):return {'side':hero.side,'hero':true}
 if not view.hero_views.is_empty() and view.on_rival_table(point):return {'side':1,'hero':true}
 return {}

func _input(event: InputEvent) -> void:
 if not view:return
 if dialog and dialog.shown:
  if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:dialog.close()
  return
 if event is InputEventScreenTouch:
  if event.index!=0:
   # A second finger can defend while the first one drags.
   if event.pressed and screen=='battle' and panel.is_empty() and inspect_id.is_empty() and not rules.done:
    var point: Vector2=board_transform.affine_inverse()*event.position
    if view.guard.button_rect().grow(10).has_point(point):press_guard_button()
    else:try_guard(threatened_at(point))
    get_viewport().set_input_as_handled()
   return
  pointer=board_transform.affine_inverse()*event.position
  if event.canceled:
   drag={};press={};selected_attacker=-1;parallax_contact=false
  elif event.pressed:pointer_down()
  else:pointer_up()
  get_viewport().set_input_as_handled()
 elif event is InputEventScreenDrag:
  if event.index==0:pointer=board_transform.affine_inverse()*event.position;pointer_move();get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.device!=-1:
  pointer=board_transform.affine_inverse()*event.position
  if event.button_index==MOUSE_BUTTON_LEFT:
   if event.pressed:pointer_down()
   else:pointer_up()
   get_viewport().set_input_as_handled()
  elif event.button_index==MOUSE_BUTTON_RIGHT and event.pressed and panel.is_empty():
   if screen=='collection':
    for item in view.collection_views:
     if item.rect.has_point(pointer):
      if card_unlocked(item.id):inspect_id=item.id
      return
   var index=hand_at(pointer)
   if index>=0:inspect_id=rules.players[0].hand[index]
   else:
    var target=target_at(pointer)
    if target.has('uid'):inspect_id=rules.find_unit(target.side,target.uid).id
 elif event is InputEventMouseMotion and event.device!=-1:
  pointer=board_transform.affine_inverse()*event.position;pointer_move()
 elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_SPACE and screen=='battle' and panel.is_empty() and inspect_id.is_empty():
  # The keyboard defends whatever is about to be hit, the nearest blow first.
  guard_nearest()
  get_viewport().set_input_as_handled()
 elif event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
  escape()
  get_viewport().set_input_as_handled()

func escape() -> void:
 if panel=='result':activate_button('home')
 elif panel=='chest_reveal':activate_button('close_chest')
 elif panel=='rewards':activate_button('close')
 elif panel=='pause':set_match_paused(false)
 elif screen=='battle' and panel.is_empty() and inspect_id.is_empty():set_match_paused(true)
 else:drag={};press={};selected_card=-1;selected_attacker=-1;inspect_id='';panel=''

func pointer_down() -> void:
 if qa_load_preview:return
 # A touch opens the table at once.
 view.versus.clear()
 parallax_contact=true
 if not inspect_id.is_empty():inspect_id='';press={};return
 for i in range(view.buttons.size()-1,-1,-1):
  var item=view.buttons[i]
  if not panel.is_empty() and item.id not in PANEL_BUTTONS[panel]:continue
  if item.id=='guard':
   # The defence answers to the touch, not to the release.
   if item.rect.grow(10).has_point(pointer):
    press_guard_button()
    return
   continue
  if item.rect.has_point(pointer):
   if item.enabled:
    if item.id=='power' and screen=='battle':press={'kind':'power','origin':item.rect.get_center(),'time':clock}
    else:press={'kind':'button','id':item.id,'time':clock}
   return
 if not panel.is_empty():return
 if screen=='collection':
  for item in view.collection_views:
   if not card_unlocked(item.id):
    if item.rect.has_point(pointer) or item.action.has_point(pointer):
     # Players can read what they are still to win.
     inspect_id=item.id
     notify('Carta bloqueada. Encontre-a em baús.')
     return
    continue
   if item.action.has_point(pointer):
    press={'kind':'collection_remove' if item.count>0 else 'collection_add','id':item.id,'time':clock}
    return
   if item.rect.has_point(pointer):press={'kind':'collection','id':item.id,'time':clock};return
  return
 if screen!='battle' or rules.done:return
 # A threatened target defends at once, unless the selected card can be cast on it.
 var threatened=threatened_at(pointer)
 var casting: bool=selected_card>=0 and cards[rules.players[0].hand[selected_card]].get('target','none')!='none' and rules.can_play(0,selected_card,threatened).ok
 if not threatened.is_empty() and not casting and try_guard(threatened):
  # A creature keeps its drag: leaving the card turns the touch into an attack order.
  if threatened.has('uid'):press={'kind':'unit','uid':int(threatened.uid),'id':rules.find_unit(0,int(threatened.uid)).id,'origin':view.target_center(threatened),'time':clock,'guarded':true}
  return
 var index=hand_at(pointer)
 if index>=0:
  if card_locked(0,index):notify('Carta em ação.');return
  if queued.get('index',-1)==index:queued={}
  audio_engine.play('lift',-3.0,randf_range(0.95,1.06))
  press={'kind':'card','index':index,'id':rules.players[0].hand[index],'origin':pointer,'time':clock};return
 var target=target_at(pointer)
 if selected_card<0 and selected_attacker<0 and target.get('hero',false) and not incoming_blow(target).is_empty():
  press_guard_button()
  return
 if selected_card>=0:
  var selected=selected_card;selected_card=-1
  if cards[rules.players[0].hand[selected]].kind=='minion' and view.layout.player_drop.has_point(pointer):request_play(selected,{},drop_position(pointer))
  else:request_play(selected,target)
  return
 if selected_attacker>=0:
  if target.is_empty() or (target.side==0 and target.get('uid',-1)==selected_attacker):
   selected_attacker=-1
   toast_time=0
   return
  if target.side==1 or not target.has('uid'):
   request_attack(selected_attacker,target)
   return
 if target.has('uid'):
  var unit=rules.find_unit(target.side,target.uid)
  if int(target.side)==0:
   if not unit:return
   press={'kind':'unit','uid':unit.uid,'id':unit.id,'origin':view.target_center(target),'time':clock}
  elif unit:inspect_id=unit.id
 elif target.is_empty() or (int(target.side)==1 and not view.layout.enemy_hero.has_point(pointer)):view.stage.poke(pointer)

# Whether the finger is still on the creature it has just defended.
func on_guarded(held: Dictionary) -> bool:
 return held.get('guarded',false) and view.bounds_of({'side':0,'uid':int(held.uid)}).grow(14).has_point(pointer)

func pointer_move() -> void:
 if press.get('guarded',false):
  # A shaky tap is still a defence. Only leaving the card with a creature that can attack
  # is an order: it returns the shield, if the blow has not come yet.
  if on_guarded(press) or not player_attack_readiness(int(press.uid)).ok:return
  return_guard(incoming_blow({'side':0,'uid':int(press.uid)}))
  press.guarded=false
 hover_card=hand_at(pointer) if screen=='battle' and press.is_empty() else -1
 if press.is_empty() or not drag.is_empty():return
 if press.kind in ['card','unit','power'] and pointer.distance_to(press.origin)>10:
  if press.kind=='unit':
   var ready=player_attack_readiness(press.uid)
   if not ready.ok:notify(ready.reason);press={};return
   tutorial_visible=false
  drag=press.duplicate(true)
  if drag.kind!='card':audio_engine.play('grab',-3.0,randf_range(0.95,1.05))
  selected_card=-1;selected_attacker=-1

func pointer_up() -> void:
 parallax_contact=false
 var held=press.duplicate(true);press={}
 if not drag.is_empty():
  var released=drag.duplicate(true);drag={}
  if released.kind=='card':
   var held_hand: Array=rules.players[0].hand
   if int(released.index)>=held_hand.size() or held_hand[int(released.index)]!=released.id:return
   if cards[released.id].kind=='minion':
    if view.layout.player_drop.has_point(pointer):request_play(int(released.index),{},drop_position(pointer),released.origin)
    else:notify('Solte a criatura no seu lado do tabuleiro.')
   else:
    var targeted: bool=cards[released.id].get('target','none')!='none'
    var target=assisted_target(pointer,func(t):return rules.can_play(0,int(released.index),t).ok) if targeted and view.layout.board_zone.has_point(pointer) else target_at(pointer)
    if cards[released.id].get('target','none')=='none' and not view.layout.board_zone.has_point(pointer) and target.is_empty():notify('Solte o feitiço sobre o tabuleiro.')
    else:request_play(int(released.index),target,-1,released.origin)
  elif released.kind=='unit':request_attack(int(released.uid),assisted_target(pointer,func(t):return rules.can_aim(0,int(released.uid),t).ok))
  elif released.kind=='power':request_power(assisted_target(pointer,func(t):return rules.can_power(0,t).ok))
  return
 if held.is_empty() or held.get('guarded',false):return
 match held.kind:
  'button':activate_button(held.id)
  'collection','collection_add':cycle_card(held.id)
  'collection_remove':
   if held.id in profile.deck:profile.deck.erase(held.id);save_profile()
  'card':
   selected_attacker=-1
   if selected_card==int(held.index):quick_play(selected_card)
   else:
    selected_card=int(held.index)
    notify('Toque de novo para jogar, ou arraste até o alvo.')
  'unit':
   var ready=player_attack_readiness(held.uid)
   tutorial_visible=false
   if ready.ok:
    selected_attacker=int(held.uid)
    audio_engine.play('grab',-3.0,randf_range(0.95,1.05))
    notify('Toque em um alvo destacado.')
   else:
    selected_attacker=-1
    notify(ready.reason)
  'power':notify('Arraste o poder até um inimigo. Custa 2 de energia.')

func drop_position(point: Vector2) -> int:
 var board: Array=rules.players[0].board
 for i in range(board.size()):
  if point.x<view.unit_views[int(board[i].uid)].rect.get_center().x:return i
 return board.size()

# Reading a card stops the rules, so the effects stop with them and resume in step.
var scene_held=false

func hold_scene(held: bool) -> void:
 if held==scene_held:return
 scene_held=held
 art_layer.process_mode=Node.PROCESS_MODE_DISABLED if held else Node.PROCESS_MODE_INHERIT
 view.set_match_paused(held)

func set_match_paused(paused: bool) -> void:
 if screen!='battle' or rules.done:return
 if (paused and not panel.is_empty()) or (not paused and panel!='pause'):return
 panel='pause' if paused else ''
 surrender_armed=false
 drag={};press={};hover_card=-1;selected_card=-1;selected_attacker=-1;inspect_id=''
 emotes_open=false
 hold_scene(paused)
 audio_engine.set_match_paused(paused)

# Two taps, so that a slip of the finger does not cost the match.
var surrender_armed=false

func surrender() -> void:
 if not surrender_armed:
  surrender_armed=true
  return
 set_match_paused(false)
 rules.surrender()
 check_result()

func activate_button(id: String) -> void:
 if not panel.is_empty() and id not in PANEL_BUTTONS[panel]:return
 if id.begins_with('emote_'):
  var choice=id.trim_prefix('emote_')
  if not choice.is_valid_int():return
  var index=choice.to_int()
  if screen=='battle' and emotes_open and index>=0 and index<EMOTES.size():
   emote_text=EMOTES[index]
   emote_time=2.0
   emotes_open=false
  return
 if panel=='missions' and id.begins_with('claim_'):
  claim_daily(int(id.get_slice('_',1)))
  return
 if panel=='shop' and id.begins_with('buy_'):
  buy_chest(int(id.get_slice('_',1)))
  return
 if panel=='rewards' and id.begins_with('open_'):
  open_chest(int(id.get_slice('_',1)))
  return
 if panel=='campaign' and id.begins_with('stage_'):
  var stage=int(id.get_slice('_',1))
  if stage<=profile.campaign:start_match(stage)
  return
 match id:
  'pause':set_match_paused(true)
  'campaign':
   if screen=='home':
    campaign_road=mini(int(profile.campaign)/4,Rules.CAMPAIGN_ROADS.size()-1)
    panel='campaign'
  'road_previous':campaign_road=maxi(0,campaign_road-1)
  'road_next':campaign_road=mini(Rules.CAMPAIGN_ROADS.size()-1,campaign_road+1)
  'resume':set_match_paused(false)
  'surrender':surrender()
  'emotes':
   if screen=='battle' and not rules.done:emotes_open=not emotes_open
  'difficulty':
   if screen=='home':
    difficulty=(difficulty+1)%Rules.AI_LEVELS.size()
    save_profile()
  'help':tutorial_visible=not tutorial_visible
  'exchange':
   if screen!='battle' or not panel.is_empty():return
   if card_locked(0,selected_card):notify('Carta em ação.');return
   if rules.players[0].mana-reserved_energy(0)<1:notify('Trocar custa 1 de energia.');return
   var result=rules.exchange_card(0,selected_card)
   if not result.ok:notify(result.reason);return
   tutorial_visible=false
   selected_card=-1;hover_card=-1
   audio_engine.play('lift',-5.0,0.9)
   notify('Nova carta: '+str(cards[result.id].name))
  'solar':request_solar()
  'combo':notify('Combo: jogue 2 cartas seguidas do mesmo elemento.')
  'clock':notify(['Aos 1:30 a energia acelera. Aos 3:00 começa a tempestade.','Energia mais rápida. Aos 3:00 raios atingem as duas mesas.','Raios cada vez mais fortes atingem as duas mesas.'][rules.phase()])
  'start':start_match()
  'collection':screen='collection';panel='';collection_page=0;selected_card=-1
  'home':
   panel='campaign' if campaign_stage>=0 else ''
   if campaign_stage>=0:campaign_road=mini(int(profile.campaign)/4,Rules.CAMPAIGN_ROADS.size()-1) if rules.outcome=='win' else campaign_stage/4
   campaign_stage=-1
   if not campaign_card.is_empty():
    # The card won on the road is shown before the map.
    chest_cards=[{'id':campaign_card,'coins':0}];chest_time=0.0;chest_return=panel;panel='chest_reveal';campaign_card=''
   screen='home';inspect_id='';match_serial+=1;active_actions.clear();audio_engine.stop_music()
  'opponent_tip':notify(rules.OPPONENTS[opponent_id].tip)
  'backup':
   if screen=='home' and OS.has_feature('web'):show_backup()
  'cloud':
   if screen=='home' and cloud.available():open_dialog(cloud.first_screen(),cloud.act)
  'licenses':open_dialog({'title':'Licenças','long':license_text(),'buttons':[['close','Fechar']]})
  'settings':panel='settings'
  'rewards','missions','shop':
   if screen=='home':
    if id=='missions' and refresh_daily(local_mission_day()):save_profile()
    panel=id
  'close':panel='result' if panel=='rewards' and screen=='battle' and rules.done else ''
  'close_chest':panel=chest_return
  'chests':panel='rewards'
  'theme':
   arena_theme=(arena_theme+1)%ArenaRoom.THEMES.size()
   view.room.configure(logical_size,arena_theme,portrait,screen=='battle')
   queue_redraw()
   save_profile()
  'tilt':toggle_tilt()
  'credits':panel='credits'
  'motion':
   reduced_motion=not reduced_motion
   view.stop_motion()
   for number in view.floats:view.animate_number(number)
   save_profile()
  'mute':
   sound_on=not sound_on;audio_engine.set_enabled(sound_on);save_device()
   if OS.has_feature('web'):JavaScriptBridge.eval("localStorage.setItem('dungeon_sound','"+('on' if sound_on else 'off')+"')")
  'speed':
   speed=1.5 if speed==1.0 else 2.0 if speed==1.5 else 1.0
   view.update_burst_speed();save_device()
   if OS.has_feature('web'):JavaScriptBridge.eval("localStorage.setItem('dungeon_battle_speed','"+str(speed)+"')")
  'previous':collection_page=maxi(0,collection_page-1)
  'next':collection_page+=1
  'filter':collection_filter=(collection_filter+1)%3;collection_page=0
  'reset_deck':profile.deck=Rules.DEFAULT_DECK.duplicate();save_profile();notify('Baralho inicial restaurado.')

func cycle_card(id: String) -> void:
 if not card_unlocked(id):notify('Carta bloqueada.');return
 var maximum=1 if cards[id].get('legendary',false) else 2
 if profile.deck.count(id)>=maximum:notify('Você já tem o máximo de cópias desta carta.');return
 if profile.deck.size()>=30:notify('Toque em REMOVER abaixo de uma carta para abrir espaço.');return
 profile.deck.append(id)
 save_profile()

var tutorial_visible=false

func start_match(stage: int=-1) -> void:
 if not rules.valid_deck(profile.deck,profile.unlocked_cards):
  notify('Monte um baralho de 30 cartas liberadas antes de duelar.')
  return
 campaign_stage=stage
 campaign_card=''
 chest_reward=-1
 trophy_change=0
 duel_elements=0
 match_serial+=1;screen='battle';panel='';active_actions.clear();rewarded=false;selected_card=-1;selected_attacker=-1;drag={};press={};inspect_id=''
 emotes_open=false;emote_text='';emote_time=0.0
 art_layer.process_mode=Node.PROCESS_MODE_INHERIT
 audio_engine.set_match_paused(false)
 energy_elapsed=0.0; rival_elapsed=0.0;rival_energy=0.0
 rules.ai_level=difficulty
 opponent_id=rules.opponent_index(int(profile.trophies))
 if stage>=0:
  var plan: Dictionary=Rules.CAMPAIGN[stage]
  opponent_id=int(plan.foe)
  rules.ai_level=int(plan.level)
  rules.start(profile.deck,rules.campaign_deck(stage),qa_seed,true)
  rules.prepare_stage(stage)
 else:rules.start(profile.deck,rules.rival_deck(opponent_id),qa_seed,true)
 view.reset_effects();view.scenery=[];queued={};queued_attacks.clear();rival_intent={};awakening={};guard_left=0.0;lessons=0;duel_guards=0;duel_perfect=0;duel_best=0
 rules.opponent=opponent_id
 view.vfx.warm_up()
 view.open_duel()
 if not view.versus.is_empty():view.vfx.later(view.VERSUS_CLASH*speed,audio_engine.play.bind('slam_heavy',-2.0))
 audio_engine.start_music();toast_time=0
 if stage>=0:notify(Rules.CAMPAIGN[stage].twist)
 tutorial_visible=not profile.intro_seen
 if tutorial_visible:
  profile.intro_seen=true
  save_profile()

func card_locked(side: int,index: int) -> bool:
 return active_actions.any(func(a):return a.side==side and not a.resolved and a.get('index',-1)==index and index>=0)

func target_locked(target: Dictionary) -> bool:
 if target.is_empty():return false
 for action in active_actions:
  # After the contact the target is free for the next blow; a moving attacker is not.
  if action.target==target and not action.resolved:return true
  if target.has('uid') and action.get('uid',-1)==target.uid:return true
 return false

func power_locked(side: int,id: String) -> bool:
 return active_actions.any(func(a):return a.side==side and a.id==id and a.kind=='power')

func schedule(action: Dictionary,impact: float,duration: float) -> void:
 if action.side==0:tutorial_visible=false
 action.sequence=next_action_id
 next_action_id+=1
 action.age=0.0
 action.impact=impact
 action.duration=duration
 action.resolved=false
 if cards.has(action.id):action.fx=Rules.effect_style(cards[action.id])
 active_actions.append(action)
 view.begin(action)
 audio_engine.act(action)
 if action.get('card_kind','')=='minion' and cards[action.id].get('legendary',false):audio_engine.play('legendary',-3.0)

func advance_actions(delta: float) -> void:
 if panel=='pause':return
 var impacts=[]
 for action in active_actions:
  action.age+=delta
  if not action.resolved and action.age>=action.impact:impacts.append(action)
 impacts.sort_custom(func(a,b):
  var first=a.impact-a.age
  var second=b.impact-b.age
  return a.sequence<b.sequence if is_equal_approx(first,second) else first<second)
 for action in impacts:
  resolve_action(action)
  if rules.done:
   check_result()
   return
 active_actions=active_actions.filter(func(a):return a.age<a.duration)

func resolve_action(action: Dictionary) -> void:
 action.resolved=true
 var before=rules.players.duplicate(true)
 var result: Dictionary
 match action.kind:
  'attack':result=rules.attack(action.side,action.uid,action.target,int(action.get('guard',0)),action.get('perfect',false))
  'card':result=rules.play(action.side,action.index,action.target,action.position)
  'power':
   if action.id=='solar':
    result=rules.solar_flare()
    if result.ok:energy_elapsed=0.0
   else:result=rules.power(action.side,action.target)
 if not result.ok:
  if action.side==0:notify('Ação cancelada: '+str(result.reason))
  return_guard(action)
  action.duration=action.age
  return
 action.impact_points=[]
 for event in result.events:
  if event.kind=='damage':action.impact_points.append(view.target_center(event.target))
 view.ingest(result.events,before,action)
 play_events(result.events,action.element,before,action)

# The recorded contact inside every clip uses the same times (scripts/art/make_card_sfx.py).
const ATTACK_IMPACT=0.34
const CAST_IMPACT=0.42

func request_play(index: int,target: Dictionary={},position = -1,origin=Vector2.ZERO,side=0) -> void:
 if rules.done or panel=='pause':return
 var valid=rules.can_play(side,index,target)
 if card_locked(side,index):
  if side==0:notify('Carta em ação.')
  return
 var in_hand: bool=side==0 and index>=0 and index<rules.players[0].hand.size()
 if in_hand and (rules.players[0].play_delay>0 or card_pending(0) or (valid.ok and order_waits()) or (valid.ok and target_locked(target))):
  # The point that recharges while the card waits already counts.
  var soon=1 if energy_elapsed+1.0>=rules.energy_seconds() else 0
  if rules.card_cost(0,rules.players[0].hand[index])>rules.players[0].mana-reserved_energy(0)+soon:
   notify('Energia insuficiente.')
   return
  if cards[rules.players[0].hand[index]].get('target','none')=='none':target={}
  queued={'index':index,'id':rules.players[0].hand[index],'target':target,'position':position,'origin':origin,'left':QUEUE_SECONDS}
  selected_card=-1
  return
 if not valid.ok:
  if side==0:notify(valid.reason)
  return
 if cards[rules.players[side].hand[index]].get('target','none')=='none':target={}
 if target_locked(target):return
 if rules.card_cost(side,rules.players[side].hand[index])>rules.players[side].mana-reserved_energy(side):
  if side==0:notify('Energia insuficiente.')
  return
 if side==0:selected_card=-1;selected_attacker=-1
 var id=rules.players[side].hand[index];var card=cards[id]
 var from=origin
 if from==Vector2.ZERO:from=view.hand_views[index].rect.get_center() if side==0 and index<view.hand_views.size() else view.layout.enemy_hero.get_center()
 var destination=view.target_center(target) if not target.is_empty() else Vector2(logical_size.x/2,view.layout.player_row if side==0 else view.layout.enemy_row)
 if card.kind=='minion':
  # Land on the slot that the creature will really take.
  var count: int=rules.players[side].board.size()
  var place=count if position<0 else mini(position,count)
  destination=view.layout.slots[side][floori((Rules.MAX_BOARD-count-1)/2.0)+place].get_center()
 schedule({'kind':'card','side':side,'id':id,'index':index,'position':position,'origin':from,'destination':destination,'target':target,'element':card.element,'card_kind':card.kind},1.05 if card.kind=='minion' and card.get('legendary',false) else CAST_IMPACT,1.3 if card.kind=='spell' else 1.7 if card.get('legendary',false) else 1.15)

func player_attack_readiness(uid: int) -> Dictionary:
 if target_locked({'side':0,'uid':uid}):return rules.failure('Criatura em ação.')
 return rules.aim_readiness(0,uid)

# A legal order now or within the preparation time.
func aim_target_check(uid: int,target: Dictionary) -> Dictionary:
 var valid=rules.can_aim(0,uid,target)
 if not valid.ok:return valid
 if target_locked({'side':0,'uid':uid}):return rules.failure('Criatura em ação.')
 if target_locked(target):return rules.failure('Alvo em ação.')
 return valid

func attack_target_check(side: int,uid: int,target: Dictionary) -> Dictionary:
 var valid=rules.can_attack(side,uid,target)
 if not valid.ok:return valid
 if target_locked({'side':side,'uid':uid}):return rules.failure('Criatura em ação.')
 if target_locked(target):return rules.failure('Alvo em ação.')
 return valid

func request_attack(uid: int,target: Dictionary,side=0) -> void:
 if rules.done or panel=='pause':return
 var valid=attack_target_check(side,uid,target)
 if not valid.ok:
  if side!=0:return
  var aim=rules.can_aim(0,uid,target)
  if aim.ok and not target_locked({'side':0,'uid':uid}):
   queued_attacks=queued_attacks.filter(func(order):return order.uid!=uid)
   queued_attacks.append({'uid':uid,'target':target,'left':QUEUE_SECONDS})
   selected_attacker=-1
   notify('Ataque preparado.' if aim.has('wait') else 'Ataque em seguida.')
   return
  notify(valid.reason)
  return
 if side==0:
  selected_attacker=-1
  toast_time=0
  if order_waits():
   queued_attacks=queued_attacks.filter(func(order):return order.uid!=uid)
   queued_attacks.append({'uid':uid,'target':target,'left':QUEUE_SECONDS})
   return
 var attacker=rules.find_unit(side,uid)
 var element=cards[attacker.id].element
 var destination=view.target_center(target)
 schedule({'kind':'attack','id':attacker.id,'uid':uid,'side':side,'target':target,'origin':view.target_center({'side':side,'uid':uid}),'destination':destination,'element':element},ATTACK_IMPACT,0.80)

func request_solar() -> void:
 if screen!='battle' or not panel.is_empty() or not inspect_id.is_empty() or not rules.solar_ready():return
 if reserved_energy(0)>0 or target_locked({'side':1,'hero':true}):notify('Aguarde a ação em andamento.');return
 selected_card=-1;selected_attacker=-1
 var target={'side':1,'hero':true}
 schedule({'kind':'power','side':0,'id':'solar','card_kind':'spell','element':'fire','origin':view.layout.player_hero.get_center(),'destination':view.target_center(target),'target':target},CAST_IMPACT,1.12)

func request_power(target: Dictionary,side=0) -> void:
 if rules.done or panel=='pause':return
 var valid=rules.can_power(side,target)
 if not valid.ok:
  if side==0:notify(valid.reason)
  return
 if rules.players[side].mana-reserved_energy(side)<2:
  if side==0:notify('O poder custa 2 de energia.')
  return
 var id='power' if side==0 else Rules.RIVAL_POWER_CARD
 if power_locked(side,id) or target_locked(target):
  if side==0:notify('Poder ou alvo em ação.')
  return
 var destination=view.target_center(target) if side==0 else Vector2(logical_size.x/2,view.layout.enemy_row)
 schedule({'kind':'power','side':side,'id':id,'card_kind':'spell' if side==0 else 'minion','element':'fire' if side==0 else cards[id].element,'origin':view.layout.power.get_center() if side==0 else view.layout.enemy_hero.get_center(),'destination':destination,'target':target},CAST_IMPACT,0.95)

func vibrate(pattern: Variant) -> void:
 if reduced_motion:return
 if not OS.has_feature('web'):
  # Handhelds take one duration: the pulses without the silences between them.
  var span=0
  if pattern is Array:
   for i in range(0,pattern.size(),2):span+=int(pattern[i])
  else:span=int(pattern)
  Input.vibrate_handheld(span)
  return
 JavaScriptBridge.eval("if (typeof navigator.vibrate === 'function') navigator.vibrate("+JSON.stringify(pattern)+");")

func play_events(events: Array,element: String,before: Array=[],action: Dictionary={}) -> void:
 if not qa_load_preview and not qa_spell_preview:
  var dealt=0
  for event in events:
   if event.kind=='card' and event.side==0:record_duel_element(event.id)
   if event.kind=='damage' and event.target.side==1:
    dealt+=int(event.amount)
    if action.get('side',-1)==0:duel_best=maxi(duel_best,int(event.amount))
  if dealt>0:
   var changed=refresh_daily(local_mission_day())
   if daily_progress(2,dealt) or changed:save_profile()
 var damage_peak=0
 var summoned=false
 var played={}
 var action_fx: String=action.get('fx',element)
 var peaks={}
 var names={}
 for state in [before,rules.players]:
  for player in state:
   for unit in player.board:names[int(unit.uid)]=unit.id
 var wounded={}
 for event in events:
  var kind=str(event.kind)
  var source=str(action.get('id',''))
  var event_element=str(event.get('fx',event.get('element',action_fx)))
  if kind=='shield_break' and action.get('kind','') in ['attack','card','power'] and not peaks.has(action_fx):peaks[action_fx]={'amount':1,'source':source}
  if kind in ['damage','shield_break','blocked']:
   var victim: String=names.get(int(event.get('target',{}).get('uid',-1)),'')
   if not victim.is_empty() and wounded.size()<3:wounded[victim]=true
  if kind=='damage':
   damage_peak=maxi(damage_peak,int(event.amount))
   if action.get('kind','')=='attack' and event.target.side==action.get('side',0) and not before.is_empty():
    var defender=action.get('target',{})
    for unit in before[int(defender.get('side',1))].board:
     if unit.uid==defender.get('uid',-1):source=unit.id;break
   # One layered hit per element: an area spell does not stack the same sound.
   if int(event.amount)>int(peaks.get(event_element,{}).get('amount',0)):peaks[event_element]={'amount':int(event.amount),'source':source}
   continue
  var sound='';var gain=-6.0
  match kind:
   'shield_break':sound='ward_break';gain=-7.0
   'armor','shield_gain':sound='' if source=='barrier' else 'armor_up'
   'blocked':sound='armor';gain=-9.0
   'heal','buff':sound='' if action.get('kind','')=='card' or events.any(func(e):return e.kind=='ability') else 'bless'
   'ability':sound='abl_'+str(event.id);gain=0.0
   'stun':sound='hit_earth' if source!='golem' else ''
   'death':sound='death_soft'
   'mana':sound='shimmer' if source!='crystal' else ''
   'resonance':sound='resonance';gain=0.0
   'summon':
    summoned=true
    if not played.has('summon'):audio_engine.land(cards[event.id]);played.summon=true
  if not sound.is_empty() and not played.has(sound):
   audio_engine.play(sound,gain,1.0,{'card':source,'event':kind,'element':event_element});played[sound]=true
 for victim in wounded:audio_engine.play('def_'+victim,-4.0,randf_range(0.96,1.05),{'card':victim,'event':'hurt'})
 # The clip already holds the contact; the damage adds its weight on top.
 var known: bool=action.get('kind','') in ['attack','card','power']
 for style in peaks:
  var peak: Dictionary=peaks[style]
  if not known:audio_engine.hit(style,view.vfx.tier(peak.amount))
 if known and not peaks.is_empty():audio_engine.boom(4 if action.get('id','')=='solar' else view.vfx.tier(damage_peak))

 if rules.done and rules.outcome=='win':return
 if damage_peak>0:
  var duration=clampi(12+damage_peak*4,16,45)
  vibrate([20,30,duration] if summoned else duration)
 elif summoned:vibrate(20)

func rival_action() -> void:
 var plan=rules.ai_attack(target_locked)
 if not plan.is_empty():
  # No blow comes without a warning.
  rival_elapsed=rival_interval()
  announce(plan)
  return
 if rules.ai_saving():return
 plan=rules.ai_play(target_locked,card_locked)
 if not plan.is_empty():
  request_play(plan.index,plan.target,-1,Vector2.ZERO,1)
 elif rules.can_power(1).ok:request_power({},1)

func check_result() -> void:
 if not rules.done:return
 var settled=rewarded
 if not rewarded:
  rewarded=true
  refresh_daily(local_mission_day())
  daily_progress(0,1)
  if rules.outcome=='win' and (duel_elements & (1<<int(profile.daily.element)))!=0:
   daily_progress(1,1)
  result_coins=50 if rules.outcome=='win' else 10 if rules.outcome=='draw' else 5
  result_xp=35 if rules.outcome=='win' else 12 if rules.outcome=='draw' else 8
  var trophies_before: int=int(profile.trophies)
  if rules.outcome=='win':
   profile.wins+=1
   chest_reward=victory_chest(int(rules.players[0].health))
   if campaign_stage<0:profile.trophies+=15
   elif campaign_stage==int(profile.campaign):
    var plan: Dictionary=Rules.CAMPAIGN[campaign_stage]
    profile.campaign=campaign_stage+1
    result_coins+=int(plan.coins)
    chest_reward=maxi(chest_reward,int(plan.chest))
    if plan.has('card'):
     # A card already found in a chest is paid as a rare duplicate.
     if card_unlocked(plan.card):result_coins+=DUPLICATE_COINS[2]
     else:
      profile.unlocked_cards.append(plan.card)
      profile.unlocked_cards.sort()
      campaign_card=plan.card
   profile.chests[chest_reward]+=1
   vibrate([45,45,85])
  if rules.outcome=='lose':
   profile.losses+=1
   if campaign_stage<0:profile.trophies=maxi(0,int(profile.trophies)-10)
  trophy_change=int(profile.trophies)-trophies_before
  profile.coins+=result_coins
  profile.xp+=result_xp
  save_profile()
 toast_time=0
 panel='result';active_actions.clear();queued={};queued_attacks.clear();rival_intent={};awakening={};selected_card=-1;selected_attacker=-1;drag={};press={};inspect_id='';view.pointer_trail=[];view.result_time=0;audio_engine.finish_music()
 if settled:return
 var sound='victory' if rules.outcome=='win' else 'defeat'
 if reduced_motion or rules.outcome=='draw':
  audio_engine.play(sound,0.0)
  return
 view.result_time=-view.FALL_SECONDS
 view.reveal.clear()
 view.stage.finale(1 if rules.outcome=='win' else 0)
 audio_engine.boom(4)
 view.vfx.later(view.FALL_SECONDS,audio_engine.play.bind(sound,0.0))
