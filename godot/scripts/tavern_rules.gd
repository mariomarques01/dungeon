extends RefCounted
const MAX_BOARD=5
const ELEMENT_ADVANTAGE={'fire':'nature','nature':'earth','earth':'wind','wind':'water','water':'fire'}
const ELEMENT_ALIASES={'ice':'water','storm':'wind','steel':'earth','lightning':'wind','arcane':'wind','dark':'earth','bite':'nature','heal':'nature','shield':'earth'}
const FAMILY_ATTACK_BONUS=1
const REUSE_SECONDS=5.0
const GLOBAL_PLAY_DELAY=1.0
const REALTIME_HAND_SIZE=4
const ENTRY_LOCK_SECONDS=0.0
const AI_LEVELS=[
 {'name':'Fácil','interval':4.5,'hero_bonus':0},
 {'name':'Normal','interval':3.0,'hero_bonus':3},
 {'name':'Difícil','interval':2.0,'hero_bonus':24},
]
const DEFAULT_AI_LEVEL=1
var ai_level=DEFAULT_AI_LEVEL
var realtime=false
const MAX_HAND=5
const DECK_SIZE=30
# Two consecutive cards of one element resonate and release a bonus. Realtime only.
const RESONANCE_NAMES={'fire':'2 de dano à mesa rival','water':'criatura congelada','earth':'+3 de armadura','wind':'+1 de energia','nature':'+3 de vida'}
const INSIGHT_CARDS=2
const OPENING_COST=2
const INSIGHT_DISCOUNT=2
const DEFAULT_DECK=['ember_spark','ember_spark','stoneguard','stoneguard','wolf','wolf','apprentice','apprentice','drake','drake','familiar','familiar','dryad','dryad','panther','panther','beetle','beetle','serpent','serpent','fireball','fireball','frost','frost','healing','healing','wisdom','wisdom','treant','dragon']
const RIVAL_POWER_CARD='token_pebble'
# A card that left the game and the one that took its place in decks and collections.
const REPLACED_CARDS={'thunderstorm':'tide'}
const RETIRED_CARDS={'scout':'ember_spark','shieldbearer':'familiar','orc':'serpent','skeleton':'ember_spark'}
# The match quickens: energy comes faster, and at the end the storm strikes both heroes.
const SURGE_SECONDS=90.0
const STORM_SECONDS=180.0
const ENERGY_STEPS=[3.0,2.0,1.5]
const STORM_STEP=8.0
var elapsed=0.0
var storm_left=STORM_STEP
var storm_strikes=0

# Each hero awakens once, at half life. The rival's gift depends on who it is.
const AWAKEN_HEALTH=15
const AWAKENINGS=[
 {'key':'brasa','name':'Coração em Chamas','text':'2 de dano às suas criaturas','element':'fire','fx':'fire'},
 {'key':'musgar','name':'Bosque Desperto','text':'Cura 5 e fortalece o campo','element':'nature','fx':'nature'},
 {'key':'granito','name':'Pele de Montanha','text':'6 de armadura e um escudo','element':'earth','fx':'earth'},
 {'key':'zefira','name':'Olho do Furacão','text':'Criaturas prontas e 3 de energia','element':'wind','fx':'storm'},
 {'key':'nevia','name':'Inverno Súbito','text':'Fere em 2 e congela suas 2 mais fortes','element':'water','fx':'ice'},
 {'key':'malgruk','name':'Pacto Final','text':'Rouba 2 de vida e ergue Esqueletos','element':'earth','fx':'dark'},
]
const HERO_AWAKENING={'key':'elyra','name':'Última Chama','text':'2 de energia e 3 de armadura','element':'fire','fx':'gold'}
# Who the player faces, -1 when the match has no named rival (its hero never awakens).
var opponent=-1

# Defending a blow of the rival takes this much from it. The recharge makes the player choose
# which blow to stop; see docs/equilibrio.md for the measures behind the numbers.
const GUARD_AMOUNT=2
const GUARD_COST=1
const GUARD_SECONDS=8.0
var cards: Dictionary
var players: Array=[]
var active=0
var turn=1
var done=false
var outcome=''
var next_uid=1
var events: Array=[]
var random=RandomNumberGenerator.new()

func _init(definitions: Dictionary) -> void:
 cards=definitions
 random.randomize()



func exchange_card(side: int,index: int) -> Dictionary:
 var player=players[side]
 if done or not realtime or index<0 or index>=player.hand.size():return failure('Carta indisponível.')
 if realtime and player.play_delay>0:return failure('Aguarde para jogar outra carta.')
 if player.deck.is_empty():return failure('O baralho está vazio.')
 if player.mana<1:return failure('Trocar custa 1 de energia.')
 cycle_slot(player,index)
 player.mana-=1
 return {'ok':true,'id':player.hand[index]}

func cycle_slot(player: Dictionary,index: int) -> void:
 player.deck.push_front(player.hand[index])
 player.hand[index]=player.deck.pop_back()

func consume_slot(player: Dictionary,index: int) -> void:
 if realtime:
  cycle_slot(player,index)
  player.play_delay=GLOBAL_PLAY_DELAY
 else:
  player.hand.remove_at(index)

func advance_cooldowns(delta: float) -> bool:
 var player_ready=false
 for side in range(players.size()):
  var player=players[side]
  if side==0 and player.play_delay>0 and player.play_delay<=delta:player_ready=true
  player.play_delay=maxf(0,player.play_delay-delta)
  if side==0 and player.power_delay>0 and player.power_delay<=delta:player_ready=true
  player.power_delay=maxf(0,player.power_delay-delta)
  player.power_used=player.power_delay>0
  for unit in player.board:
   if unit.delay<=0:continue
   unit.delay=maxf(0,unit.delay-delta)
   if unit.delay==0:
    if side==0:player_ready=true
    unit.sleeping=false
    unit.frozen=0
    unit.attacks=2 if 'windfury' in unit.keywords else 1

 return player_ready


const OPPONENTS=[
 {'name':'Brasa','portrait':'drake','element':'Fogo','min':0,'cards':['firelord','meteor','demon'],'tip':'Espalhe as invocações para resistir ao dano em área.'},
 {'name':'Musgár','portrait':'treant','element':'Natureza','min':30,'cards':['pack','roots','blessing'],'tip':'Use feitiços para enfraquecer as criaturas do bosque.'},
 {'name':'Granito','portrait':'golem','element':'Terra','min':60,'cards':['golem','knight','barrier'],'tip':'Quebre os escudos com golpes baratos antes dos mais fortes.'},
 {'name':'Zéfira','portrait':'gryphon','element':'Vento','min':90,'cards':['gryphon','bolt','missiles'],'tip':'Criaturas feridas atraem o Raio Caçador: não deixe uma forte pela metade.'},
 {'name':'Névia','portrait':'wyrm','element':'Água','min':120,'cards':['wyrm','blizzard','frostling'],'tip':'Guarde criaturas na mão para repor o campo após o gelo.'},
 {'name':'Malgruk','portrait':'necro','element':'Sombras','min':150,'cards':['necro','vortex','phoenix'],'tip':'Considere as fichas invocadas antes de derrotar o necromante.'},
]

