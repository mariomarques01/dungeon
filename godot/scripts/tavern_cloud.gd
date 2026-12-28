extends Node
# Cloud save: one profile per account on Supabase, reached through its HTTP API.
# Off until tavern_assets/cloud.json has the address and the publishable key of the project.
# The device keeps the profile that the game uses; the cloud is a copy with a revision number.
# The server only accepts a change made over the revision this device knows, so a second
# device never overwrites progress in silence: the player chooses.
const CONFIG='res://tavern_assets/cloud.json'
const STORAGE='dungeon_cloud_v1'
const SAFETY_COPY='dungeon_before_cloud_v1'
const WAIT_AFTER_SAVE=6.0
const RETRY_SECONDS=60.0

var game
var url=''
var key=''
var session={}
# What the cloud held the last time this device agreed with it.
var known={'revision':0,'mark':''}
var conflict={}
var busy=false
var pending=-1.0
var asked_email=''
var last_sync=''
# Tests replace the network: func(method,path,headers,body) -> {'code':int,'data':Variant}
var transport: Callable=send

func setup(owner_game) -> void:
 game=owner_game
 var config: Variant=JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
 if config is Dictionary:configure(str(config.get('url','')),str(config.get('publishable_key','')))
 restore()
 if signed_in():pending=1.0

func configure(address: String,public_key: String) -> void:
 url='';key=''
 if address.is_empty() or public_key.is_empty():return
 # A secret key inside the game would open every account to anyone.
 if not public_key.begins_with('sb_publishable_'):
  push_error('cloud.json precisa da chave que começa com sb_publishable_. A chave secreta nunca pode ir no jogo.')
  return
 if not address.begins_with('https://'):
  push_error('cloud.json precisa de um endereço https.')
  return
 url=address.trim_suffix('/');key=public_key

func available() -> bool:
 return not url.is_empty()

func signed_in() -> bool:
 return available() and session.has('refresh_token')

# ------------------------------------------------------------------ storage of the device
func read_store(name: String) -> String:
 if OS.has_feature('web'):return str(JavaScriptBridge.eval("localStorage.getItem('%s') || ''"%name))
 var path='user://%s.json'%name
 return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ''

func write_store(name: String,raw: String) -> void:
 if OS.has_feature('web'):
  if raw.is_empty():JavaScriptBridge.eval("localStorage.removeItem('%s')"%name)
  else:JavaScriptBridge.eval("localStorage.setItem('%s',%s)"%[name,JSON.stringify(raw)])
  return
 var path='user://%s.json'%name
 if raw.is_empty():
  if FileAccess.file_exists(path):DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
  return
 var file=FileAccess.open(path,FileAccess.WRITE)
 if file:file.store_string(raw)

func restore() -> void:
 if not available():return
 var raw=read_store(STORAGE)
 var saved: Variant=JSON.parse_string(raw) if not raw.is_empty() else null
 # A session of another project is worth nothing here.
 if not saved is Dictionary or saved.get('url')!=url or not saved.get('session') is Dictionary:return
 session=saved.session
 var stored: Variant=saved.get('known')
 if stored is Dictionary:known={'revision':int(stored.get('revision',0)),'mark':str(stored.get('mark',''))}

func remember() -> void:
 write_store(STORAGE,JSON.stringify({'url':url,'session':session,'known':known}) if signed_in() else '')

func forget() -> void:
 session={};known={'revision':0,'mark':''};conflict={};pending=-1.0;last_sync=''
 remember()

# What counts as progress. Preferences and the daily missions change by themselves on
# every device, so they never raise a question.
const PROGRESS=['coins','xp','wins','losses','trophies','chests','unlocked_cards','campaign','deck']
const PREFERENCES=['difficulty','arena_theme','reduced_motion','intro_seen','guard_seen']

func mark_of(profile: Dictionary) -> String:
 var counted={}
 for name in PROGRESS:counted[name]=profile.get(name,0)
 # Numbers come back from JSON as floats.
 return JSON.stringify(JSON.parse_string(JSON.stringify(counted))).sha256_text()

