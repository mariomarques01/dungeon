extends SceneTree
const Rules=preload('res://scripts/tavern_rules.gd')
var cards: Dictionary
var rules
var failed=0
var passed=0
func check(ok: bool,label: String) -> void:
 if ok:passed+=1;print('PASS: '+label)
 else:failed+=1;push_error(label)
func fresh() -> void:
 rules=Rules.new(cards);rules.start(Rules.DEFAULT_DECK,[],42);rules.events=[]
func ready(side: int,id: String):
 return rules.spawn(side,id)
func _initialize() -> void:
 cards=JSON.parse_string(FileAccess.get_file_as_string('res://tavern_assets/cards.json'))
 fresh()
 check(cards.values().filter(func(c):return rules.collectible(c.id)).size()==41,'41 cartas colecionáveis')
 check(rules.valid_deck(Rules.DEFAULT_DECK),'Baralho inicial de 30 cartas válido')
 var retired=['scout','shieldbearer','orc','skeleton','token_guard']
 check(retired.all(func(id):return not cards.has(id)),'Cartas e ficha aposentadas saíram do catálogo')
 var saved=Rules.DEFAULT_DECK.duplicate()
 saved[saved.find('stoneguard')]='scout'
 saved[saved.find('healing')]='skeleton'
 var migrated=rules.migrate_deck(saved)
 check(rules.valid_deck(migrated) and migrated.count('ember_spark')==2 and migrated.count('stoneguard')>=1,'Migração preenche vagas sem ultrapassar o limite de cópias')
 check(rules.migrate_deck(['wolf','scout'])==['wolf','ember_spark'],'Migração mantém o tamanho de um baralho incompleto')
 check(cards[Rules.RIVAL_POWER_CARD].get('token',false) and cards[Rules.RIVAL_POWER_CARD].element=='earth','Poder rival invoca uma ficha elemental')
 check(rules.players[0].mana==1 and rules.players[0].hand.size()==4,'Primeiro turno tem 1 mana e quatro cartas')
 rules.players[0].hand=['ember_spark'];var result=rules.play(0,0)
 check(result.ok and rules.players[0].mana==0 and rules.players[0].hand.is_empty(),'Invocar consome mana e carta exatamente uma vez')
 var unit=rules.players[0].board[0]
 check(unit.attack==1 and unit.health==2 and unit.attacks==1 and unit.delay==0 and not unit.sleeping,'Criatura entra pronta e sem recarga')
 check(rules.can_attack(0,unit.uid,{'side':1,'hero':true}).ok,'Herói pode ser atacado imediatamente após a invocação')
 rules.end_turn();rules.end_turn()
 check(unit.attacks==1 and rules.players[0].mana==0,'Próximo turno renova criatura e preserva energia gasta')
 var hp=rules.players[1].health
 check(rules.attack(0,unit.uid,{'side':1,'hero':true}).ok and rules.players[1].health==hp-1,'Criatura ataca o herói escolhido')
 check(not rules.can_attack(0,unit.uid,{'side':1,'hero':true}).ok,'Criatura não repete ataque no mesmo turno')
 fresh();var a=ready(0,'wolf');var b=ready(1,'wolf')
 rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(rules.players[0].board.is_empty() and rules.players[1].board.is_empty(),'Combate simultâneo remove as duas criaturas mortas')
 fresh();a=ready(0,'golem');a.shield=false;b=ready(1,'beetle');var before=b.health
 rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(not b.shield and b.health==before and a.health==4,'Escudo Celestial evita dano e ainda há contra-ataque')
 fresh();a=ready(0,'serpent');b=ready(1,'stoneguard');var other=ready(1,'ember_spark')
 check(b.shield and rules.can_attack(0,a.uid,{'side':1,'hero':true}).ok and rules.can_attack(0,a.uid,{'side':1,'uid':other.uid}).ok,'Escudo Celestial protege apenas sua criatura e deixa os outros alvos livres')
 rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(not b.shield and b.health==b.max_health,'Primeiro dano quebra o Escudo Celestial sem reduzir a vida')
 fresh();a=rules.spawn(0,'panther');b=ready(1,'serpent')
 check(rules.can_attack(0,a.uid,{'side':1,'uid':b.uid}).ok and rules.can_attack(0,a.uid,{'side':1,'hero':true}).ok,'Pantera entra pronta para atacar qualquer inimigo legal')
 fresh();a=rules.spawn(0,'gryphon')
 check(rules.can_attack(0,a.uid,{'side':1,'hero':true}).ok,'Grifo entra pronto para atacar o herói')
 fresh();a=ready(0,'familiar');rules.attack(0,a.uid,{'side':1,'hero':true});rules.attack(0,a.uid,{'side':1,'hero':true})
 check(rules.players[1].health==26 and not rules.can_attack(0,a.uid,{'side':1,'hero':true}).ok,'Fúria dos Ventos concede exatamente dois ataques')
 fresh();a=ready(0,'serpent');b=ready(1,'golem');b.shield=false;rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(rules.find_unit(1,b.uid)==null,'Veneno destrói a criatura que sofreu dano')
 fresh();a=ready(0,'serpent');b=ready(1,'beetle');rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(rules.find_unit(1,b.uid)!=null and not b.shield,'Escudo Celestial impede o Veneno no primeiro golpe')
 fresh();a=ready(0,'phoenix');rules.players[0].health=20;rules.attack(0,a.uid,{'side':1,'hero':true})
 check(rules.players[0].health==25,'Roubo de Vida cura pelo dano realmente causado')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['fireball'];hp=rules.players[0].health
 result=rules.play(0,0,{'side':0,'hero':true})
 check(not result.ok and rules.players[0].mana==10 and rules.players[0].hand.size()==1 and rules.players[0].health==hp,'Alvo inválido não gasta carta ou mana')
 result=rules.play(0,0,{'side':1,'hero':true})
 check(result.ok and rules.players[1].health==24 and rules.players[0].mana==7,'Feitiço causa o dano e cobra seu custo')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['fireball'];ready(0,'apprentice');ready(0,'archmage');rules.play(0,0,{'side':1,'hero':true})
 check(rules.players[1].health==21,'Poder de feitiço soma os bônus das criaturas')
 fresh();rules.players[1].armor=4
 check(rules.damage({'side':1,'hero':true},6)==2 and rules.players[1].health==28 and rules.players[1].armor==0,'Armadura absorve o dano antes da vida')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['frost'];b=ready(1,'golem');rules.play(0,0,{'side':1,'uid':b.uid});rules.end_turn()
 check(b.attacks==0 and b.frozen_lock,'Congelamento impede o próximo turno de ataques')
 rules.end_turn();rules.end_turn()
 check(b.attacks==1 and not b.frozen_lock,'Criatura volta a atacar após descongelar')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['blessing'];a=ready(0,'wolf');rules.play(0,0,{'side':0,'uid':a.uid})
 check(a.attack==5 and a.health==5 and a.max_health==5,'Fortalecimento aumenta ataque, vida atual e máxima')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['meteor'];a=ready(0,'wolf');b=ready(1,'serpent');other=ready(1,'beetle');rules.play(0,0)
 check(rules.find_unit(1,b.uid)==null and other.health==3 and not other.shield and a.health==3 and rules.players[1].health==30,'Dano em área atinge só criaturas inimigas e respeita escudos')
 fresh();a=ready(0,'necro');a.health=0;rules.resolve_deaths()
 check(rules.players[0].board.size()==2 and rules.players[0].board.all(func(u):return u.id=='token_skeleton'),'Último Suspiro invoca duas fichas após a morte')
 fresh();a=ready(0,'phoenix');rules.players[0].health=21;a.health=0;rules.resolve_deaths()
 check(rules.players[0].health==26,'Último Suspiro da Fênix restaura vida')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['ember_spark']
 for i in range(5):ready(0,'ember_spark')
 result=rules.play(0,0)
 check(not result.ok and rules.players[0].board.size()==5 and rules.players[0].mana==10,'Limite de cinco criaturas não consome a carta rejeitada')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['pack']
 for i in range(4):ready(0,'ember_spark')
 rules.play(0,0)
 check(rules.players[0].board.size()==5,'Invocação múltipla respeita os espaços disponíveis')
 fresh();rules.players[0].deck=[];rules.draw(0,3)
 check(rules.players[0].health==24 and rules.players[0].fatigue==3,'Fadiga cresce quando acaba o baralho')
 fresh();rules.players[0].hand=Rules.DEFAULT_DECK.slice(0,5);var deck_count=rules.players[0].deck.size();rules.events=[];rules.draw(0)
 check(rules.players[0].hand.size()==5 and rules.players[0].deck.size()==deck_count-1 and rules.events.any(func(e):return e.kind=='burn'),'Mão cheia queima a compra excedente')
 fresh();rules.players[0].mana=2;rules.power(0,{'side':1,'hero':true})
 check(rules.players[1].health==29 and not rules.can_power(0,{'side':1,'hero':true}).ok,'Poder heroico custa mana e só pode ser usado uma vez')
 fresh();rules.players[0].health=0;rules.players[1].health=0;rules.check_end()
 check(rules.done and rules.outcome=='draw','Morte simultânea dos heróis resulta em empate')
 fresh();rules.players[1].health=1;rules.players[0].mana=1;rules.players[0].hand=['bolt'];rules.play(0,0,{'side':1,'hero':true})
 check(rules.done and rules.outcome=='win','Dano letal encerra a partida')
 fresh();rules.end_turn();rules.players[1].mana=10
 var plan=rules.ai_play()
 check(not plan.is_empty() and rules.can_play(1,plan.index,plan.target).ok,'IA escolhe uma jogada legal com sua própria mana')
 # Exercise complete AI-driven duels to detect deadlocks, resource drift and invalid targets.
 for match_index in range(4):
  fresh();rules.start(Rules.DEFAULT_DECK,[],match_index*23+7)
  for action_count in range(450):
   if rules.done:break
   rules.advance_cooldowns(0.25)
   if rules.active==0:
    var played=false
    for index in range(rules.players[0].hand.size()):
     var c=cards[rules.players[0].hand[index]]
     var targets=rules.enemy_targets(0) if c.get('target','none').begins_with('enemy') else [{'side':0,'hero':true}] if c.get('target','none')=='friendly' else []
     if c.get('target','none')=='friendly_minion':
      for u in rules.players[0].board:targets.append({'side':0,'uid':u.uid})
     if c.get('target','none')=='none':targets=[{}]
     for target in targets:
      if rules.can_play(0,index,target).ok:rules.play(0,index,target);played=true;break
     if played:break
    if played:continue
    for u in rules.players[0].board.duplicate():
     for target in rules.enemy_targets(0):
      if rules.can_attack(0,u.uid,target).ok:rules.attack(0,u.uid,target);played=true;break
     if played:break
    if not played:rules.end_turn()
   else:
    plan=rules.ai_play()
    if not plan.is_empty():rules.play(1,plan.index,plan.target)
    else:
     plan=rules.ai_attack()
     if not plan.is_empty():rules.attack(1,plan.uid,plan.target)
     elif rules.can_power(1).ok:rules.power(1)
     else:rules.end_turn()
   check(rules.players.all(func(p):return p.mana>=0 and p.mana<=10 and p.board.size()<=5 and p.hand.size()<=5),'Recursos válidos na simulação %d' % match_index) if action_count%30==0 else false
  check(rules.done,'Duelo completo sem travamento %d' % match_index)
 fresh()
 rules.players[0].mana=9
 check(not rules.solar_flare().ok and rules.players[0].mana==9,'Especial bloqueado antes da carga completa')
 rules.players[0].mana=10
 check(rules.solar_flare().ok and rules.players[1].health==24 and rules.players[0].armor==4,'Erupção Solar causa dano e concede armadura')
 check(rules.players[0].mana==0 and not rules.solar_flare().ok,'Especial consome a carga uma única vez')
 rules.start(Rules.DEFAULT_DECK,[],37,true)
 for side in range(2):
  rules.players[side].mana=10
  rules.players[side].hand=['ember_spark','ember_spark']
  rules.players[side].deck=['wolf','dragon']
 check(rules.play(1,0).ok and rules.play(0,0).ok,'Ambos jogam sem alternar turnos')
 var player=rules.players[0]
 check(player.hand==['dragon','ember_spark'] and player.deck==['ember_spark','wolf'] and rules.next_card(0)=='wolf','Jogar repõe o espaço e devolve a carta ao fundo')
 check(not rules.can_play(0,1).ok,'Atraso global bloqueia outra carta')
 rules.advance_cooldowns(0.99)
 check(not rules.can_play(0,1).ok,'Atraso global ainda ativo antes de um segundo')
 rules.advance_cooldowns(0.02)
 check(rules.can_play(0,1).ok and rules.players[1].board[0].attacks==1,'Atraso libera a mão sem afetar ataques')
 player.hand=['wolf','ember_spark'];player.deck=['serpent','dragon'];player.mana=1
 player.play_delay=0.5
 check(not rules.exchange_card(0,1).ok and player.mana==1,'Atraso bloqueia troca sem cobrar energia')
 rules.advance_cooldowns(0.5)
 check(rules.exchange_card(0,0).ok and player.hand==['dragon','ember_spark'] and player.deck==['wolf','serpent'],'Troca preserva o espaço, devolve ao fundo e compra do topo')
 check(not rules.exchange_card(0,0).ok and player.deck==['wolf','serpent'] and player.mana==0,'Troca sem energia preserva o baralho')
 rules.start(Rules.DEFAULT_DECK,[],37,true)
 for side in range(2):
  check(rules.players[side].hand.size()==4 and rules.players[side].deck.size()==26,'Mão inicial realtime tem quatro cartas para ambos')
  rules.draw(side,3)
  check(rules.players[side].hand.size()==4 and rules.players[side].deck.size()==26,'Compra em mão cheia não consome o ciclo')
 rules.players[0].deck.clear()
 rules.draw(0)
 check(rules.players[0].fatigue==0 and rules.players[0].health==30,'Realtime não aplica fadiga')
 fresh()
 var cast_preview={'kind':'card','index':0}
 var enemy_hero={'side':1,'hero':true}
 rules.players[0].mana=10
 rules.players[0].hand=['fireball']
 rules.players[1].armor=2
 var expected=mini(30,int(cards.fireball.amount)-2)
 check(rules.health_preview(0,cast_preview,enemy_hero)=='−2 ARM · −%d PV'%expected,'Preview separa armadura e dano real')
 check(rules.players[0].mana==10 and rules.players[1].health==30 and rules.events.is_empty(),'Preview não resolve a ação')
 var guard=ready(1,'beetle')
 check(rules.health_preview(0,cast_preview,{'side':1,'uid':guard.uid})=='ESCUDO' and guard.shield,'Preview preserva escudo')
 rules.players[0].hand=['healing']
 rules.players[0].health=29
 check(rules.health_preview(0,cast_preview,{'side':0,'hero':true})=='+1','Preview limita a cura à vida faltante')
 check(rules.health_preview(0,cast_preview,enemy_hero)=='','Alvo inválido não mostra cura')
 fresh()
 rules.players[0].play_delay=0.25
 rules.players[0].power_delay=0.25
 check(not rules.advance_cooldowns(0.1) and rules.advance_cooldowns(0.15) and not rules.advance_cooldowns(1),'Recargas simultâneas produzem um único aviso de prontidão')
 rules.players[1].play_delay=0.1
 check(not rules.advance_cooldowns(1),'Recarga rival não produz ping do jogador')
 test_realtime_cycle_matches()
 var newcomer={'wins':0,'coins':0,'deck':Rules.DEFAULT_DECK}
 var starter=rules.migrate_collection(newcomer,null)
 check(starter.size()==19 and rules.valid_deck(newcomer.deck,starter),'Novato tem 19 cartas liberadas e baralho inicial válido')
 var locked_deck=Rules.DEFAULT_DECK.duplicate()
 locked_deck[0]='phoenix'
 check(not rules.valid_deck(locked_deck,starter),'Baralho com carta bloqueada é rejeitado')
 var veteran={'wins':1,'coins':35,'deck':locked_deck}
 var unlocked=rules.migrate_collection(veteran,null)
 check(unlocked.size()==rules.cards.keys().filter(func(id):return rules.collectible(id)).size() and rules.valid_deck(locked_deck,unlocked),'Veterano preserva acesso às cartas colecionáveis')
 check(rules.migrate_collection(veteran,unlocked)==unlocked and veteran.coins==35+Rules.COLLECTION_VETERAN_BONUS,'Migração persistida não repete bônus')
 newcomer.deck=locked_deck
 check(rules.valid_deck(locked_deck,rules.migrate_collection(newcomer,null)),'Perfil antigo sem vitórias mantém o baralho personalizado')
 for level in range(Rules.AI_LEVELS.size()):
  rules.ai_level=level
  for index in range(Rules.OPPONENTS.size()):
   var opponent: Dictionary=Rules.OPPONENTS[index]
   var deck=rules.rival_deck(index)
   check(rules.valid_deck(deck) and opponent.cards.all(func(id):return deck.has(id)),'Baralho temático válido: '+opponent.name)
   check(rules.opponent_index(opponent.min)==index,'Troféus selecionam '+opponent.name)
 rules.ai_level=Rules.DEFAULT_AI_LEVEL
 test_attack_readiness()
 test_ai_levels()
 test_next_card_and_costs()
 test_table_cards()
 test_elements()
 var legacy=Rules.DEFAULT_DECK.duplicate()
 legacy[1]='trap_spikes'
 legacy[3]='trap_spring'
 var restored=rules.migrate_deck(legacy)
 check(restored==Rules.DEFAULT_DECK and rules.valid_deck(restored),'Migração troca apenas as armadilhas e preserva as posições válidas')
 check(rules.valid_deck(rules.migrate_deck(['wolf','trap_spikes'])),'Migração completa baralho antigo com armadilhas')
 check(not rules.valid_deck(legacy),'Baralho ativo rejeita armadilhas')
 test_families()
 test_unique_abilities()
 test_resonance()
 test_announced_abilities()
 test_campaign_cards()
 test_campaign()
 test_ai_saving()
 print('RESULT: %d passed, %d failures' % [passed,failed]);quit(1 if failed else 0)

