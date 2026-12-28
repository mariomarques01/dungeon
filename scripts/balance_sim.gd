extends SceneTree
# Balance simulation: AI against AI in realtime with random legal decks.
# godot --headless --path godot --script "$PWD/scripts/balance_sim.gd" -- MATCHES SEED OUT.csv [starter [GUARDED]]
# Each line: result for side 0 (1, 0.5, 0), seconds, then copies in deck 0 minus deck 1 and plays per card.
const Rules=preload('res://scripts/tavern_rules.gd')
const STEP=0.25
var ids: Array=[]
var cards: Dictionary
var guarded=0.0
var rng=RandomNumberGenerator.new()

func random_deck(rules) -> Array:
 var pool=[]
 for id in ids:
  for copy in range(1 if cards[id].get('legendary',false) else 2):pool.append(id)
 for i in range(pool.size()-1,0,-1):
  var j=rng.randi_range(0,i)
  var held=pool[i];pool[i]=pool[j];pool[j]=held
 return pool.slice(0,30)

# The game AI plays index 1; mirroring the sides lets it play both.
var guard_ready=0.0

func defend(rules,side: int) -> int:
 if side==0 or rules.elapsed<guard_ready or rng.randf()*100.0>=guarded:return 0
 guard_ready=rules.elapsed+Rules.GUARD_SECONDS
 return Rules.GUARD_AMOUNT

func act(rules,side: int,plays: Array) -> void:
 if side==0:rules.players.reverse()
 var plan=rules.ai_attack()
 # Optional fifth argument: how many of the rival's blows, in percent, the player tries to defend.
 if not plan.is_empty():rules.attack(1,plan.uid,plan.target,defend(rules,side))
 else:
  plan={} if rules.ai_saving() else rules.ai_play()
  if not plan.is_empty():
   plays[side][ids.find(rules.players[1].hand[plan.index])]+=1
   rules.play(1,plan.index,plan.target)
 if side==0:
  rules.players.reverse()
  rules.check_end()

func _initialize() -> void:
 var args=OS.get_cmdline_user_args()
 guarded=float(args[4]) if args.size()>4 else 0.0
 cards=JSON.parse_string(FileAccess.get_file_as_string('res://tavern_assets/cards.json'))
 var rules=Rules.new(cards)
 ids=cards.keys().filter(func(id):return rules.collectible(id));ids.sort()
 rng.seed=int(args[1])
 var file=FileAccess.open(args[2],FileAccess.WRITE)
 file.store_line('result,seconds,'+','.join(ids)+','+','.join(ids.map(func(id):return 'p_'+id)))
 for game in range(int(args[0])):
  var starter=args.size()>3
  var decks=[Rules.DEFAULT_DECK if starter else random_deck(rules),rules.rival_deck(game%6) if starter else random_deck(rules)]
  rules.ai_level=1
  rules.start(decks[0],decks[1],rng.randi_range(0,1<<30),true)
  rules.players[0].max_mana=10
  guard_ready=0.0
  # Awakenings are not mirrored, so they only enter the match against the real rivals.
  if starter:rules.opponent=game%6
  var plays=[[],[]]
  for side in range(2):plays[side].resize(ids.size());plays[side].fill(0)
  var time=0.0
  var energy=0.0
  var clocks=[rng.randf_range(0,1.5),rng.randf_range(0,1.5)]
  while not rules.done and time<600:
   time+=STEP;energy+=STEP
   rules.advance_cooldowns(STEP)
   if energy>=rules.energy_seconds():
    energy-=rules.energy_seconds()
    for player in rules.players:player.mana=mini(10,player.mana+1)
   if rules.advance_clock(STEP)=='strike':rules.storm_strike()
   if starter:
    for side in range(2):
     if rules.awakening_due(side):rules.awaken(side)
   for side in [0,1] if game%2==0 else [1,0]:
    clocks[side]+=STEP
    if clocks[side]>=1.5 and not rules.done:
     clocks[side]=0.0
     act(rules,side,plays)
  var health=[rules.players[0].health,rules.players[1].health]
  var score='0.5' if health[0]==health[1] or (health[0]>0 and health[1]>0) else '1' if health[1]<=0 else '0'
  var row=[score,'%.1f'%time]
  for id in ids:row.append(str(decks[0].count(id)-decks[1].count(id)))
  for i in range(ids.size()):row.append(str(plays[0][i]+plays[1][i]))
  file.store_line(','.join(row))
 file.close()
 quit()