# ------------------------------------------------------------------ network
func send(method: int,path: String,headers: PackedStringArray,body: String) -> Dictionary:
 var request=HTTPRequest.new()
 request.timeout=20.0
 add_child(request)
 if request.request(url+path,headers,method,body)!=OK:
  request.queue_free()
  return {'code':0,'data':null}
 var answer: Array=await request.request_completed
 request.queue_free()
 if answer[0]!=HTTPRequest.RESULT_SUCCESS:return {'code':0,'data':null}
 var content: String=answer[3].get_string_from_utf8()
 return {'code':int(answer[1]),'data':JSON.parse_string(content) if not content.strip_edges().is_empty() else null}

func call_api(method: int,path: String,body: Variant=null,extra: Array=[],as_user=true) -> Dictionary:
 var headers=PackedStringArray(['apikey: '+key,'Content-Type: application/json'])
 if as_user:headers.append('Authorization: Bearer '+str(session.get('access_token','')))
 for item in extra:headers.append(item)
 return await transport.call(method,path,headers,'' if body==null else JSON.stringify(body))

func accept_session(data: Variant) -> bool:
 if not data is Dictionary or not data.get('access_token') is String or not data.get('refresh_token') is String:return false
 var user: Variant=data.get('user')
 session={'access_token':data.access_token,'refresh_token':data.refresh_token,'expires_at':Time.get_unix_time_from_system()+float(data.get('expires_in',3600)),'user_id':str(user.get('id','')) if user is Dictionary else str(session.get('user_id','')),'email':str(user.get('email','')) if user is Dictionary else str(session.get('email',''))}
 remember()
 return true

# '' when the token is good, else the reason in the player's words.
func refresh() -> String:
 if Time.get_unix_time_from_system()<float(session.get('expires_at',0))-60:return ''
 var answer=await call_api(HTTPClient.METHOD_POST,'/auth/v1/token?grant_type=refresh_token',{'refresh_token':session.refresh_token},[],false)
 if answer.code==200 and accept_session(answer.data):return ''
 # Only a refusal ends the session; being offline does not.
 if answer.code in [400,401,403]:
  forget()
  return 'Sua sessão terminou. Entre de novo.'
 return OFFLINE

const OFFLINE='Sem conexão com a nuvem. Seu progresso continua salvo neste aparelho.'

func request_code(email: String) -> String:
 email=email.strip_edges().to_lower()
 if not email.contains('@') or email.length()>254 or email.contains(' '):return 'Escreva um e-mail válido.'
 var answer=await call_api(HTTPClient.METHOD_POST,'/auth/v1/otp',{'email':email,'create_user':true},[],false)
 if answer.code==200:
  asked_email=email
  return ''
 if answer.code==429:return 'Muitos pedidos. Espere um minuto e tente de novo.'
 return OFFLINE if answer.code==0 or answer.code>=500 else 'Não foi possível enviar o código para esse e-mail.'

func enter_code(code: String) -> String:
 code=code.strip_edges().replace(' ','')
 if not code.is_valid_int() or code.length()<6:return 'Digite o código que chegou por e-mail.'
 var answer=await call_api(HTTPClient.METHOD_POST,'/auth/v1/verify',{'type':'email','email':asked_email,'token':code},[],false)
 if answer.code==200 and accept_session(answer.data):
  known={'revision':0,'mark':''}
  remember()
  return ''
 return OFFLINE if answer.code==0 or answer.code>=500 else 'Código errado ou vencido. Peça outro.'

func sign_out() -> void:
 # Only this device leaves; the session ends here even without a connection.
 await call_api(HTTPClient.METHOD_POST,'/auth/v1/logout?scope=local')
 forget()

func delete_account() -> String:
 var problem=await refresh()
 if not problem.is_empty():return problem
 var answer=await call_api(HTTPClient.METHOD_POST,'/rest/v1/rpc/delete_account',{})
 if answer.code in [200,204]:
  forget()
  return ''
 return OFFLINE if answer.code==0 or answer.code>=500 else 'Não foi possível excluir a conta agora.'