# Campaign: three roads of four duels against the known rivals, each with its own
# condition. level: AI. armor, energy and board are what the rival starts with.
const CAMPAIGN=[
 {'name':'Portão em Brasas','foe':0,'level':0,'twist':'Duelo sem condições especiais.','coins':40,'chest':0},
 {'name':'Trilha dos Lobos','foe':1,'level':0,'board':['token_wolf'],'twist':'Um Lobo Espectral já espera em campo.','coins':40,'chest':0},
 {'name':'Pedreira Antiga','foe':2,'level':0,'armor':6,'twist':'Granito começa com 6 de armadura.','coins':50,'chest':0},
 {'name':'Oficina do Vento','foe':3,'level':1,'board':['saboteur'],'cards':['saboteur'],'twist':'Zéfira traz os Goblins Sabotadores.','coins':60,'chest':1,'card':'saboteur'},
 {'name':'Costa Congelada','foe':4,'level':1,'armor':4,'twist':'Névia começa com 4 de armadura.','coins':60,'chest':0},
 {'name':'Cemitério Submerso','foe':5,'level':1,'board':['token_skeleton','token_skeleton'],'twist':'Dois Esqueletos guardam o caminho.','coins':60,'chest':0},
 {'name':'Muralha de Musgo','foe':1,'level':1,'board':['stoneguard'],'armor':5,'twist':'Um Guardião de Musgo e 5 de armadura.','coins':70,'chest':1},
 {'name':'Farol da Falange','foe':4,'level':1,'board':['sentinel'],'cards':['sentinel'],'energy':2,'twist':'Névia comanda as Sentinelas do Farol.','coins':80,'chest':1,'card':'sentinel'},
 {'name':'Forja do Dragão','foe':0,'level':2,'energy':2,'cards':['dragon'],'twist':'Brasa começa com 2 de energia a mais.','coins':80,'chest':1},
 {'name':'Olho da Tormenta','foe':3,'level':2,'board':['familiar'],'twist':'Um Familiar Arcano já está em campo.','coins':90,'chest':1},
 {'name':'Acampamento da Horda','foe':1,'level':2,'board':['warlord'],'cards':['warlord'],'twist':'O Senhor da Horda lidera o ataque.','coins':100,'chest':1,'card':'warlord'},
 {'name':'Trono de Malgruk','foe':5,'level':2,'armor':10,'board':['token_skeleton'],'cards':['demon'],'energy':2,'twist':'10 de armadura, um Esqueleto e 2 de energia a mais.','coins':200,'chest':2},
]
const CAMPAIGN_ROADS=['Estrada das Brasas','Costa das Marés','Coração da Tormenta']

func campaign_deck(stage: int) -> Array:
 var plan: Dictionary=CAMPAIGN[stage]
 return rival_deck(int(plan.foe),plan.get('cards',[]))

# After start(): the rival receives the advantage announced on the campaign screen.
func prepare_stage(stage: int) -> void:
 var plan: Dictionary=CAMPAIGN[stage]
 var held=events
 events=[]
 players[1].armor+=int(plan.get('armor',0))
 players[1].mana=mini(10,int(players[1].mana)+int(plan.get('energy',0)))
 for id in plan.get('board',[]):spawn(1,id)
 events=held

func opponent_index(trophies: int) -> int:
 for i in range(OPPONENTS.size()-1,-1,-1):
  if trophies>=OPPONENTS[i].min:return i
 return 0

func rival_deck(opponent: int=-1,extra: Array=[]) -> Array:
 var deck=DEFAULT_DECK.duplicate()
 if opponent>=0 and opponent<OPPONENTS.size():
  var themed: Array=OPPONENTS[opponent].cards+extra.filter(func(id):return not OPPONENTS[opponent].cards.has(id))
  var slot=4
  for id in themed:
   var limit=1 if cards[id].get('legendary',false) else 2
   for copy in range(limit-deck.count(id)):
    deck[slot]=id
    slot+=1
 return deck

func start(deck: Array, enemy_deck: Array=[], random_seed = -1, live=false) -> Array:
 realtime=live
 if random_seed>=0: random.seed=random_seed
 elapsed=0.0; storm_left=STORM_STEP; storm_strikes=0; opponent=-1
 players=[]; active=0; turn=1; done=false; outcome=''; next_uid=1; events=[]
 for side in range(2):
  var chosen=deck if side==0 else enemy_deck if not enemy_deck.is_empty() else DEFAULT_DECK
  var pile=chosen.duplicate()
  for i in range(pile.size()-1,0,-1):
   var j=random.randi_range(0,i)
   var swap=pile[i]; pile[i]=pile[j]; pile[j]=swap
  players.append({'health':30,'armor':0,'mana':0,'max_mana':0,'deck':pile,'hand':[],'board':[],'fatigue':0,'power_used':false,'power_delay':0.0,'cooldowns':{},'play_delay':0.0,'chain':'','discount':0,'awakened':false})
  for i in range(3): draw(side)
  # A cheap creature in the opening hand keeps both sides in the match. Accepting
  # cost two avoids making the only one-cost creature mandatory in every deck.
  var opening: Array=players[side].hand
  if not opening.any(func(id): return cards[id].kind=='minion' and cards[id].cost<=OPENING_COST):
   for i in range(players[side].deck.size()):
    var id=players[side].deck[i]
    if cards[id].kind=='minion' and cards[id].cost<=OPENING_COST:
     var old=opening[0]; opening[0]=id; players[side].deck[i]=old; break
 start_turn(0)
 if realtime:
  players[1].max_mana=10
  players[1].mana=1
  draw(1)
 return events.duplicate(true)

const STARTER_EXTRAS=['bolt','barrier','meteor']
const COLLECTION_VETERAN_BONUS=200

func collectible(id: Variant) -> bool:
 return id is String and cards.has(id) and cards[id].kind!='trap' and not cards[id].get('token',false)

func starter_collection() -> Array:
 var unlocked=[]
 for id in DEFAULT_DECK+STARTER_EXTRAS:
  if not unlocked.has(id):unlocked.append(id)
 unlocked.sort()
 return unlocked

