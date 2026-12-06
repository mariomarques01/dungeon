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
 {'name':'Fácil','interval':4.5,'hero_bonus':0,'trap_slots':0},
 {'name':'Normal','interval':3.0,'hero_bonus':3,'trap_slots':1},
 {'name':'Difícil','interval':2.0,'hero_bonus':24,'trap_slots':2},
]
const DEFAULT_AI_LEVEL=1
var ai_level=DEFAULT_AI_LEVEL
var realtime=false
const MAX_HAND=5
const DECK_SIZE=30
const DEFAULT_DECK=['ember_spark','ember_spark','stoneguard','stoneguard','wolf','wolf','apprentice','apprentice','drake','drake','familiar','familiar','dryad','dryad','panther','panther','beetle','beetle','serpent','serpent','fireball','fireball','frost','frost','healing','healing','wisdom','wisdom','treant','dragon']
const RIVAL_POWER_CARD='token_pebble'
const RETIRED_CARDS={'scout':'ember_spark','shieldbearer':'familiar','orc':'serpent','skeleton':'ember_spark'}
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


func can_equip_support(slot: int,index: int,side=0) -> Dictionary:
 if done or (not realtime and active!=side):return failure('Aguarde sua vez.')
 var supports: Array=players[side].supports
 if slot<0 or slot>=supports.size():return failure('Escolha uma casa dourada.')
 var player=players[side]
 if index<0 or index>=player.hand.size():return failure('Carta indisponível.')
 if realtime and player.play_delay>0:return failure('Aguarde para jogar outra carta.')
 var card=cards[player.hand[index]]
 if player.mana<int(card.cost):return failure('Energia insuficiente.')
 if card.kind=='trap' and supports[slot].get('trap','')!='':return failure('Já há uma armadilha armada neste apoio.')
 return {'ok':true}

func equip_support(slot: int,index: int,side=0) -> Dictionary:
 var valid=can_equip_support(slot,index,side)
 if not valid.ok:return valid
 var player=players[side]
 var id=player.hand[index]
 var card=cards[id]
 player.mana-=int(card.cost)
 consume_slot(player,index)
 if card.kind=='trap':player.supports[slot].trap=id
 else:player.supports[slot].id=id
 return {'ok':true,'trap':card.kind=='trap'}

func trigger_traps(side: int,trigger: String,context: Dictionary={}) -> void:
 var hero={'side':side,'hero':true}
 for slot in range(players[side].supports.size()):
  var support=players[side].supports[slot]
  var id=support.get('trap','')
  if id=='':continue
  var card=cards[id]
  if card.trigger!=trigger:continue
  if trigger=='low_health' and not (context.before>=int(card.threshold) and context.after<int(card.threshold)):continue
  support.trap=''
  events.append({'kind':'trap_reveal','side':side,'slot':slot,'id':id,'element':card.element})
  var amount=int(card.amount)
  match card.effect:
   'armor':
    players[side].armor+=amount
    events.append({'kind':'armor','side':side,'target':hero,'amount':amount})
   'heal':heal(hero,amount)
   'damage_attacker':card_damage(context.attacker,amount,card)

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

func support_strength(id: String) -> int:
 return clampi(ceili(float(cards[id].cost)/2),1,4)

func choose_rival_support(locked=Callable()) -> void:
 var rival=players[1]
 var difficulty: Dictionary=AI_LEVELS[ai_level]
 var armed_traps=rival.supports.filter(func(slot):return slot.trap!='').size()
 if rival.board.is_empty() and turn<=2:return
 for slot in range(2):
  var support=rival.supports[slot]
  support.defense=rival.health<14 or (ai_level!=2 and slot==1 and players[0].health>10)
  var best=-1
  var arming_trap=false
  for i in range(rival.hand.size()):
   if locked.is_valid() and locked.call(1,i):continue
   var id=rival.hand[i]
   if cards[id].kind=='trap':
    if armed_traps<difficulty.trap_slots and can_equip_support(slot,i,1).ok:
     if not arming_trap or trap_priority(id)>trap_priority(rival.hand[best]):
      best=i
      arming_trap=true
   elif not arming_trap and support.id=='' and can_equip_support(slot,i,1).ok:
    if best<0 or support_strength(id)>support_strength(rival.hand[best]):best=i
  if best>=0 and equip_support(slot,best,1).ok and arming_trap:armed_traps+=1