# ------------------------------------------------------------------ synchronisation
func touched() -> void:
 if signed_in() and conflict.is_empty():pending=WAIT_AFTER_SAVE

func _process(delta: float) -> void:
 if pending<0 or busy:return
 pending-=delta
 if pending<0:sync()

func untouched_profile() -> bool:
 var profile: Dictionary=game.profile
 return int(profile.wins)+int(profile.losses)==0 and int(profile.get('campaign',0))==0 and int(profile.coins)==0

# '' in agreement, 'conflict' when the player must choose, else a message.
func sync() -> String:
 if not signed_in():return 'Entre na sua conta.'
 if busy:return ''
 busy=true
 pending=-1.0
 var result=await compare()
 busy=false
 if result==OFFLINE:pending=RETRY_SECONDS
 elif result.is_empty():
  var now=Time.get_time_dict_from_system()
  last_sync='%02d:%02d'%[now.hour,now.minute]
 elif result=='conflict' and game.screen=='home':game.notify('Há dois progressos diferentes. Abra Configurações › Nuvem.')
 return result

func compare() -> String:
 var problem=await refresh()
 if not problem.is_empty():return problem
 var owner_id=str(session.user_id)
 var answer=await call_api(HTTPClient.METHOD_GET,'/rest/v1/saves?select=profile,revision,updated_at&user_id=eq.'+owner_id)
 if answer.code!=200 or not answer.data is Array:return OFFLINE if answer.code==0 or answer.code>=500 else 'A nuvem recusou o pedido.'
 var mine: Dictionary=game.profile.duplicate(true)
 var mark=mark_of(mine)
 if answer.data.is_empty():return await push(mine,0)
 var remote: Dictionary=answer.data[0]
 var revision=int(remote.revision)
 if not remote.get('profile') is Dictionary:return 'O progresso da nuvem está ilegível.'
 if mark_of(remote.profile)==mark:
  agree(revision,mark)
  return ''
 if revision==int(known.revision):return await push(mine,revision)
 if mark==known.mark or (int(known.revision)==0 and untouched_profile()):return adopt(remote.profile,revision)
 conflict={'profile':remote.profile,'revision':revision,'updated_at':str(remote.get('updated_at',''))}
 return 'conflict'

func agree(revision: int,mark: String) -> void:
 known={'revision':revision,'mark':mark}
 conflict={}
 remember()

func push(profile: Dictionary,over: int) -> String:
 var answer: Dictionary
 var wants=['Prefer: return=representation']
 if over==0:answer=await call_api(HTTPClient.METHOD_POST,'/rest/v1/saves?select=revision',{'user_id':session.user_id,'profile':profile},wants)
 else:answer=await call_api(HTTPClient.METHOD_PATCH,'/rest/v1/saves?select=revision&user_id=eq.%s&revision=eq.%d'%[session.user_id,over],{'profile':profile},wants)
 # Another device wrote in between: compare again shortly.
 if answer.code==409 or (answer.code==200 and answer.data is Array and answer.data.is_empty()):
  pending=1.0
  return 'Outro aparelho salvou agora. Comparando de novo.'
 if answer.code not in [200,201] or not answer.data is Array or answer.data.is_empty():return OFFLINE if answer.code==0 or answer.code>=500 else 'A nuvem recusou o progresso.'
 agree(int(answer.data[0].revision),mark_of(profile))
 return ''

func adopt(profile: Dictionary,revision: int) -> String:
 # Cards and rewards never change under a match.
 if game.screen=='battle':
  pending=WAIT_AFTER_SAVE
  return 'O progresso da nuvem entra quando o duelo acabar.'
 write_store(SAFETY_COPY,game.export_profile())
 profile=profile.duplicate(true)
 for name in PREFERENCES:
  if game.profile.has(name):profile[name]=game.profile[name]
 if not game.import_profile(JSON.stringify({'format':'dungeon-tavern','version':1,'profile':profile})):return 'O progresso da nuvem é de uma versão mais nova do jogo. Atualize o jogo.'
 agree(revision,mark_of(game.profile))
 pending=-1.0
 return ''