func migrate_collection(profile: Dictionary,stored: Variant) -> Array:
 var unlocked=starter_collection()
 if stored is Array:
  for old in stored:
   var id=REPLACED_CARDS.get(old,old)
   if collectible(id) and not unlocked.has(id):
    unlocked.append(id)
 elif profile.wins>0:
  unlocked=cards.keys().filter(func(id):return collectible(id))
  profile.coins+=COLLECTION_VETERAN_BONUS
 else:
  # Existing decks without wins retain the cards they already use.
  for id in profile.deck:
   if collectible(id) and not unlocked.has(id):unlocked.append(id)
 unlocked.sort()
 return unlocked

func valid_deck(deck: Array,unlocked: Variant=null) -> bool:
 if deck.size()!=DECK_SIZE: return false
 var counts={}
 for id in deck:
  if not collectible(id): return false
  if unlocked!=null and not unlocked.has(id):return false
  counts[id]=counts.get(id,0)+1
  if counts[id]>(1 if cards[id].get('legendary',false) else 2): return false
 return true

func migrate_deck(saved: Array) -> Array:
 saved=saved.map(func(id):return REPLACED_CARDS.get(id,id))
 var deck=saved.filter(func(id):return collectible(id))
 var fallback=DEFAULT_DECK.duplicate()
 for id in deck:fallback.erase(id)
 var migrated=[]
 var had_trap=false
 for id in saved:
  if collectible(id):
   migrated.append(id)
   continue
  var trap=cards.has(id) and cards[id].kind=='trap'
  if not trap and not RETIRED_CARDS.has(id):continue
  had_trap=had_trap or trap
  if fallback.is_empty():continue
  var replacement=RETIRED_CARDS.get(id,fallback[0])
  if not fallback.has(replacement):replacement=fallback[0]
  migrated.append(replacement)
  fallback.erase(replacement)
 if had_trap:
  while migrated.size()<DECK_SIZE and not fallback.is_empty():
   migrated.append(fallback.pop_front())
 return migrated

func next_card(side: int) -> String:
 var deck: Array=players[side].deck
 return '' if deck.is_empty() else deck.back()

func draw(side: int, count=1) -> void:
 var hand_limit=REALTIME_HAND_SIZE if realtime else MAX_HAND
 for i in range(count):
  if done:break
  var p=players[side]
  if realtime and (p.hand.size()>=hand_limit or p.deck.is_empty()):break
  if p.deck.is_empty():
   p.fatigue+=1
   damage({'side':side,'hero':true},int(p.fatigue),'earth',false,'fatigue')
   events.append({'kind':'fatigue','side':side,'amount':p.fatigue})
  else:
   var id=p.deck.pop_back()
   if p.hand.size()<hand_limit:
    p.hand.append(id); events.append({'kind':'draw','side':side,'id':id})
   else: events.append({'kind':'burn','side':side,'id':id})
 check_end()

func start_turn(side: int) -> void:
 active=side
 var p=players[side]
 if side==1:
  p.max_mana=mini(10,int(p.max_mana)+1)
  p.mana=p.max_mana
 elif turn==1:
  p.max_mana=10
  p.mana=1
 p.power_used=false
 for unit in p.board:
  unit.sleeping=false;unit.frozen_lock=false
  if unit.frozen>0: unit.frozen-=1; unit.attacks=0;unit.frozen_lock=true
  else: unit.attacks=2 if 'windfury' in unit.keywords else 1
 draw(side)
 events.append({'kind':'turn','side':side,'turn':turn})

func end_turn() -> Dictionary:
 if done: return failure('A partida terminou.')
 events=[]
 for unit in players[active].board:unit.frozen_lock=false
 check_end()
 if done:return success()
 turn+=1
 start_turn(1-active)
 return success()

func failure(reason: String) -> Dictionary:
 return {'ok':false,'reason':reason,'events':[]}
func success() -> Dictionary:
 check_end()
 return {'ok':true,'events':events.duplicate(true)}

func find_unit(side: int, uid: int):
 for unit in players[side].board:
  if int(unit.uid)==uid: return unit
 return null

func target_exists(target: Dictionary) -> bool:
 if not target.has('side') or int(target.side)<0 or int(target.side)>1: return false
 return target.get('hero',false) or find_unit(int(target.side),int(target.get('uid',-1)))!=null

func spellpower(side: int) -> int:
 var total=0
 for unit in players[side].board: total+=int(cards[unit.id].get('spellpower',0))
 return total

# Life that the table of this side has lost: how far it is cracked.
func lost_life(side: int) -> int:
 return maxi(0,30-int(players[side].health))

# What a damaging spell does to this target, before elements.
func spell_amount(side: int,card: Dictionary,target: Dictionary) -> int:
 var amount=int(card.get('amount',0))+spellpower(side)
 if card.has('wounded') and not target.get('hero',false):
  var unit=find_unit(int(target.side),int(target.uid))
  if unit and unit.health<unit.max_health:amount+=int(card.wounded)
 return amount

# The creatures right beside this one.
func neighbours(target: Dictionary) -> Array:
 var board: Array=players[int(target.side)].board
 var found=[]
 for i in range(board.size()):
  if board[i].uid!=int(target.get('uid',-1)):continue
  for beside in [i-1,i+1]:
   if beside>=0 and beside<board.size():found.append({'side':int(target.side),'uid':board[beside].uid})
 return found

# Living creatures that shelter the table of this side from the blows of creatures.
func table_guards(side: int) -> Array:
 return players[side].board.filter(func(unit):return unit.health>0 and cards[unit.id].has('table_guard'))

func table_guard(side: int) -> int:
 var total=0
 for unit in table_guards(side):total+=int(cards[unit.id].table_guard)
 return total

func card_cost(side: int,id: String) -> int:
 var cut=INSIGHT_DISCOUNT if players[side].get('discount',0)>0 else 0
 return maxi(0,int(cards[id].cost)-cut)

func announce(side: int,unit: Dictionary) -> void:
 events.append({'kind':'ability','side':side,'uid':unit.uid,'id':unit.id})

func stun_unit(side: int,uid: int) -> void:
 var unit=find_unit(side,uid)
 if not unit or unit.health<=0:return
 unit.delay=maxf(unit.delay,REUSE_SECONDS)
 unit.attacks=0
 events.append({'kind':'stun','target':{'side':side,'uid':uid}})

func grant_shield(side: int,unit: Dictionary) -> void:
 unit.shield=true
 events.append({'kind':'shield_gain','target':{'side':side,'uid':unit.uid}})