func test_realtime_cycle_matches() -> void:
 var expected=Rules.DEFAULT_DECK.duplicate()
 expected.sort()
 for seed in [30,53,76]:
  rules.start(Rules.DEFAULT_DECK,Rules.DEFAULT_DECK,seed,true)
  # Give both AIs enough time to exercise the cycle before a lethal hit.
  for player in rules.players:player.health=600
  var seen=[{},{}]
  var conserved=true
  for second in range(1,1801):
   for side in range(2):
    var player=rules.players[side]
    for id in player.hand:seen[side][id]=true
    var inventory=player.hand+player.deck
    inventory.sort()
    conserved=conserved and inventory==expected and player.hand.size()==4 and player.fatigue==0
   if rules.done:break
   rules.advance_cooldowns(1.0)
   for side in range(2):
    if rules.done:break
    if second%3==0:
     var player=rules.players[side]
     player.mana=mini(10,player.mana+1)
    if not rules.done and second%3==0:take_realtime_ai_step(side)
  check(rules.done,'Partida realtime IA vs IA chega a um resultado (seed %d)'%seed)
  check(conserved,'Mão + baralho preservam todas as cópias (seed %d)'%seed)
  for side in range(2):
   var count=seen[side].size()
   # A side with a full board only cycles spells, so ten different cards is the floor.
   check(count>=10,'Seed %d, lado %d viu %d cartas distintas (mínimo 10)'%[seed,side,count])