func resolve(keep_cloud: bool) -> String:
 if conflict.is_empty() or busy:return ''
 busy=true
 var chosen=conflict
 var result=''
 if keep_cloud:result=adopt(chosen.profile,int(chosen.revision))
 else:
  result=await refresh()
  if result.is_empty():result=await push(game.profile.duplicate(true),int(chosen.revision))
 busy=false
 if result.is_empty():conflict={}
 return result

# ------------------------------------------------------------------ screens
func summary(profile: Dictionary) -> String:
 var won=int(profile.get('wins',0))
 return '%d %s, campanha %d de %d, %d cartas, %d moedas'%[won,'vitória' if won==1 else 'vitórias',int(profile.get('campaign',0)),game.Rules.CAMPAIGN.size(),profile.get('unlocked_cards',[]).size(),int(profile.get('coins',0))]

func screen(name: String,status='') -> Dictionary:
 match name:
  'code':return {'title':'Digite o código','text':'Enviamos um código para %s. Ele vale por uma hora.'%asked_email,'status':status,'input':{'label':'Código','type':'code'},'buttons':[['enter','Entrar'],['email','Usar outro e-mail'],['close','Fechar']]}
  'conflict':return {'title':'Qual progresso você quer manter?','text':'Neste aparelho: %s.\n\nNa nuvem: %s.\n\nO outro será substituído.'%[summary(game.profile),summary(conflict.profile)],'status':status,'buttons':[['keep_cloud','Manter o da nuvem'],['keep_device','Manter o deste aparelho'],['close','Decidir depois']]}
  'account':return {'title':'Progresso na nuvem','text':'Conta: %s\n%s'%[session.get('email',''),'Último envio às %s.'%last_sync if not last_sync.is_empty() else 'O progresso é enviado sozinho depois de cada duelo.'],'status':status,'buttons':[['sync','Sincronizar agora'],['leave','Sair desta conta'],['ask_delete','Excluir minha conta'],['close','Fechar']]}
  'delete':return {'title':'Excluir a conta?','text':'O e-mail e o progresso guardados na nuvem serão apagados para sempre. O progresso deste aparelho continua aqui.','status':status,'buttons':[['delete','Excluir para sempre'],['account','Voltar'],['close','Fechar']]}
 return {'title':'Salvar na nuvem','text':'Entre com seu e-mail para continuar em outro aparelho. Não há senha: você recebe um código. O e-mail serve só para entrar.','status':status,'input':{'label':'E-mail','type':'email'},'buttons':[['send','Enviar código'],['close','Fechar']]}

func first_screen() -> Dictionary:
 return screen('email' if not signed_in() else 'conflict' if not conflict.is_empty() else 'account')

func act(id: String,value: String) -> void:
 var dialog=game.dialog
 dialog.set_status('Aguarde…')
 var problem=''
 var next=''
 match id:
  'send':
   problem=await request_code(value);next='code'
  'enter':
   problem=await enter_code(value)
   if problem.is_empty():
    problem=await sync()
    next='account'
  'sync':
   problem=await sync();next='account'
  'keep_cloud','keep_device':
   problem=await resolve(id=='keep_cloud');next='account'
  'leave':
   await sign_out();next='email'
  'delete':
   problem=await delete_account();next='email'
  'ask_delete':next='delete'
  'account','email':next=id
 # Closed while waiting: nothing reopens by itself.
 if not dialog.shown:return
 if problem=='conflict':dialog.open(screen('conflict'))
 elif problem.is_empty():dialog.open(screen(next,'Conta excluída.' if id=='delete' else 'Tudo em dia.' if id in ['enter','sync','keep_cloud','keep_device'] else ''))
 elif id=='enter' and signed_in():dialog.open(screen('account',problem))
 elif not signed_in() and id in ['sync','keep_device','keep_cloud']:dialog.open(screen('email',problem))
 else:dialog.set_status(problem)