# The second consecutive card of an element consumes the chain.
func resonate(side: int,element: String) -> void:
 if not realtime or done:return
 var player=players[side]
 var source=canonical_element(element)
 if player.chain!=source:
  player.chain=source
  return
 player.chain=''
 events.append({'kind':'resonance','side':side,'element':source})
 match source:
  'fire':damage({'side':1-side,'hero':true},2,'fire')
  'earth':
   player.armor+=3
   events.append({'kind':'armor','side':side,'amount':3})
  'nature':heal({'side':side,'hero':true},3)
  'wind':
   player.mana=mini(10,int(player.mana)+1)
   events.append({'kind':'mana','side':side,'amount':1})
  'water':
   var board: Array=players[1-side].board.filter(func(u):return u.health>0)
   if not board.is_empty():freeze_unit(1-side,int(board[random.randi_range(0,board.size()-1)].uid))

func can_play(side: int,index: int,target: Dictionary={}) -> Dictionary:
 if done or (not realtime and side!=active): return failure('Aguarde seu turno.')
 var p=players[side]
 if index<0 or index>=p.hand.size(): return failure('Carta indisponível.')
 if realtime and p.play_delay>0:return failure('Aguarde para jogar outra carta.')
 var c=cards[p.hand[index]]
 if card_cost(side,p.hand[index])>int(p.mana): return failure('Energia insuficiente.')
 if c.kind=='trap':return failure('Carta fora do jogo.')
 if c.kind=='minion':
  if p.board.size()>=MAX_BOARD: return failure('Seu campo já tem 5 criaturas.')
  return {'ok':true}
 var rule=c.get('target','none')
 if rule!='none':
  if not target_exists(target): return failure('Arraste o feitiço até um alvo.')
  if rule.begins_with('enemy') and int(target.side)==side: return failure('Escolha um inimigo.')
  if rule.begins_with('friendly') and int(target.side)!=side: return failure('Escolha um aliado.')
  if rule.ends_with('minion') and target.get('hero',false): return failure('Escolha uma criatura.')
 if c.effect=='summon_wolves' and p.board.size()>=MAX_BOARD: return failure('Seu campo está cheio.')
 return {'ok':true}

func spawn(side: int,id: String,position = -1) -> Dictionary:
 if players[side].board.size()>=MAX_BOARD: return {}
 var c=cards[id]
 var keys=c.get('keywords',[]).duplicate()
 var unit={'delay':0.0,'entry_lock':ENTRY_LOCK_SECONDS,'uid':next_uid,'id':id,'attack':int(c.attack),'health':int(c.health),'max_health':int(c.health),'keywords':keys,'shield':'shield' in keys,'sleeping':false,'attacks':2 if 'windfury' in keys else 1,'frozen':0}
 next_uid+=1
 var board: Array=players[side].board
 if position<0 or position>=board.size(): board.append(unit)
 else: board.insert(position,unit)
 events.append({'kind':'summon','side':side,'uid':unit.uid,'id':id})
 return unit

func play(side: int,index: int,target: Dictionary={},position = -1) -> Dictionary:
 var valid=can_play(side,index,target)
 if not valid.ok: return valid
 events=[]
 var p=players[side]
 var id=p.hand[index]
 var c=cards[id]
 p.mana-=card_cost(side,id); consume_slot(p,index)
 p.discount=maxi(0,int(p.discount)-1)
 events.append({'kind':'card','side':side,'id':id})
 if c.kind=='minion':
  spawn(side,id,position)
  if c.has('battlecry'):announce(side,players[side].board.filter(func(u):return u.uid==next_uid-1)[0])
  battlecry(side,c.get('battlecry',''))
 else:
  if c.effect in ['damage','frost','aoe','blizzard','missiles','splash']:
   for unit in p.board:
    if unit.id=='apprentice' and unit.health>0:announce(side,unit)
  cast(side,c,target)
  for unit in players[side].board:
   if cards[unit.id].get('on_spell','')=='mana' and unit.health>0 and p.mana<10:
    p.mana+=1
    announce(side,unit)
    events.append({'kind':'mana','side':side,'amount':1})
 resolve_deaths()
 resonate(side,c.element)
 return success()

func battlecry(side: int,ability: String) -> void:
 match ability:
  'ping':
   var targets=enemy_targets(side)
   if not targets.is_empty(): damage(targets[random.randi_range(0,targets.size()-1)],1,'fire')
  'heal': heal({'side':side,'hero':true},3)
  'bless':
   var allies: Array=players[side].board.filter(func(u):return not u.shield and u.health>0)
   allies.sort_custom(func(a,b):return a.attack>b.attack)
   if not allies.is_empty():grant_shield(side,allies[0])
  'dragonfire':
   for target in enemy_targets(side):damage(target,2,'fire')
  'rift':damage({'side':1-side,'hero':true},1+lost_life(1-side)/5,'fire')
  'inferno':
   for unit in players[1-side].board.duplicate(): damage({'side':1-side,'uid':unit.uid},3,'fire')
  'frost_all':
   for unit in players[1-side].board: freeze_unit(1-side,int(unit.uid))
  'sap':
   if players[1-side].mana>0:
    players[1-side].mana-=1
    events.append({'kind':'sap','side':1-side,'target':{'side':1-side,'hero':true},'amount':1})
  'phalanx':
   var ranks: int=2*players[side].board.filter(func(u):return u.health>0).size()
   players[side].armor+=ranks
   events.append({'kind':'armor','side':side,'amount':ranks})
  'warcry':
   # The newest unit is the one that shouts.
   for unit in players[side].board:
    if unit.uid==next_uid-1 or unit.health<=0:continue
    unit.attack+=1
    events.append({'kind':'buff','target':{'side':side,'uid':unit.uid},'amount':1})