func take_realtime_ai_step(side: int) -> void:
 # The production AI acts on index 1. Mirror the player array for the other side.
 if side==0:rules.players.reverse()
 # Prefer a legal cast so this fixture exercises the deck under sustained load.
 var play=rules.ai_play()
 if not play.is_empty():
  rules.play(1,play.index,play.target)
 else:
  if rules.players[1].play_delay==0:
   var attack=rules.ai_attack()
   if not attack.is_empty():rules.attack(1,attack.uid,attack.target)
   else:rules.exchange_card(1,0)
 if side==0:
  rules.players.reverse()
  rules.check_end()

func test_attack_readiness() -> void:
 rules.start(Rules.DEFAULT_DECK,[],42,true)
 var attacker=rules.spawn(0,'ember_spark')
 var hero={'side':1,'hero':true}
 check(Rules.ENTRY_LOCK_SECONDS==0 and attacker.entry_lock==0 and attacker.delay==0,'Criatura começa sem bloqueio nem recarga')
 check(rules.attack(0,attacker.uid,hero).ok and attacker.delay==Rules.REUSE_SECONDS,'Ataque imediato ao herói inicia recarga')
 rules.advance_cooldowns(4.9)
 check(not rules.can_attack(0,attacker.uid,hero).ok,'Ataque segue indisponível durante a recarga')
 rules.advance_cooldowns(0.11)
 check(rules.can_attack(0,attacker.uid,hero).ok,'Fim da recarga libera novo ataque')
 var familiar=rules.spawn(0,'familiar')
 var enemy=rules.spawn(1,'ember_spark')
 var creature={'side':1,'uid':enemy.uid}
 check(familiar.attacks==2 and familiar.delay==0 and rules.attack(0,familiar.uid,creature).ok,'Fúria dos Ventos entra com dois ataques e pode atacar outra criatura imediatamente')
 check(familiar.attacks==1 and familiar.delay==0,'Primeiro ataque de Fúria dos Ventos preserva o segundo sem recarga')
 var second_enemy=rules.spawn(1,'ember_spark')
 check(rules.attack(0,familiar.uid,{'side':1,'uid':second_enemy.uid}).ok and familiar.delay==Rules.REUSE_SECONDS,'Último ataque inicia a recarga')
 var recruit=rules.spawn(0,'stoneguard')
 rules.freeze_unit(0,recruit.uid)
 check(recruit.delay>0 and recruit.attacks==0,'Congelamento continua impedindo ações')
 rules.advance_cooldowns(Rules.REUSE_SECONDS)
 check(recruit.delay==0 and recruit.attacks==1 and recruit.frozen==0,'Fim do congelamento libera ataque')

 rules.start(Rules.DEFAULT_DECK,[],42,true)
 var rival=rules.spawn(1,'ember_spark')
 var plan=rules.ai_attack()
 check(plan.get('uid',-1)==rival.uid and plan.get('target',{}).get('hero',false),'IA pode atacar o herói com uma criatura recém-invocada')