func trap_priority(id: String) -> int:
 var card=cards[id]
 if card.trigger=='attacked':return 3
 if card.trigger=='low_health' and players[1].health>=card.threshold:return 2
 if card.trigger=='enemy_spell':return 1
 return 0

const OPPONENTS=[
 {'name':'Brasa','portrait':'drake','element':'Fogo','min':0,'cards':['firelord','meteor','demon'],'tip':'Espalhe as invocações para resistir ao dano em área.'},
 {'name':'Musgár','portrait':'treant','element':'Natureza','min':30,'cards':['pack','roots','blessing'],'tip':'Use feitiços para enfraquecer as criaturas do bosque.'},
 {'name':'Granito','portrait':'golem','element':'Terra','min':60,'cards':['golem','knight','barrier'],'tip':'Quebre os escudos com golpes baratos antes dos mais fortes.'},
 {'name':'Zéfira','portrait':'gryphon','element':'Vento','min':90,'cards':['gryphon','bolt','thunderstorm'],'tip':'Pressione cedo, antes que as magias em área cheguem.'},
 {'name':'Névia','portrait':'wyrm','element':'Água','min':120,'cards':['wyrm','blizzard','frostling'],'tip':'Guarde criaturas na mão para repor o campo após o gelo.'},
 {'name':'Malgruk','portrait':'necro','element':'Sombras','min':150,'cards':['necro','vortex','phoenix'],'tip':'Considere as fichas invocadas antes de derrotar o necromante.'},
]

func opponent_index(trophies: int) -> int:
 for i in range(OPPONENTS.size()-1,-1,-1):
  if trophies>=OPPONENTS[i].min:return i
 return 0

func rival_deck(opponent: int=-1) -> Array:
 var deck=DEFAULT_DECK.duplicate()
 if AI_LEVELS[ai_level].trap_slots>=1:
  deck[deck.find('healing')]='trap_spikes'
  deck[deck.find('wisdom')]='trap_embers'
 if AI_LEVELS[ai_level].trap_slots>=2:
  deck[deck.find('dryad')]='trap_runes'
  deck[deck.find('beetle')]='trap_bulwark'
 if opponent>=0 and opponent<OPPONENTS.size():
  var themed: Array=OPPONENTS[opponent].cards
  var slot=4
  for id in themed:
   var limit=1 if cards[id].get('legendary',false) else 2
   for copy in range(limit-deck.count(id)):
    deck[slot]=id
    slot+=1
 return deck

func resolve_supports(side: int) -> void:
 for slot in range(2):
  var support=players[side].supports[slot]
  if support.id=='':continue
  var amount=support_strength(support.id)
  var target={'side':side if support.defense else 1-side,'hero':true}
  events.append({'kind':'support','slot':slot,'side':side,'id':support.id,'target':target,'defense':support.defense,'element':cards[support.id].element})
  if support.defense:
   players[side].armor+=amount
   events.append({'kind':'armor','side':side,'target':target,'amount':amount})
  else:
   card_damage(target,amount,cards[support.id])