func cast(side: int,c: Dictionary,target: Dictionary) -> void:
 var power=spellpower(side)
 var amount=int(c.amount)
 match c.effect:
  'damage': card_damage(target,spell_amount(side,c,target),c)
  'splash':
   # The neighbours are chosen before the first one falls.
   var beside=neighbours(target)
   card_damage(target,amount+power,c)
   for other in beside:card_damage(other,int(c.spill)+power,c)
  'heal': heal(target,amount)
  'frost': card_damage(target,amount+power,c); freeze_unit(int(target.side),int(target.uid))
  'aoe','blizzard':
   for unit in players[1-side].board.duplicate():
    card_damage({'side':1-side,'uid':unit.uid},amount+power,c)
    if c.effect=='blizzard': freeze_unit(1-side,int(unit.uid))
  'armor':
   players[side].armor+=amount; events.append({'kind':'armor','side':side,'amount':amount})
  'missiles':
   for i in range(amount+power):
    if done:break
    var targets=enemy_targets(side)
    if targets.is_empty(): break
    card_damage(targets[random.randi_range(0,targets.size()-1)],1,c)
    resolve_deaths()
  'draw':
   # The realtime hand is always full, so insight makes the next cards cheaper.
   if realtime:
    players[side].discount=INSIGHT_CARDS
    events.append({'kind':'insight','side':side,'amount':INSIGHT_CARDS})
   else:draw(side,amount)
  'weaken':
   var unit=find_unit(int(target.side),int(target.uid))
   if unit: unit.attack=maxi(0,int(unit.attack)-amount); events.append({'kind':'debuff','target':target,'amount':amount})
   if realtime:stun_unit(int(target.side),int(target.uid))
   else:draw(side)
  'buff','buff_attack':
   var unit=find_unit(int(target.side),int(target.uid))
   if unit:
    if c.has('ruin'):amount+=lost_life(side)/int(c.ruin)
    unit.attack+=amount
    if c.effect=='buff': unit.max_health+=amount; unit.health+=amount
    events.append({'kind':'buff','target':target,'amount':amount,'vital':c.effect=='buff'})
  'destroy':
   var unit=find_unit(int(target.side),int(target.uid))
   if unit: unit.health=0; events.append({'kind':'destroy','target':target})
  'summon_wolves':
   spawn(side,'token_wolf'); spawn(side,'token_wolf')
  'mana':
   players[side].mana=mini(10,int(players[side].mana)+amount)
   events.append({'kind':'mana','side':side,'amount':amount})
   if c.has('armor'):
    players[side].armor+=int(c.armor)
    events.append({'kind':'armor','side':side,'amount':int(c.armor)})

func family_bonus(side: int,unit: Dictionary) -> int:
 var family=cards[unit.id].get('family','')
 if family=='' or unit.health<=0:return 0
 for ally in players[side].board:
  if ally.uid!=unit.uid and ally.health>0 and cards[ally.id].get('family','')==family:return FAMILY_ATTACK_BONUS
 return 0

func effective_attack(side: int,unit: Dictionary) -> int:
 return int(unit.attack)+family_bonus(side,unit)

static func canonical_element(element: String) -> String:
 return ELEMENT_ALIASES.get(element,element)

static func effect_style(card: Dictionary) -> String:
 return card.get('fx',card.element)

func elemental_modifier(target: Dictionary,element: String) -> int:
 if target.get('hero',false):return 0
 var unit=find_unit(int(target.side),int(target.uid))
 if not unit:return 0
 var defense=canonical_element(cards[unit.id].element)
 var source=canonical_element(element)
 if not ELEMENT_ADVANTAGE.has(source) or not ELEMENT_ADVANTAGE.has(defense):return 0
 if ELEMENT_ADVANTAGE[source]==defense:return 1
 if ELEMENT_ADVANTAGE[defense]==source:return -1
 return 0

func elemental_marker(modifier: int) -> String:
 if modifier>0:return ' ▲'
 if modifier<0:return ' ▼'
 return ''

# Project the immediate health change without spending energy, rolling RNG.
func health_preview(side: int,selection: Dictionary,target: Dictionary) -> String:
 if not target_exists(target):return ''
 var amount=0
 var healing=false
 var poison=false
 var element='fire'
 match selection.kind:
  'card':
   var index=int(selection.index)
   if not can_play(side,index,target).ok:return ''
   var card=cards[players[side].hand[index]]
   element=card.element
   match card.get('effect',''):
    'heal':
     healing=true
     amount=int(card.amount)
    'damage','frost':amount=spell_amount(side,card,target)
    'splash':amount=int(card.spill if selection.get('spill',false) else card.amount)+spellpower(side)
    'aoe','blizzard':
     if target.side==side or target.get('hero',false):return ''
     amount=int(card.amount)+spellpower(side)
    'destroy':
     return '−'+str(find_unit(target.side,target.uid).health)
    _:return ''
  'unit':
   if not can_aim(side,selection.uid,target).ok:return ''
   var unit=find_unit(side,selection.uid)
   amount=maxi(0,effective_attack(side,unit)-int(selection.get('guard',0)))
   if target.get('hero',false):amount=maxi(0,amount-table_guard(int(target.side)))
   element=cards[unit.id].element
   poison='poison' in unit.keywords
  'power':
   if side!=0 or not can_power(side,target).ok:return ''
   amount=1
  _:return ''
 var hero=target.get('hero',false)
 var victim=players[target.side] if hero else find_unit(target.side,target.uid)
 if healing:return '+'+str(mini(amount,(30 if hero else int(victim.max_health))-int(victim.health)))
 var modifier=elemental_modifier(target,element) if amount>0 else 0
 amount=maxi(0,amount+modifier)
 if not hero and victim.shield and amount>0:return 'ESCUDO'+elemental_marker(modifier)
 if hero and victim.armor>0:
  var blocked=mini(amount,victim.armor)
  var lost=mini(amount-blocked,victim.health)
  return '−%d ARM'%blocked if lost==0 else '−%d ARM · −%d PV'%[blocked,lost]
 return '−'+str(victim.health if poison and not hero and amount>0 else mini(amount,victim.health))+elemental_marker(modifier)

func card_damage(target: Dictionary,amount: int,card: Dictionary,poison=false) -> int:
 return damage(target,amount,card.element,poison,effect_style(card))

func damage(target: Dictionary,amount: int,element='earth',poison=false,fx='') -> int:
 if not target_exists(target): return 0
 amount=maxi(0,amount)
 var modifier=elemental_modifier(target,element) if amount>0 else 0
 amount=maxi(0,amount+modifier)
 var side=int(target.side)
 var actual=0
 if target.get('hero',false):
  var p=players[side]
  var block=mini(int(p.armor),amount)
  p.armor-=block; amount-=block
  actual=mini(int(p.health),amount); p.health=maxi(0,int(p.health)-amount)
  if block>0: events.append({'kind':'blocked','target':target.duplicate(),'amount':block})
 else:
  var unit=find_unit(side,int(target.uid))
  if unit.shield and amount>0:
   unit.shield=false; events.append({'kind':'shield_break','target':target.duplicate()})
   match cards[unit.id].get('on_break',''):
    'armor':
     players[side].armor+=2
     announce(side,unit)
     events.append({'kind':'armor','side':side,'amount':2})
    'rage':
     unit.attack+=2
     announce(side,unit)
     events.append({'kind':'buff','target':target.duplicate(),'amount':2})
   return 0
  actual=mini(maxi(0,int(unit.health)),amount)
  unit.health-=amount
  if poison and actual>0: unit.health=0
 if actual>0:
  var event={'kind':'damage','target':target.duplicate(),'amount':actual,'element':canonical_element(element),'modifier':modifier}
  var visual=fx if not fx.is_empty() else element
  if visual!=event.element:event.fx=visual
  events.append(event)
 elif modifier<0 and amount==0:
  events.append({'kind':'element_resist','target':target.duplicate(),'amount':0,'element':canonical_element(element),'modifier':modifier})
 return actual