func test_ai_levels() -> void:
 for level in range(Rules.AI_LEVELS.size()):
  fresh()
  rules.ai_level=level
  var deck: Array=rules.rival_deck()
  var trap_count=deck.filter(func(id):return cards[id].kind=='trap').size()
  check(rules.valid_deck(deck) and trap_count==0,'Baralho válido e quantidade de armadilhas esperada no nível %d'%level)
  rules.start(Rules.DEFAULT_DECK,deck,42,true)
  var ally=rules.spawn(0,Rules.RIVAL_POWER_CARD)
  ally.health=2
  rules.spawn(1,'wolf')
  var target: Dictionary=rules.ai_attack().target
  check(target.get('hero',false) if level==2 else target.get('uid',-1)==ally.uid,'Agressividade muda o alvo no nível %d'%level)
  ally.health=10
  var pressure_target: Dictionary=rules.ai_attack().target
  check(pressure_target.get('hero',false)==(level>0),'Níveis mais agressivos evitam uma troca sem abate')
  rules.players[0].health=1
  var guardian=rules.spawn(0,'stoneguard')
  var plan=rules.ai_attack()
  check(guardian.shield and plan.target.get('hero',false) and rules.can_attack(1,plan.uid,plan.target).ok,
   'IA escolhe o ataque letal válido mesmo com um Guardião no nível %d'%level)
  var hero={'side':0,'hero':true}
  var hit=rules.attack(1,plan.uid,hero)
  check(hit.ok and rules.players[0].health==0 and guardian.shield,
   'O ataque direto da IA reduz a vida do herói sem consumir o escudo do Guardião')

