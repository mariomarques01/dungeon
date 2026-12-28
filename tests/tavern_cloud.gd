extends SceneTree
# Cloud save against a server in memory that follows supabase/migrations.
const Cloud=preload('res://scripts/tavern_cloud.gd')
var failures=0
var game
var row={}
var online=true
var requests=[]
var before_patch=Callable()

func check(ok: bool,label: String) -> void:
 if not ok:failures+=1;push_error(label)

func server(method: int,path: String,headers: PackedStringArray,body: String) -> Dictionary:
 await process_frame
 requests.append(path)
 if not online:return {'code':0,'data':null}
 var data: Variant=JSON.parse_string(body) if not body.is_empty() else {}
 if path.begins_with('/auth/v1/otp'):return {'code':200,'data':{}}
 if path.begins_with('/auth/v1/verify'):
  if data.token!='123456' or data.email!='ana@example.com' or data.type!='email':return {'code':403,'data':{}}
  return {'code':200,'data':{'access_token':'a1','refresh_token':'r1','expires_in':3600,'user':{'id':'u1','email':data.email}}}
 if path.begins_with('/auth/v1/token'):return {'code':200,'data':{'access_token':'a2','refresh_token':'r2','expires_in':3600}} if data.refresh_token=='r1' else {'code':400,'data':{}}
 if path.begins_with('/auth/v1/logout'):return {'code':204,'data':null}
 if not 'Authorization: Bearer a1' in headers and not 'Authorization: Bearer a2' in headers:return {'code':401,'data':{}}
 if path.begins_with('/rest/v1/rpc/delete_account'):row={};return {'code':204,'data':null}
 match method:
  HTTPClient.METHOD_GET:return {'code':200,'data':[] if row.is_empty() else [row.duplicate(true)]}
  HTTPClient.METHOD_POST:
   if not row.is_empty():return {'code':409,'data':{}}
   row={'profile':data.profile,'revision':1.0,'updated_at':'2026-01-01'}
   return {'code':201,'data':[{'revision':1.0}]}
  HTTPClient.METHOD_PATCH:
   if before_patch.is_valid():before_patch.call();before_patch=Callable()
   if not path.ends_with('revision=eq.%d'%int(row.revision)):return {'code':200,'data':[]}
   row.profile=data.profile;row.revision+=1.0
   return {'code':200,'data':[{'revision':row.revision}]}
 return {'code':500,'data':null}

func other_device(coins: int) -> void:
 row.profile=row.profile.duplicate(true)
 row.profile.coins=float(coins)
 row.revision+=1.0

func _initialize() -> void:call_deferred('run')