func heal(target: Dictionary,amount: int,drained_from: Dictionary={}) -> int:
 if not target_exists(target): return 0
 var actual=0
 if target.get('hero',false):
  var p=players[int(target.side)]
  if p.health<=0:return 0
  actual=mini(maxi(0,amount),30-int(p.health)); p.health+=actual
 else:
  var unit=find_unit(int(target.side),int(target.uid))
  actual=mini(maxi(0,amount),int(unit.max_health)-int(unit.health)); unit.health+=actual
 if actual>0:
  var event={'kind':'heal','target':target.duplicate(),'amount':actual}
  if not drained_from.is_empty():event.drained_from=drained_from.duplicate()
  events.append(event)
 return actual

func freeze_unit(side: int,uid: int) -> void:
 var unit=find_unit(side,uid)
 if unit and unit.health>0:
  unit.delay=REUSE_SECONDS
  unit.frozen=1; unit.attacks=0
  events.append({'kind':'freeze','target':{'side':side,'uid':uid}})

func resolve_deaths() -> void:
 for iteration in range(20):
  var dead=[]
  for side in range(2):
   for unit in players[side].board.duplicate():
    if int(unit.health)<=0:
     players[side].board.erase(unit)
     dead.append({'side':side,'unit':unit})
     events.append({'kind':'death','side':side,'uid':unit.uid,'id':unit.id})
  if dead.is_empty(): break
  for entry in dead:
   var side=int(entry.side)
   var death=cards[entry.unit.id].get('deathrattle','')
   match death:
    'skeletons':
     if players[side].board.size()<MAX_BOARD:announce(side,entry.unit)
     spawn(side,'token_skeleton'); spawn(side,'token_skeleton')
    'spark':
     var targets=enemy_targets(side)
     if not targets.is_empty():
      announce(side,entry.unit)
      damage(targets[random.randi_range(0,targets.size()-1)],1,'fire')
    'rebirth':
     heal({'side':side,'hero':true},5)
     if not entry.unit.get('reborn',false):
      var reborn=spawn(side,entry.unit.id)
      if not reborn.is_empty():
       reborn.reborn=true
       reborn.health=2
       announce(side,reborn)
 check_end()

func attack_readiness(side: int,uid: int) -> Dictionary:
 if done or (not realtime and side!=active): return failure('Aguarde seu turno.')
 var attacker=find_unit(side,uid)
 if not attacker or attacker.health<=0: return failure('Criatura indisponível.')
 if realtime and attacker.attacks<=0:return failure('Criatura recarregando.')
 if attacker.attacks<=0: return failure('Esta criatura já atacou ou está congelada.')
 if effective_attack(side,attacker)<=0: return failure('Esta criatura não tem ataque.')
 return {'ok':true}

func can_attack(side: int,uid: int,target: Dictionary) -> Dictionary:
 var ready=attack_readiness(side,uid)
 if not ready.ok:return ready
 if not target_exists(target) or int(target.side)==side:return failure('Escolha um inimigo.')
 var enemy=players[int(target.side)] if target.get('hero',false) else find_unit(int(target.side),int(target.uid))
 if enemy.health<=0:return failure('Alvo indisponível.')
 return {'ok':true}

# In real time a creature takes its order a moment before it is ready.
const PREPARE_SECONDS=1.5
func aim_readiness(side: int,uid: int) -> Dictionary:
 var ready=attack_readiness(side,uid)
 if ready.ok or done or not realtime:return ready
 var unit=find_unit(side,uid)
 if unit and unit.health>0 and unit.attacks<=0 and unit.delay>0 and unit.delay<=PREPARE_SECONDS and effective_attack(side,unit)>0:return {'ok':true,'wait':float(unit.delay)}
 return ready

func can_aim(side: int,uid: int,target: Dictionary) -> Dictionary:
 var ready=aim_readiness(side,uid)
 if not ready.ok:return ready
 if not target_exists(target) or int(target.side)==side:return failure('Escolha um inimigo.')
 var enemy=players[int(target.side)] if target.get('hero',false) else find_unit(int(target.side),int(target.uid))
 if enemy.health<=0:return failure('Alvo indisponível.')
 return ready

# What the attacker itself will suffer: {'text','lethal'}, or empty when nothing comes back.
func counter_preview(side: int,uid: int,target: Dictionary) -> Dictionary:
 if target.get('hero',false) or not can_aim(side,uid,target).ok:return {}
 var unit=find_unit(side,uid)
 var foe=find_unit(int(target.side),int(target.uid))
 if cards[unit.id].get('ambush',false):return {'text':'SEM REVIDE','lethal':false}
 var amount=effective_attack(int(target.side),foe)
 if amount<=0:return {'text':'SEM REVIDE','lethal':false}
 var modifier=elemental_modifier({'side':side,'uid':uid},cards[foe.id].element)
 amount=maxi(0,amount+modifier)
 if amount==0:return {'text':'RESISTE','lethal':false}
 if unit.shield:return {'text':'ESCUDO','lethal':false}
 var lost=int(unit.health) if 'poison' in foe.keywords else mini(amount,int(unit.health))
 return {'text':'−'+str(lost),'lethal':lost>=int(unit.health)}

func phase() -> int:
 return 2 if elapsed>=STORM_SECONDS else 1 if elapsed>=SURGE_SECONDS else 0

func energy_seconds() -> float:
 return ENERGY_STEPS[phase()]

# Returns what the clock brought: '', 'surge', 'storm' or 'strike'.
func advance_clock(delta: float) -> String:
 if done or not realtime:return ''
 var earlier=phase()
 elapsed+=delta
 if phase()!=earlier:return 'surge' if phase()==1 else 'storm'
 if earlier<2:return ''
 storm_left-=delta
 if storm_left>0:return ''
 storm_left+=STORM_STEP
 return 'strike'