func test_next_card_and_costs() -> void:
 fresh()
 var player=rules.players[0]
 player.deck=['serpent','wolf']
 var previous: Array=player.deck.duplicate()
 check(rules.next_card(0)=='wolf' and player.deck==previous,'Prévia lê o topo sem alterar o baralho')
 rules.draw(0)
 check(player.hand.back()=='wolf' and rules.next_card(0)=='serpent','Prévia acompanha a ordem de compra')
 player.deck.clear()
 check(rules.next_card(0)=='','Baralho vazio limpa a prévia')
 player.hand=['wolf']
 player.mana=2
 check(not rules.can_play(0,0).ok,'Lobo custa mais energia após o rebalanceamento')
 player.mana=3
 check(rules.play(0,0).ok and player.mana==0,'Lobo custa exatamente 3')
 player.hand=['barrier']
 player.mana=1
 check(rules.play(0,0).ok and player.mana==0,'Barreira custa exatamente 1')

# The cards born with the living table.
func test_table_cards() -> void:
 for fixture in [[30,1],[24,2],[10,5],[7,5]]:
  fresh();rules.players[0].mana=9;rules.players[0].hand=['firelord'];rules.players[1].health=fixture[0]
  rules.play(0,0)
  check(rules.players[1].health==fixture[0]-fixture[1],'Arauto das Fendas fere mais a mesa já rachada: '+str(fixture))
 fresh();var foe=ready(1,'treant');foe.shield=false;rules.players[0].mana=9;rules.players[0].hand=['bolt','bolt']
 var target={'side':1,'uid':foe.uid}
 check(rules.health_preview(0,{'kind':'card','index':0},target)=='−2','Raio Caçador anuncia 2 em criatura inteira')
 rules.play(0,0,target)
 check(foe.health==4 and rules.health_preview(0,{'kind':'card','index':0},target)=='−4','Raio Caçador anuncia 4 em criatura ferida')
 rules.play(0,0,target)
 check(rules.players[1].board.is_empty(),'Raio Caçador causa 4 em criatura ferida')
 fresh();rules.players[1].health=10;rules.players[0].mana=9;rules.players[0].hand=['bolt'];rules.play(0,0,{'side':1,'hero':true})
 check(rules.players[1].health==8,'Mesa ferida não conta como criatura ferida')
 fresh();var row=[]
 for i in range(4):
  var unit=ready(1,'panther');unit.health=9;unit.max_health=9;row.append(unit)
 rules.players[0].mana=9;rules.players[0].hand=['tide'];target={'side':1,'uid':row[1].uid}
 check(rules.health_preview(0,{'kind':'card','index':0},target)=='−4' and rules.health_preview(0,{'kind':'card','index':0,'spill':true},{'side':1,'uid':row[0].uid})=='−2','Ressaca anuncia o alvo e as vizinhas')
 rules.play(0,0,target)
 check(row.map(func(u):return u.health)==[7,5,7,9],'Ressaca atinge o alvo e só as vizinhas')
 for fixture in [[30,2],[24,3],[12,5],[1,6]]:
  fresh();var ally=ready(0,'wolf');rules.players[0].health=fixture[0];rules.players[0].mana=9;rules.players[0].hand=['rune_blade']
  rules.play(0,0,{'side':0,'uid':ally.uid})
  check(ally.attack==3+fixture[1],'Lâmina da Ruína cresce com a mesa rachada: '+str(fixture))
 fresh();var keeper=ready(0,'frostling');var wolf=ready(1,'wolf');rules.active=1
 var hero={'side':0,'hero':true}
 check(rules.health_preview(1,{'kind':'unit','uid':wolf.uid},hero)=='−2','A prévia conta a Guardiã da Geleira')
 rules.attack(1,wolf.uid,hero)
 check(rules.players[0].health==28 and announced('frostling'),'Guardiã da Geleira tira 1 do golpe na mesa')
 wolf.attacks=1;wolf.delay=0;keeper.health=0;rules.attack(1,wolf.uid,hero)
 check(rules.players[0].health==25,'Sem a Guardiã o golpe passa inteiro')
 check(rules.migrate_deck(['wolf','thunderstorm'])==['wolf','tide'],'Baralho salvo troca Tempestade Arcana por Ressaca')
 var profile={'wins':1,'coins':0,'deck':[]}
 var kept=rules.migrate_collection(profile,['thunderstorm'])
 check('tide' in kept and 'thunderstorm' not in kept,'Coleção salva troca Tempestade Arcana por Ressaca')