func start(deck: Array, enemy_deck: Array=[], random_seed = -1, live=false) -> Array:
 realtime=live
 if random_seed>=0: random.seed=random_seed
 players=[]; active=0; turn=1; done=false; outcome=''; next_uid=1; events=[]
 for side in range(2):
  var chosen=deck if side==0 else enemy_deck if not enemy_deck.is_empty() else DEFAULT_DECK
  var pile=chosen.duplicate()
  for i in range(pile.size()-1,0,-1):
   var j=random.randi_range(0,i)
   var swap=pile[i]; pile[i]=pile[j]; pile[j]=swap
  players.append({'supports':[{'id':'','trap':'','defense':false},{'id':'','trap':'','defense':true}],'health':30,'armor':0,'mana':0,'max_mana':0,'deck':pile,'hand':[],'board':[],'fatigue':0,'power_used':false,'power_delay':0.0,'cooldowns':{},'play_delay':0.0})
  for i in range(3): draw(side)
  # An opening one-cost creature keeps the first match interactive for both sides.
  var opening: Array=players[side].hand
  if not opening.any(func(id): return cards[id].kind=='minion' and cards[id].cost==1):
   for i in range(players[side].deck.size()):
    var id=players[side].deck[i]
    if cards[id].kind=='minion' and cards[id].cost==1:
     var old=opening[0]; opening[0]=id; players[side].deck[i]=old; break
 start_turn(0)
 if realtime:
  players[1].max_mana=10
  players[1].mana=1
  draw(1)
 return events.duplicate(true)

const STARTER_EXTRAS=['bolt','barrier','meteor','trap_bulwark']
const COLLECTION_VETERAN_BONUS=200

func starter_collection() -> Array:
 var unlocked=[]
 for id in DEFAULT_DECK+STARTER_EXTRAS:
  if not unlocked.has(id):unlocked.append(id)
 unlocked.sort()
 return unlocked

func migrate_collection(profile: Dictionary,stored: Variant) -> Array:
 var unlocked=starter_collection()
 if stored is Array:
  for id in stored:
   if id is String and cards.has(id) and not cards[id].get('token',false) and not unlocked.has(id):
    unlocked.append(id)
 elif profile.wins>0:
  unlocked=cards.keys().filter(func(id):return not cards[id].get('token',false))
  profile.coins+=COLLECTION_VETERAN_BONUS
 else:
  # Existing decks without wins retain the cards they already use.
  for id in profile.deck:
   if cards.has(id) and not unlocked.has(id):unlocked.append(id)
 unlocked.sort()
 return unlocked

func valid_deck(deck: Array,unlocked: Variant=null) -> bool:
 if deck.size()!=DECK_SIZE: return false
 var counts={}
 for id in deck:
  if not cards.has(id) or cards[id].get('token',false): return false
  if unlocked!=null and not unlocked.has(id):return false
  counts[id]=counts.get(id,0)+1
  if counts[id]>(1 if cards[id].get('legendary',false) else 2): return false
 return true

func migrate_deck(saved: Array) -> Array:
 var deck=saved.filter(func(id):return id is String and cards.has(id) and not cards[id].get('token',false))
 var fallback=DEFAULT_DECK.duplicate()
 for id in deck:fallback.erase(id)
 # Retain valid copies first, then replace retired cards within the same deck size.
 for id in saved:
  if not RETIRED_CARDS.has(id) or deck.size()>=DECK_SIZE:continue
  var replacement=RETIRED_CARDS[id]
  if deck.count(replacement)>=2:
   if fallback.is_empty():break
   replacement=fallback[0]
  deck.append(replacement)
  fallback.erase(replacement)
 return deck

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
 resolve_supports(active)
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

func can_play(side: int,index: int,target: Dictionary={}) -> Dictionary:
 if done or (not realtime and side!=active): return failure('Aguarde seu turno.')
 var p=players[side]
 if index<0 or index>=p.hand.size(): return failure('Carta indisponível.')
 if realtime and p.play_delay>0:return failure('Aguarde para jogar outra carta.')
 var c=cards[p.hand[index]]
 if int(c.cost)>int(p.mana): return failure('Energia insuficiente.')
 if c.kind=='trap':return failure('Arme a armadilha em uma casa dourada.')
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
 p.mana-=int(c.cost); consume_slot(p,index)
 events.append({'kind':'card','side':side,'id':id})
 if c.kind=='minion':
  spawn(side,id,position)
  battlecry(side,c.get('battlecry',''))
 else:
  trigger_traps(1-side,'enemy_spell')
  cast(side,c,target)
 resolve_deaths()
 return success()