func run() -> void:
 game=load('res://scenes/tavern.tscn').instantiate()
 root.add_child(game)
 await process_frame
 var cloud=game.cloud
 game.audio_engine.set_enabled(false)
 game.screen='home';game.panel='settings'
 check(not cloud.available(),'The game must ship with the cloud off')
 game.view.prepare()
 check(not game.view.buttons.any(func(b):return b.id=='cloud'),'No cloud button while it is off')
 print('Expected errors below: refused configuration')
 cloud.configure('https://demo.supabase.co','sb_secret_abc')
 check(not cloud.available(),'A secret key must be refused')
 cloud.configure('http://demo.supabase.co','sb_publishable_abc')
 check(not cloud.available(),'An address without https must be refused')
 cloud.configure('https://demo.supabase.co/','sb_publishable_abc')
 check(cloud.available() and cloud.url=='https://demo.supabase.co','A complete configuration turns the cloud on')
 cloud.transport=server
 cloud.forget()
 game.view.prepare()
 check(game.view.buttons.any(func(b):return b.id=='cloud'),'The settings offer the cloud when it is on')
 # Sign in
 check(not (await cloud.request_code('sem arroba')).is_empty() and requests.is_empty(),'A bad address never leaves the device')
 check((await cloud.request_code(' Ana@Example.com ')).is_empty() and cloud.asked_email=='ana@example.com','The address is cleaned before the request')
 check(not (await cloud.enter_code('999999')).is_empty() and not cloud.signed_in(),'A wrong code does not sign in')
 check((await cloud.enter_code('123 456')).is_empty() and cloud.signed_in(),'The right code signs in')
 # First upload and later changes
 game.profile.wins=3;game.profile.coins=120
 check((await cloud.sync()).is_empty() and row.revision==1 and row.profile.coins==120,'The first sync uploads the profile')
 requests.clear()
 check((await cloud.sync()).is_empty() and requests.size()==1,'Nothing changed: only one read')
 game.profile.coins=200
 game.save_profile()
 check(cloud.pending>0,'Saving schedules an upload')
 check((await cloud.sync()).is_empty() and row.revision==2 and row.profile.coins==200,'A local change goes up over the known revision')
 # Another device moved on and this one did not
 other_device(350)
 check((await cloud.sync()).is_empty() and game.profile.coins==350 and row.revision==3,'Progress made elsewhere comes down')
 # Never during a duel
 game.start_match()
 other_device(400)
 check(not (await cloud.sync()).is_empty() and game.profile.coins==350,'The profile never changes during a duel')
 game.activate_button('home')
 check((await cloud.sync()).is_empty() and game.profile.coins==400,'It comes down after the duel')
 game.reduced_motion=true;game.save_profile()
 other_device(405)
 check((await cloud.sync()).is_empty() and game.profile.coins==405 and game.reduced_motion,'Preferences stay on the device and raise no question')
 # Both changed: the player chooses
 other_device(500);game.profile.coins=410
 check((await cloud.sync())=='conflict' and game.profile.coins==410 and row.profile.coins==500,'Two different progresses touch nothing')
 check('410 moedas' in cloud.first_screen().text and '500 moedas' in cloud.first_screen().text,'The question shows both sides')
 check((await cloud.resolve(false)).is_empty() and row.profile.coins==410 and cloud.conflict.is_empty(),'Keeping the device replaces the cloud')
 other_device(600);game.profile.coins=420
 await cloud.sync()
 check((await cloud.resolve(true)).is_empty() and game.profile.coins==600,'Keeping the cloud replaces the device')
 check('420' in cloud.read_store(Cloud.SAFETY_COPY),'The replaced profile stays in a safety copy')
 # A write between the read and the change
 game.profile.coins=610
 before_patch=other_device.bind(700)
 check(not (await cloud.sync()).is_empty() and row.profile.coins==700,'A late write does not overwrite the other device')
 check((await cloud.sync())=='conflict','The next comparison asks the player')
 await cloud.resolve(true)
 # Damaged data
 row.profile={'coins':-5.0};row.revision+=1.0
 var kept: Dictionary=game.profile.duplicate(true)
 check(not (await cloud.sync()).is_empty() and game.profile==kept,'A damaged cloud profile is refused')
 row.profile=JSON.parse_string(JSON.stringify(kept));row.revision+=1.0
 await cloud.sync()
 # Offline and expired sessions
 online=false;game.profile.coins=900
 check((await cloud.sync())==Cloud.OFFLINE and cloud.signed_in() and cloud.pending>0,'Offline keeps the session and tries later')
 online=true;cloud.session.expires_at=0
 check((await cloud.sync()).is_empty() and cloud.session.access_token=='a2' and cloud.session.user_id=='u1' and row.profile.coins==900,'An old token is renewed')
 # The session survives a restart
 var again=Cloud.new();again.game=game
 again.configure('https://demo.supabase.co','sb_publishable_abc');again.restore()
 check(again.signed_in() and again.known==cloud.known,'The session and the revision survive a restart')
 again.configure('https://outro.supabase.co','sb_publishable_abc');again.session={};again.restore()
 check(not again.signed_in(),'A session of another project is ignored')
 again.free()
 cloud.session.expires_at=0
 check(not (await cloud.sync()).is_empty() and not cloud.signed_in(),'A refused renewal ends the session')
 # New device with an untouched profile takes the cloud
 await cloud.request_code('ana@example.com');await cloud.enter_code('123456')
 game.profile.wins=0;game.profile.losses=0;game.profile.coins=0;game.profile.campaign=0
 check((await cloud.sync()).is_empty() and game.profile.coins==900,'A new device receives the progress without questions')
 check((await cloud.delete_account()).is_empty() and row.is_empty() and not cloud.signed_in() and game.profile.coins==900,'Deleting the account keeps the progress of the device')
 # Forms
 for view in [cloud.screen('email'),cloud.screen('code'),cloud.screen('account'),cloud.screen('delete')]:
  game.open_dialog(view,cloud.act)
  await process_frame
  check(game.dialog.shown and view.buttons[-1][0]=='close','Every form can be closed')
  game.dialog.pressed('close','')
 check(not game.dialog.shown and not Input.emulate_mouse_from_touch,'Closing gives the touches back to the game')
 game.panel='credits';game.activate_button('licenses')
 check(game.dialog.shown and ['CC BY 3.0','CC BY 4.0','SIL OPEN FONT','Bitstream','Juan Linietsky'].all(func(t):return t.to_lower() in game.license_text().to_lower()),'The game carries every licence text')
 game.dialog.close()
 cloud.write_store(Cloud.SAFETY_COPY,'')
 game.queue_free()
 await process_frame
 print('CLOUD RESULT: %d failures'%failures)
 quit(1 if failures else 0)