func test_elements() -> void:
 var wheel=['fire','nature','earth','wind','water']
 check(cards.values().all(func(c):return c.element in wheel),'Cada carta e ficha usa um dos cinco elementos')
 check(cards.frost.element=='water' and cards.gryphon.element=='wind' and cards.beetle.element=='earth' and cards.bolt.element=='wind','Cartas de gelo, tempestade, aço e raio foram migradas')
 fresh()
 var representatives=['drake','treant','stoneguard','gryphon','frostling']
 var targets=[]
 for id in representatives:targets.append({'side':1,'uid':ready(1,id).uid})
 for source in range(wheel.size()):
  var complete=true
  for target in range(wheel.size()):
   var difference=posmod(target-source,wheel.size())
   var expected=1 if difference==1 else -1 if difference==4 else 0
   complete=complete and rules.elemental_modifier(targets[target],wheel[source])==expected
  check(complete,'A roda valida todos os confrontos de '+wheel[source])
 check(rules.elemental_modifier(targets[4],'lightning')==1 and rules.elemental_modifier(targets[3],'steel')==1,'Chamadas com identificadores antigos usam o elemento canônico')

 fresh()
 rules.players[0].mana=10
 rules.players[0].hand=['frost','frost']
 var fire=ready(1,'firelord')
 var wind=ready(1,'gryphon')
 var fire_target={'side':1,'uid':fire.uid}
 var wind_target={'side':1,'uid':wind.uid}
 for fixture in [[fire,fire_target,4,1,'−4 ▲'],[wind,wind_target,2,-1,'−2 ▼']]:
  var unit=fixture[0]
  var target=fixture[1]
  var before=int(unit.health)
  var preview=rules.health_preview(0,{'kind':'card','index':0},target)
  var cast=rules.play(0,0,target)
  var hit=cast.events.filter(func(e):return e.kind=='damage')
  check(preview==fixture[4] and unit.health==before-fixture[2] and hit.size()==1 and hit[0].amount==fixture[2] and hit[0].modifier==fixture[3] and hit[0].element=='water' and hit[0].fx=='ice','Prévia e dano de Geada coincidem com o ajuste '+str(fixture[3]))

 fresh()
 var guard=ready(1,'beetle')
 var guard_target={'side':1,'uid':guard.uid}
 var serpent=ready(0,'serpent')
 rules.events=[]
 check(rules.damage(guard_target,1,'wind',true)==0 and guard.shield and guard.health==3 and rules.events[-1].kind=='element_resist','Resistência total preserva escudo e impede veneno')
 check(rules.damage(guard_target,0,'nature')==0 and guard.shield,'Vantagem mantém um golpe de base zero em zero')
 check(rules.health_preview(0,{'kind':'unit','uid':serpent.uid},guard_target)=='ESCUDO ▲','Prévia sinaliza vantagem mesmo com Escudo Celestial')
 check(rules.damage(guard_target,1,'nature')==0 and not guard.shield,'Escudo absorve dano com vantagem')
 check(rules.damage({'side':1,'hero':true},2,'wind')==2,'Heróis são neutros')

 fresh()
 var attacker=ready(0,'drake')
 var defender=ready(1,'treant')
 defender.shield=false
 var fight=rules.attack(0,attacker.uid,{'side':1,'uid':defender.uid})
 var hits=fight.events.filter(func(e):return e.kind=='damage')
 check(defender.health==2 and attacker.health==1 and hits.map(func(e):return e.modifier)==[1,-1],'Ataque e contra-ataque aplicam a roda separadamente')

 fresh()
 rules.players[0].mana=10
 rules.players[0].hand=['meteor']
 var water=ready(1,'frostling')
 var nature=ready(1,'treant')
 var earth=ready(1,'golem')
 nature.shield=false
 earth.shield=false
 var area=rules.play(0,0)
 var area_hits=area.events.filter(func(e):return e.kind=='damage')
 check(water.health==2 and nature.health==1 and earth.health==3 and area_hits.map(func(e):return e.modifier)==[-1,1,0],'Dano em área aplica a roda individualmente a cada alvo')