func battlecry(side: int,ability: String) -> void:
 match ability:
  'ping':
   var targets=enemy_targets(side)
   if not targets.is_empty(): damage(targets[random.randi_range(0,targets.size()-1)],1,'fire')
  'heal': heal({'side':side,'hero':true},3)
  'blast','inferno':
   for unit in players[1-side].board.duplicate(): damage({'side':1-side,'uid':unit.uid},3 if ability=='inferno' else 2,'fire')
  'freeze':
   var board: Array=players[1-side].board
   if not board.is_empty(): freeze_unit(1-side,int(board[random.randi_range(0,board.size()-1)].uid))
  'frost_all':
   for unit in players[1-side].board: freeze_unit(1-side,int(unit.uid))

func cast(side: int,c: Dictionary,target: Dictionary) -> void:
 var power=spellpower(side)
 var amount=int(c.amount)
 match c.effect:
  'damage': card_damage(target,amount+power,c)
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
  'draw': draw(side,amount)
  'weaken':
   var unit=find_unit(int(target.side),int(target.uid))
   if unit: unit.attack=maxi(0,int(unit.attack)-amount); events.append({'kind':'debuff','target':target,'amount':amount})
   draw(side)
  'buff','buff_attack':
   var unit=find_unit(int(target.side),int(target.uid))
   if unit:
    unit.attack+=amount
    if c.effect=='buff': unit.max_health+=amount; unit.health+=amount
    events.append({'kind':'buff','target':target,'amount':amount})
  'destroy':
   var unit=find_unit(int(target.side),int(target.uid))
   if unit: unit.health=0; events.append({'kind':'destroy','target':target})
  'summon_wolves':
   spawn(side,'token_wolf'); spawn(side,'token_wolf')
  'mana':
   players[side].mana=mini(10,int(players[side].mana)+amount)
   events.append({'kind':'mana','side':side,'amount':amount})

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

# Project the immediate health change without spending energy, rolling RNG or revealing traps.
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
    'damage','frost':amount=int(card.amount)+spellpower(side)
    'aoe','blizzard':
     if target.side==side or target.get('hero',false):return ''
     amount=int(card.amount)+spellpower(side)
    'destroy':
     return '−'+str(find_unit(target.side,target.uid).health)
    _:return ''
  'unit':
   if not can_attack(side,selection.uid,target).ok:return ''
   var unit=find_unit(side,selection.uid)
   amount=effective_attack(side,unit)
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
 var previous_health=0
 if target.get('hero',false):
  var p=players[side]
  previous_health=int(p.health)
  var block=mini(int(p.armor),amount)
  p.armor-=block; amount-=block
  actual=mini(int(p.health),amount); p.health=maxi(0,int(p.health)-amount)
  if block>0: events.append({'kind':'blocked','target':target.duplicate(),'amount':block})
 else:
  var unit=find_unit(side,int(target.uid))
  if unit.shield and amount>0:
   unit.shield=false; events.append({'kind':'shield_break','target':target.duplicate()}); return 0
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
 if target.get('hero',false) and actual>0 and players[side].health>0:
  trigger_traps(side,'low_health',{'before':previous_health,'after':players[side].health})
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
 if unit:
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
    'skeletons': spawn(side,'token_skeleton'); spawn(side,'token_skeleton')
    'heal': heal({'side':side,'hero':true},5)
 check_end()

func can_attack(side: int,uid: int,target: Dictionary) -> Dictionary:
 if done or (not realtime and side!=active): return failure('Aguarde seu turno.')
 var attacker=find_unit(side,uid)
 if not attacker: return failure('Criatura indisponível.')
 if realtime and attacker.attacks<=0:return failure('Criatura recarregando.')
 if attacker.attacks<=0: return failure('Esta criatura já atacou ou está congelada.')
 if effective_attack(side,attacker)<=0: return failure('Esta criatura não tem ataque.')
 if not target_exists(target) or int(target.side)==side: return failure('Arraste até um inimigo.')
 return {'ok':true}