# One point stronger each time. The weaker hero is hit first, so that a storm that would
# end both gives the match to whoever is ahead; only a perfect tie is a draw.
func storm_strike() -> Dictionary:
 if done:return failure('A partida terminou.')
 events=[]
 storm_strikes+=1
 var left=players.map(func(p):return int(p.health)+int(p.armor))
 var order=[0,1] if left[0]<=left[1] else [1,0]
 for side in order:
  if left[0]!=left[1] and players[order[0]].health<=0:break
  damage({'side':side,'hero':true},storm_strikes,'wind',false,'storm')
 return success()

func awakening(side: int) -> Dictionary:
 return HERO_AWAKENING if side==0 else AWAKENINGS[opponent] if opponent>=0 else {}

func awakening_due(side: int) -> bool:
 if done or not realtime or players.size()!=2:return false
 var p=players[side]
 return not p.awakened and p.health>0 and p.health<=AWAKEN_HEALTH and not awakening(side).is_empty()

func awaken(side: int) -> Dictionary:
 if not awakening_due(side):return failure('Despertar indisponível.')
 events=[]
 var p=players[side]
 var foe=players[1-side]
 p.awakened=true
 var alive: Array=p.board.filter(func(u):return u.health>0)
 match awakening(side).key:
  'elyra':
   p.mana=mini(10,int(p.mana)+2)
   events.append({'kind':'mana','side':side,'amount':2})
   gain_armor(side,3)
  'brasa':
   for unit in foe.board.duplicate():damage({'side':1-side,'uid':unit.uid},2,'fire')
  'musgar':
   heal({'side':side,'hero':true},5)
   for unit in alive:
    unit.attack+=1;unit.max_health+=1;unit.health+=1
    events.append({'kind':'buff','target':{'side':side,'uid':unit.uid},'amount':1,'vital':true})
  'granito':
   gain_armor(side,6)
   var bare: Array=alive.filter(func(u):return not u.shield)
   bare.sort_custom(func(a,b):return a.attack>b.attack)
   if not bare.is_empty():grant_shield(side,bare[0])
  'zefira':
   p.mana=mini(10,int(p.mana)+3)
   events.append({'kind':'mana','side':side,'amount':3})
   for unit in alive:
    unit.delay=0.0;unit.frozen=0;unit.sleeping=false
    unit.attacks=2 if 'windfury' in unit.keywords else 1
    events.append({'kind':'haste','target':{'side':side,'uid':unit.uid}})
  'nevia':
   var strong: Array=foe.board.filter(func(u):return u.health>0)
   strong.sort_custom(func(a,b):return a.attack>b.attack)
   for unit in strong.slice(0,2):
    damage({'side':1-side,'uid':unit.uid},2,'water',false,'ice')
    freeze_unit(1-side,int(unit.uid))
   gain_armor(side,4)
  'malgruk':
   # The pact frightens but never ends a match by itself.
   heal({'side':side,'hero':true},damage({'side':1-side,'hero':true},mini(2,int(foe.health)+int(foe.armor)-1),'earth',false,'dark'),{'side':1-side,'hero':true})
   spawn(side,'token_skeleton');spawn(side,'token_skeleton')
 resolve_deaths()
 return success()

func gain_armor(side: int,amount: int) -> void:
 players[side].armor+=amount
 events.append({'kind':'armor','side':side,'amount':amount})

# guard: points that a timely defence takes from the blow.
func attack(side: int,uid: int,target: Dictionary,guard=0,perfect=false) -> Dictionary:
 var valid=can_attack(side,uid,target)
 if not valid.ok: return valid
 events=[]
 var attacker=find_unit(side,uid)
 attacker.attacks-=1
 if realtime and attacker.attacks==0:attacker.delay=REUSE_SECONDS
 if 'windfury' in attacker.keywords and attacker.attacks==0:announce(side,attacker)
 var attacker_target={'side':side,'uid':uid}
 var retaliation=0
 var defender=null
 if not target.get('hero',false):
  defender=find_unit(int(target.side),int(target.uid)); retaliation=effective_attack(int(target.side),defender)
 var card=cards[attacker.id]
 var ambush: bool=card.get('ambush',false)
 if ambush and defender:announce(side,attacker)
 var strength=effective_attack(side,attacker)
 if guard>0:
  events.append({'kind':'guard','target':target.duplicate(),'amount':mini(guard,strength),'perfect':perfect})
  strength=maxi(0,strength-guard)
 var sheltered: int=table_guard(int(target.side)) if target.get('hero',false) and strength>0 else 0
 strength=maxi(0,strength-sheltered)
 var dealt=card_damage(target,strength,cards[attacker.id],'poison' in attacker.keywords)
 if sheltered>0:
  for unit in table_guards(int(target.side)):announce(int(target.side),unit)
 if defender and dealt>0 and 'poison' in attacker.keywords:announce(side,attacker)
 if 'lifesteal' in attacker.keywords: heal({'side':side,'hero':true},dealt,target)
 if defender and not ambush:
  var returned=card_damage(attacker_target,retaliation,cards[defender.id],'poison' in defender.keywords)
  if returned>0 and 'poison' in defender.keywords:announce(int(target.side),defender)
  if 'lifesteal' in defender.keywords: heal({'side':int(target.side),'hero':true},returned,attacker_target)
 attack_ability(side,attacker,defender,target)
 events.append({'kind':'attack','side':side,'uid':uid,'target':target.duplicate()})
 resolve_deaths()
 return success()

func attack_ability(side: int,attacker: Dictionary,defender: Variant,target: Dictionary) -> void:
 var card=cards[attacker.id]
 match card.get('on_attack',''):
  'regrow':
   if attacker.health>0 and heal({'side':side,'uid':attacker.uid},2)>0:announce(side,attacker)
  'stun':
   if defender and defender.health>0:
    announce(side,attacker)
    stun_unit(int(target.side),int(defender.uid))
  'thunder':
   var others: Array=players[1-side].board.filter(func(u):return u.health>0 and u.uid!=target.get('uid',-1))
   if not others.is_empty():announce(side,attacker)
   for unit in others:damage({'side':1-side,'uid':unit.uid},1,card.element,false,'lightning')
 if card.get('on_kill','')=='grow' and defender and defender.health<=0 and attacker.health>0:
  attacker.attack+=1
  attacker.max_health+=1
  attacker.health+=1
  announce(side,attacker)
  events.append({'kind':'buff','target':{'side':side,'uid':attacker.uid},'amount':1,'vital':true})

const SOLAR_COST=10

func solar_ready() -> bool:
 return not done and (realtime or active==0) and players[0].mana>=SOLAR_COST