func test_families() -> void:
 fresh()
 var wolf=ready(0,'wolf')
 var opposing_wolf=ready(1,'wolf')
 check(rules.effective_attack(0,wolf)==3 and rules.effective_attack(1,opposing_wolf)==3,'Um membro em cada lado não forma família')
 var token=ready(0,'token_wolf')
 ready(0,'wolf')
 check(rules.effective_attack(0,wolf)==4 and rules.family_bonus(0,token)==1 and wolf.attack==3,'Fichas contam e três aliados não acumulam o bônus')
 var target={'side':1,'hero':true}
 check(rules.health_preview(0,{'kind':'unit','uid':wolf.uid},target)=='−4','Prévia usa o ataque de família')
 rules.attack(0,wolf.uid,target)
 check(rules.players[1].health==26,'Ataque usa o bônus de família')
 for ally in rules.players[0].board:
  if ally.uid!=wolf.uid:ally.health=0
 check(rules.family_bonus(0,wolf)==0,'Aliados sem vida deixam de contar imediatamente')
 rules.resolve_deaths()
 check(rules.effective_attack(0,wolf)==3,'Remoção dos aliados restaura o ataque base')
 fresh()
 var scout=ready(0,'stoneguard')
 scout.shield=false
 scout.health=3
 var skeleton=ready(1,'token_skeleton')
 var necro=ready(1,'necro')
 rules.attack(0,scout.uid,{'side':1,'uid':skeleton.uid})
 check(scout.health==3-int(cards.token_skeleton.attack)-1,'Contra-ataque usa a sinergia de mortos-vivos')
 necro.health=0
 rules.resolve_deaths()
 check(rules.players[1].board.filter(func(u):return u.id=='token_skeleton' and rules.family_bonus(1,u)==1).size()==2,'Esqueletos de Último Suspiro ativam a família')
 fresh()
 var drake=ready(0,'drake')
 var wyrm=ready(0,'wyrm')
 check(rules.family_bonus(0,drake)==1 and rules.family_bonus(0,wyrm)==1,'Criaturas diferentes da família Dragões compartilham o bônus')

func test_unique_abilities() -> void:
 var named=cards.values().filter(func(c):return rules.collectible(c.id))
 var names={}
 for card in named:names[card.get('ability','')]=true
 check(names.size()==41 and not names.has('') and named.all(func(c):return not c.short.is_empty()),'Cada carta tem uma habilidade com nome próprio e texto curto')
 fresh();var a=ready(0,'panther');var b=ready(1,'treant');b.shield=false
 rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(a.health==2 and b.health==2,'Pantera ataca sem sofrer contra-ataque')
 fresh();a=ready(0,'wolf');b=ready(1,'token_skeleton');b.attack=0
 rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(a.attack==4 and a.max_health==4,'Lobo cresce ao abater')
 fresh();a=ready(0,'stoneguard');rules.damage({'side':0,'uid':a.uid},1,'fire')
 check(rules.players[0].armor==2 and not a.shield,'Casca de Musgo concede armadura ao quebrar')
 fresh();a=ready(0,'beetle');rules.damage({'side':0,'uid':a.uid},1,'fire')
 check(a.attack==5,'Carapaça Viva aumenta o ataque ao quebrar')
 fresh();a=ready(0,'golem');b=ready(1,'treant')
 rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(b.attacks==0 and b.delay==Rules.REUSE_SECONDS,'Punho Sísmico atordoa o alvo')
 fresh();a=ready(0,'gryphon');b=ready(1,'wyrm');var other=ready(1,'dragon')
 rules.attack(0,a.uid,{'side':1,'uid':b.uid})
 check(other.health==7,'Rasante Trovejante atinge as outras criaturas')
 fresh();a=ready(0,'treant');a.health=3;rules.attack(0,a.uid,{'side':1,'hero':true})
 check(a.health==5,'Raízes Profundas curam depois do ataque')
 fresh();a=ready(0,'phoenix');a.health=0;rules.resolve_deaths()
 check(rules.players[0].board.size()==1 and rules.players[0].board[0].health==2,'Fênix renasce com 2 de vida')
 rules.players[0].board[0].health=0;rules.resolve_deaths()
 check(rules.players[0].board.is_empty(),'Fênix renasce uma única vez')
 fresh();b=ready(1,'treant');b.shield=false;a=ready(0,'ember_spark');a.health=0;rules.resolve_deaths()
 check(rules.players[1].health+b.health<37,'Estopim fere um inimigo ao morrer')
 fresh();rules.players[0].mana=10;rules.players[0].hand=['knight','dragon'];a=ready(0,'wolf');rules.play(0,0)
 check(a.shield,'Voto Solar protege um aliado')
 rules.players[0].mana=10;rules.play(0,0)
 check(rules.players[1].health==28,'Sopro Ancestral atinge o herói')
 fresh();rules.players[0].mana=5;rules.players[0].hand=['bolt'];ready(0,'archmage');rules.play(0,0,{'side':1,'hero':true})
 check(rules.players[0].mana==5,'Convergência devolve energia')

func test_resonance() -> void:
 rules.start(Rules.DEFAULT_DECK,[],42,true)
 var player=rules.players[0]
 player.hand=['barrier','stoneguard','wisdom','fireball'];player.mana=10
 rules.play(0,0)
 check(player.chain=='earth' and player.armor==7,'Primeira carta prepara o combo')
 rules.advance_cooldowns(1);rules.play(0,1)
 check(player.chain.is_empty() and player.armor==10,'Segunda carta do elemento libera o combo')
 player.mana=10;rules.advance_cooldowns(1);rules.play(0,2)
 check(player.mana==7 and rules.card_cost(0,'fireball')==1,'Clarividência reduz o custo das próximas cartas')
 rules.advance_cooldowns(1);rules.play(0,3,{'side':1,'hero':true})
 check(player.mana==6 and player.discount==1 and player.chain=='fire','Desconto é cobrado e consumido por carta')
 player.discount=0;player.mana=10;player.hand[0]='roots'
 var foe=rules.spawn(1,'dragon')
 rules.advance_cooldowns(1);rules.play(0,0,{'side':1,'uid':foe.uid})
 check(foe.attack==5 and foe.attacks==0,'Raízes Vivas enfraquecem e atordoam no duelo ao vivo')