func auto_target(side: int,uid: int) -> Dictionary:
 var attacker=find_unit(side,uid)
 if not attacker or done:return {}
 var enemy=1-side
 var hero={'side':enemy,'hero':true}
 var lethal={}
 var attack_value=effective_attack(side,attacker)
 var element=cards[attacker.id].element
 for unit in players[enemy].board:
  var target={'side':enemy,'uid':unit.uid}
  if not can_attack(side,uid,target).ok:continue
  var damage_amount=maxi(0,attack_value+elemental_modifier(target,element))
  if lethal.is_empty() and not unit.shield and damage_amount>0 and (damage_amount>=unit.health or 'poison' in attacker.keywords):
   lethal=target
 if not lethal.is_empty():return lethal
 return hero if can_attack(side,uid,hero).ok else {}

func attack(side: int,uid: int,target: Dictionary) -> Dictionary:
 var valid=can_attack(side,uid,target)
 if not valid.ok: return valid
 events=[]
 var attacker=find_unit(side,uid)
 attacker.attacks-=1
 if realtime and attacker.attacks==0:attacker.delay=REUSE_SECONDS
 var attacker_target={'side':side,'uid':uid}
 trigger_traps(int(target.side),'attacked',{'attacker':attacker_target})
 if attacker.health<=0:
  resolve_deaths()
  return success()
 var retaliation=0
 var defender=null
 if not target.get('hero',false):
  defender=find_unit(int(target.side),int(target.uid)); retaliation=effective_attack(int(target.side),defender)
 var dealt=card_damage(target,effective_attack(side,attacker),cards[attacker.id],'poison' in attacker.keywords)
 if 'lifesteal' in attacker.keywords: heal({'side':side,'hero':true},dealt,target)
 if defender:
  var returned=card_damage(attacker_target,retaliation,cards[defender.id],'poison' in defender.keywords)
  if 'lifesteal' in defender.keywords: heal({'side':int(target.side),'hero':true},returned,attacker_target)
 events.append({'kind':'attack','side':side,'uid':uid,'target':target.duplicate()})
 resolve_deaths()
 return success()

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
 if rule=='enemy' and (int(c.get('amount',0))+spellpower(1)>=int(players[0].health)+int(players[0].armor) or ai_level==2):
  return {'side':0,'hero':true}
 for unit in enemies:
  if c.effect in ['destroy','weaken','frost'] or int(c.get('amount',0))+spellpower(1)>=int(unit.health): return {'side':0,'uid':unit.uid}
 if rule=='enemy': return {'side':0,'hero':true}
 if not enemies.is_empty(): return {'side':0,'uid':enemies[0].uid}
 return {}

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
   if players[0].board.is_empty(): continue
   value+=players[0].board.size()*3
  elif c.effect=='heal':
   if target.is_empty(): continue
   value+=4
  elif c.effect=='draw':
   if players[1].hand.size()>=MAX_HAND: continue
   value+=3
  elif c.effect=='armor':
   if players[1].health>23: value-=8
  elif c.effect=='mana':
   if players[1].mana>=10: continue
  else: value+=3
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
   if target.get('hero',false): score+=10000 if attack_value>=players[0].health+players[0].armor else AI_LEVELS[ai_level].hero_bonus
   else:
    var enemy=find_unit(0,int(target.uid))
    var outgoing=maxi(0,attack_value+elemental_modifier(target,cards[unit.id].element))
    var incoming=effective_attack(0,enemy)
    if incoming>0:incoming=maxi(0,incoming+elemental_modifier({'side':1,'uid':unit.uid},cards[enemy.id].element))
    if not enemy.shield and outgoing>0 and (outgoing>=enemy.health or 'poison' in unit.keywords): score+=int(cards[enemy.id].cost)*3+4
    if not unit.shield and incoming>0 and (incoming>=unit.health or 'poison' in enemy.keywords): score-=int(cards[unit.id].cost)*2
   if score>best_score: best_score=score; best={'kind':'attack','uid':unit.uid,'target':target}
 return best