func solar_flare() -> Dictionary:
 if not solar_ready():return failure('Aguarde sua vez e carregue 10 de energia.')
 events=[]
 players[0].mana-=SOLAR_COST
 damage({'side':1,'hero':true},6,'fire')
 players[0].armor+=4
 events.append({'kind':'armor','side':0,'target':{'side':0,'hero':true},'amount':4})
 return success()

# The player gives up: the normal end check records the defeat.
func surrender() -> void:
 if done or players.size()!=2:return
 players[0].health=0
 check_end()

func can_power(side: int,target: Dictionary={}) -> Dictionary:
 if done or (not realtime and side!=active): return failure('Aguarde seu turno.')
 var p=players[side]
 if p.power_used: return failure('Poder recarregando.')
 if p.mana<2: return failure('O poder custa 2 de energia.')
 if side==0 and (not target_exists(target) or int(target.side)==side): return failure('Arraste o poder até um inimigo.')
 if side==1 and p.board.size()>=MAX_BOARD: return failure('Campo cheio.')
 return {'ok':true}

func power(side: int,target: Dictionary={}) -> Dictionary:
 var valid=can_power(side,target)
 if not valid.ok: return valid
 events=[]
 players[side].mana-=2; players[side].power_used=true;players[side].power_delay=REUSE_SECONDS
 if side==0: damage(target,1,'fire')
 else: spawn(side,RIVAL_POWER_CARD)
 events.append({'kind':'power','side':side})
 resolve_deaths()
 return success()

func enemy_targets(side: int) -> Array:
 var result=[]
 for unit in players[1-side].board:
  if unit.health>0: result.append({'side':1-side,'uid':unit.uid})
 if players[1-side].health>0: result.append({'side':1-side,'hero':true})
 return result

func check_end() -> void:
 if players.size()!=2: return
 if players[0].health<=0 or players[1].health<=0:
  done=true
  outcome='draw' if players[0].health<=0 and players[1].health<=0 else 'win' if players[1].health<=0 else 'lose'

func ai_target(c: Dictionary) -> Dictionary:
 var rule=c.get('target','none')
 if rule=='none': return {}
 if rule.begins_with('friendly'):
  if rule=='friendly' and players[1].health<26: return {'side':1,'hero':true}
  var allies=players[1].board.duplicate()
  allies.sort_custom(func(a,b): return a.attack>b.attack)
  for unit in allies:
   if c.effect!='heal' or unit.health<unit.max_health: return {'side':1,'uid':unit.uid}
  return {}
 var enemies=players[0].board.duplicate()
 enemies.sort_custom(func(a,b): return a.attack>b.attack)
 if rule=='enemy' and (spell_amount(1,c,{'side':0,'hero':true})>=int(players[0].health)+int(players[0].armor) or ai_level==2):
  return {'side':0,'hero':true}
 for unit in enemies:
  if c.effect in ['destroy','weaken','frost'] or spell_amount(1,c,{'side':0,'uid':unit.uid})>=int(unit.health): return {'side':0,'uid':unit.uid}
 if rule=='enemy': return {'side':0,'hero':true}
 if not enemies.is_empty(): return {'side':0,'uid':enemies[0].uid}
 return {}

# With the board under control, the rival holds its energy for a big card that is close.
const AI_SAVE_COST=5
const AI_SAVE_REACH=3
func ai_saving() -> bool:
 if not realtime:return false
 var rival=players[1]
 var mine=0
 var theirs=0
 for unit in rival.board:mine+=int(unit.attack)
 for unit in players[0].board:theirs+=int(unit.attack)
 if rival.board.size()<players[0].board.size() or mine<theirs or rival.health<=theirs*2:return false
 for id in rival.hand:
  var cost=card_cost(1,id)
  if cost<AI_SAVE_COST or cost<=rival.mana or cost>rival.mana+AI_SAVE_REACH:continue
  if cards[id].kind=='minion' and rival.board.size()<MAX_BOARD:return true
  if cards[id].get('effect','') in ['aoe','blizzard'] and players[0].board.size()>=2:return true
 return false

func ai_play(locked=Callable(),locked_card=Callable()) -> Dictionary:
 if realtime and players[1].play_delay>0:return {}
 var best={}; var score=-1000.0
 for i in range(players[1].hand.size()):
  if locked_card.is_valid() and locked_card.call(1,i):continue
  var c=cards[players[1].hand[i]]
  var target=ai_target(c)
  if locked.is_valid() and locked.call(target):continue
  if not can_play(1,i,target).ok: continue
  var value=float(c.cost)*2
  if c.kind=='minion': value+=float(c.attack)+float(c.health)*0.8
  elif c.effect in ['aoe','blizzard']:
   if players[0].board.is_empty() or (realtime and players[0].board.size()<2): continue
   value+=players[0].board.size()*3
  elif c.effect=='heal':
   if target.is_empty(): continue
   value+=4
  elif c.effect=='draw':
   if (players[1].discount>0) if realtime else (players[1].hand.size()>=MAX_HAND): continue
   value+=3
  elif c.effect=='armor':
   if players[1].health>23: value-=8
  elif c.effect=='mana':
   if players[1].mana>=10: continue
  else: value+=3
  if realtime and players[1].chain==canonical_element(c.element):value+=3
  if value>score: score=value; best={'kind':'play','index':i,'target':target}
 return best

func ai_attack(locked=Callable()) -> Dictionary:
 var best={}; var best_score=-1000.0
 for unit in players[1].board:
  if locked.is_valid() and locked.call({'side':1,'uid':unit.uid}):continue
  var attack_value=effective_attack(1,unit)
  for target in enemy_targets(1):
   if locked.is_valid() and locked.call(target):continue
   if not can_attack(1,int(unit.uid),target).ok: continue
   var score=float(attack_value)*0.5
   if target.get('hero',false): score+=10000 if attack_value-table_guard(0)>=players[0].health+players[0].armor else AI_LEVELS[ai_level].hero_bonus
   else:
    var enemy=find_unit(0,int(target.uid))
    var outgoing=maxi(0,attack_value+elemental_modifier(target,cards[unit.id].element))
    var incoming=0 if cards[unit.id].get('ambush',false) else effective_attack(0,enemy)
    if incoming>0:incoming=maxi(0,incoming+elemental_modifier({'side':1,'uid':unit.uid},cards[enemy.id].element))
    if not enemy.shield and outgoing>0 and (outgoing>=enemy.health or 'poison' in unit.keywords): score+=int(cards[enemy.id].cost)*3+4
    if not unit.shield and incoming>0 and (incoming>=unit.health or 'poison' in enemy.keywords): score-=int(cards[unit.id].cost)*2
   if score>best_score: best_score=score; best={'kind':'attack','uid':unit.uid,'target':target}
 return best