func test_ai_saving() -> void:
 rules.start(Rules.DEFAULT_DECK,[],42,true)
 var rival=rules.players[1]
 rival.hand=['dragon','bolt','bolt','bolt'];rival.mana=5
 rules.spawn(1,'golem')
 check(rules.ai_saving(),'Rival guarda energia para a lendária quando domina o campo')
 rival.mana=7
 check(not rules.ai_saving() and rules.ai_play().index==0,'Rival joga a lendária assim que pode pagar')
 rival.mana=5;rules.spawn(0,'dragon');rules.spawn(0,'dragon')
 check(not rules.ai_saving(),'Sob pressão, o rival não espera')

# Abilities with their own animation and sound must be announced when they act.
func announced(id: String) -> bool:
 return rules.events.any(func(e):return e.kind=='ability' and e.id==id)

func test_campaign_cards() -> void:
 var paintings={}
 for card in cards.values():
  if card.kind=='trap':continue
  var key=('m' if card.kind=='minion' else 's')+str(int(card.art))
  paintings[key]=paintings.get(key,0)+1
 check(paintings.values().all(func(n):return n==1),'Cada carta jogável tem uma pintura só dela')
 fresh();rules.players[0].mana=9;rules.players[1].mana=3;rules.players[0].hand=['saboteur']
 rules.play(0,0)
 check(announced('saboteur') and rules.players[1].mana==2,'Curto-circuito tira 1 de energia do rival')
 fresh();rules.players[0].mana=9;rules.players[1].mana=0;rules.players[0].hand=['saboteur']
 rules.play(0,0)
 check(rules.players[1].mana==0 and not rules.events.any(func(e):return e.kind=='sap'),'Curto-circuito não deixa a energia negativa')
 fresh();ready(0,'wolf');rules.players[0].mana=9;rules.players[0].hand=['sentinel']
 rules.play(0,0)
 check(rules.players[0].armor==4,'Falange conta a própria Sentinela e as aliadas')
 fresh();var wolf=ready(0,'wolf');var base=wolf.attack;rules.players[0].mana=9;rules.players[0].hand=['warlord']
 rules.play(0,0)
 var chief=rules.players[0].board.filter(func(u):return u.id=='warlord')[0]
 check(wolf.attack==base+1 and chief.attack==int(cards.warlord.attack),'Grito de Guerra fortalece só as outras criaturas')

func test_campaign() -> void:
 check(Rules.CAMPAIGN.size()==4*Rules.CAMPAIGN_ROADS.size(),'Cada caminho da campanha tem quatro duelos')
 var levels=Rules.CAMPAIGN.map(func(plan):return plan.level)
 check(range(1,levels.size()).all(func(i):return levels[i]>=levels[i-1]),'A dificuldade da campanha nunca diminui')
 for stage in range(Rules.CAMPAIGN.size()):
  var plan: Dictionary=Rules.CAMPAIGN[stage]
  fresh()
  var deck: Array=rules.campaign_deck(stage)
  rules.start(Rules.DEFAULT_DECK,deck,7,true)
  var energy: int=rules.players[1].mana
  rules.prepare_stage(stage)
  var foe=rules.players[1]
  var expected=foe.board.map(func(u):return u.id)
  check(rules.valid_deck(deck) and plan.get('cards',[]).all(func(id):return deck.has(id)) and expected==plan.get('board',[]) and foe.armor==plan.get('armor',0) and foe.mana==energy+plan.get('energy',0),'Duelo %d da campanha cumpre a condição anunciada'%[stage+1])

func test_announced_abilities() -> void:
 fresh();var necro=ready(0,'necro');necro.health=1;var foe=ready(1,'dragon')
 rules.attack(0,necro.uid,{'side':1,'uid':foe.uid})
 check(announced('necro') and rules.players[0].board.size()==2,'Legião de Ossos é anunciada ao invocar')
 fresh();var serpent=ready(0,'serpent');foe=ready(1,'dragon')
 rules.attack(0,serpent.uid,{'side':1,'uid':foe.uid})
 check(announced('serpent') and rules.players[1].board.is_empty(),'Toxina Letal é anunciada ao envenenar')
 fresh();serpent=ready(1,'serpent');foe=ready(0,'dragon')
 rules.attack(0,foe.uid,{'side':1,'uid':serpent.uid})
 check(announced('serpent'),'Toxina Letal também é anunciada na defesa')
 fresh();var familiar=ready(0,'familiar')
 rules.attack(0,familiar.uid,{'side':1,'hero':true})
 check(not announced('familiar'),'Primeiro golpe do Familiar é comum')
 rules.attack(0,familiar.uid,{'side':1,'hero':true})
 check(announced('familiar'),'Ventos Gêmeos é anunciado no segundo golpe')
 fresh();ready(0,'apprentice');rules.players[0].mana=9;rules.players[0].hand=['bolt','healing']
 rules.play(0,0,{'side':1,'hero':true})
 check(announced('apprentice') and rules.players[1].health==27,'Eco Rúnico é anunciado ao fortalecer o feitiço')
 rules.play(0,0,{'side':0,'hero':true})
 check(not announced('apprentice'),'Eco Rúnico não aparece em feitiço sem dano')
 fresh();foe=ready(1,'wolf');rules.players[0].mana=9;rules.players[0].hand=['blizzard'];foe.health=1
 rules.play(0,0)
 check(not rules.events.any(func(e):return e.kind=='freeze'),'Criatura derrotada não é congelada')
