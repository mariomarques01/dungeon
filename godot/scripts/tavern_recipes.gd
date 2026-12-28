extends RefCounted
# One recipe per card and per moment. No two cards share the same shapes in the same
# moment: tests/tavern_fx.gd compares the shapes without looking at the colours.
#
# Quad:     [KIND, dx, dy, width, height, seconds, options]
#           Lengths are in creature heights. Options: tone, delay, turn (radians),
#           mode (another drawing of the same kind: WALL 1 standing stones, 2 plates;
#           SKULL 1 horned, 2 snake),
#           way (true: dx runs along the blow and the quad turns with it),
#           rise (moves up while it lives), art (true: the picture of the card itself).
# Particle: ['p', KIND, amount, speed, tone, options]
#           Options: to ('up', 'way', 'back', 'in'), fall (gravity), size, life.

const Vfx=preload("res://scripts/tavern_vfx.gd")
enum {JAWS=20,CONE,SPIKES,PILLAR,BLADE,TETHER,WINGS,TORNADO,SPLASH,FLAMES,ORB,SPIRIT,WALL,SKULL,ROOTS,DOME,SHOCK,CLASH,CLEAVE,AXE}
const P='p'

# Before the blow lands: what the body raises, on the side the blow comes from.
const GUARD={
 'ember_spark':[[FLAMES,-0.32,0.05,0.55,0.75,0.55,{}],[FLAMES,0.32,0.05,0.55,0.75,0.55,{'delay':0.06}],[P,Vfx.EMBER,8,170,'fire',{'fall':-200}]],
 'stoneguard':[[SPIKES,0,0,1.15,0.75,0.75,{'tone':'moss'}],[P,Vfx.LEAF,7,150,'nature',{}]],
 'wolf':[[Vfx.FLARE,0,-0.05,1.0,1.0,0.35,{'tone':'nature'}],[Vfx.RING,0,0,1.1,1.1,0.40,{'tone':'nature'}],[Vfx.RING,0,0,1.6,1.6,0.45,{'tone':'nature','delay':0.08}]],
 'apprentice':[[Vfx.CIRCLE,0,0,1.15,1.05,0.70,{}],[P,Vfx.RUNE,7,130,'arcane',{'fall':-110}]],
 'drake':[[WINGS,0,0.1,1.7,1.0,0.65,{'tone':'fire'}],[P,Vfx.SMOKE,5,90,'fire',{'size':1.1,'fall':-60}]],
 'dryad':[[Vfx.BLOOM,0,0,1.2,1.2,0.75,{'tone':'blossom'}],[P,Vfx.LEAF,9,160,'blossom',{'fall':60}]],
 'panther':[[Vfx.VORTEX,0,0,1.2,1.2,0.65,{}],[P,Vfx.SMOKE,8,140,'dark',{'size':1.5,'fall':-50}]],
 'beetle':[[WALL,0,0,1.15,1.15,0.70,{'mode':2}],[P,Vfx.PLATE,6,210,'gold',{'to':'in'}]],
 'firelord':[[FLAMES,0,-0.05,1.3,1.1,0.70,{}],[Vfx.CIRCLE,0,0.1,1.4,0.9,0.65,{}]],
 'frostling':[[SPIKES,0,-0.05,1.15,0.80,0.75,{}],[P,Vfx.SHARD,8,190,'ice',{'to':'in'}]],
 'treant':[[ROOTS,0,-0.05,1.35,1.10,0.85,{}],[P,Vfx.LEAF,6,140,'nature',{'fall':90}]],
 'knight':[[BLADE,0,-0.15,0.70,1.70,0.65,{'turn':PI}],[Vfx.SHIELD,0,0,1.0,1.0,0.65,{'delay':0.05}]],
 'necro':[[SKULL,0,-0.15,0.95,0.95,0.70,{}],[Vfx.CIRCLE,0,0.1,1.3,0.9,0.70,{}]],
 'gryphon':[[WINGS,0,0.05,2.0,1.25,0.65,{'tone':'steel'}],[P,Vfx.FEATHER,8,190,'steel',{}]],
 'golem':[[WALL,0,0.10,1.45,0.85,0.80,{'mode':1}],[P,Vfx.ROCK,8,230,'earth',{'to':'up','fall':900}]],
 'familiar':[[TORNADO,-0.30,-0.1,0.75,1.10,0.65,{}],[TORNADO,0.30,-0.1,0.75,1.10,0.65,{'delay':0.05}],[P,Vfx.STAR,6,160,'arcane',{}]],
 'serpent':[[SPLASH,0,0,1.15,1.05,0.70,{}],[P,Vfx.DROP,9,210,'venom',{'fall':700}]],
 'dragon':[[WINGS,0,0.1,2.2,1.4,0.70,{}],[Vfx.SHIELD,0,0,1.15,1.05,0.65,{}],[P,Vfx.EMBER,8,180,'amber',{'fall':-160}]],
 'archmage':[[Vfx.CIRCLE,0,0,1.25,1.15,0.75,{}],[Vfx.ARCANE,0,0,1.0,1.0,0.60,{}],[P,Vfx.STAR,8,170,'star',{'to':'in'}]],
 'demon':[[SKULL,0,-0.05,1.35,1.35,0.70,{'mode':1}],[FLAMES,0,-0.15,1.5,1.0,0.75,{}]],
 'phoenix':[[WINGS,0,0,2.2,1.4,0.70,{}],[FLAMES,0,-0.1,1.0,1.1,0.70,{}],[P,Vfx.FEATHER,8,170,'holyfire',{'fall':40}]],
 'wyrm':[[Vfx.ICE,0,0,1.4,1.4,0.65,{}],[SPIKES,0,0,1.7,1.0,0.80,{}]],
 'token_skeleton':[[Vfx.DUST,0,0.1,1.0,0.6,0.50,{'tone':'bone'}],[P,Vfx.BONE,6,180,'bone',{'to':'in'}]],
 'token_wolf':[[SPIRIT,0,0,1.35,1.35,0.55,{'art':true}],[Vfx.RING,0,0,1.2,1.2,0.45,{}]],
 'token_pebble':[[Vfx.DUST,0,0.1,1.1,0.7,0.55,{'tone':'earth'}],[P,Vfx.ROCK,6,200,'earth',{'to':'up','fall':900}]],
 'saboteur':[[Vfx.ARCANE,0,0,1.1,1.1,0.55,{}],[P,Vfx.PLATE,7,180,'gold',{'fall':600}]],
 'sentinel':[[Vfx.SHIELD,0,0,1.35,1.25,0.70,{'tone':'gold'}],[SPLASH,0,0.25,1.4,0.8,0.70,{}]],
 'warlord':[[AXE,-0.10,-0.10,1.25,1.25,0.60,{'turn':0.7,'tone':'steel'}],[P,Vfx.SMOKE,6,150,'bite',{'size':1.3,'fall':-40}]],
}

# The answer of the defender, where the two bodies meet.
const COUNTER={
 'ember_spark':[[Vfx.FIRE,0,0,1.15,1.15,0.45,{}],[P,Vfx.STREAK,9,380,'fire',{}]],
 'stoneguard':[[Vfx.DUST,0,0,1.3,1.0,0.50,{'tone':'earth'}],[P,Vfx.LEAF,8,210,'nature',{}]],
 'wolf':[[Vfx.CLAWS,0,0,1.3,1.3,0.42,{'tone':'bite'}],[P,Vfx.DROP,7,280,'bite',{'fall':760}]],
 'apprentice':[[Vfx.ARCANE,0,0,1.2,1.2,0.55,{}],[P,Vfx.RUNE,7,200,'arcane',{}]],
 'drake':[[FLAMES,0,-0.1,1.1,1.2,0.60,{}],[P,Vfx.EMBER,10,260,'fire',{'fall':-150}]],
 'dryad':[[Vfx.BLOOM,0,0,1.2,1.2,0.65,{'tone':'blossom'}],[Vfx.SLASH,0,0,1.15,1.15,0.36,{'way':true,'turn':0.9}]],
 'panther':[[Vfx.CLAWS,0,0,1.25,1.25,0.40,{}],[Vfx.CLAWS,0,0,1.25,1.25,0.40,{'delay':0.07,'turn':PI/2}],[P,Vfx.SMOKE,7,160,'dark',{'size':1.4}]],
 'beetle':[[Vfx.SLASH,0,0,1.3,1.3,0.36,{'way':true,'turn':PI/2}],[P,Vfx.PLATE,6,280,'gold',{'fall':850}]],
 'firelord':[[Vfx.FIRE,0,0,1.4,1.4,0.55,{}],[FLAMES,0,-0.25,1.3,1.4,0.70,{'delay':0.05}]],
 'frostling':[[Vfx.ICE,0,0,1.2,1.2,0.60,{}],[P,Vfx.SHARD,9,320,'ice',{'fall':600}]],
 'treant':[[ROOTS,0,-0.05,1.3,1.4,0.80,{}],[Vfx.DUST,0,0.3,1.3,0.6,0.50,{'tone':'earth'}]],
 'knight':[[BLADE,0,-0.25,0.8,1.8,0.50,{}],[Vfx.RAYS,0,0,1.4,1.4,0.50,{}]],
 'necro':[[Vfx.VORTEX,0,0,1.3,1.3,0.60,{}],[P,Vfx.SKULL,5,140,'dark',{'fall':-220,'size':0.55}]],
 'gryphon':[[Vfx.CLAWS,0,0,1.3,1.3,0.42,{'tone':'steel'}],[Vfx.BOLT,0,-1.0,0.9,2.2,0.40,{}]],
 'golem':[[SHOCK,0,0,1.8,1.8,0.45,{'way':true}],[Vfx.DUST,0,0.1,1.7,1.0,0.60,{}],[P,Vfx.ROCK,12,380,'earth',{'to':'up','fall':1000}]],
 'familiar':[[Vfx.SLASH,0,0,1.2,1.2,0.34,{'turn':-0.8}],[Vfx.SLASH,0,0,1.2,1.2,0.34,{'turn':2.3,'delay':0.08}],[P,Vfx.STAR,7,210,'arcane',{}]],
 'serpent':[[JAWS,0,0,1.3,1.3,0.42,{}],[SPLASH,0,0.1,1.3,1.2,0.70,{'delay':0.08}]],
 'dragon':[[CONE,0.5,0,2.0,1.3,0.60,{'way':true}],[Vfx.FIRE,0,0,1.5,1.5,0.55,{}]],
 'archmage':[[Vfx.ARCANE,0,0,1.3,1.3,0.55,{}],[PILLAR,0,-0.9,0.8,2.8,0.60,{}]],
 'demon':[[FLAMES,0,-0.2,1.5,1.6,0.70,{}],[Vfx.CRACKS,0,0,1.7,1.7,1.20,{'ground':true}],[P,Vfx.SKULL,5,190,'fire',{'fall':-240,'size':0.6}]],
 'phoenix':[[WINGS,0,0,2.1,1.4,0.55,{}],[Vfx.FIRE,0,0,1.3,1.3,0.55,{}],[P,Vfx.FEATHER,9,250,'holyfire',{'fall':60}]],
 'wyrm':[[SPIKES,0,-0.1,1.7,1.5,0.80,{}],[CONE,0.4,0,1.7,1.2,0.55,{'way':true}]],
 'token_skeleton':[[Vfx.SLASH,0,0,1.1,1.1,0.34,{'way':true,'turn':1.0,'tone':'steel'}],[P,Vfx.BONE,6,240,'bone',{'fall':800}]],
 'token_wolf':[[JAWS,0,0,1.2,1.2,0.42,{}],[SPIRIT,0,-0.1,1.2,1.2,0.45,{'art':true}]],
 'token_pebble':[[Vfx.RING,0,0,1.0,1.0,0.35,{}],[P,Vfx.ROCK,7,280,'earth',{'fall':900}]],
 'saboteur':[[Vfx.BOLT,0,-0.7,0.8,1.8,0.36,{}],[P,Vfx.PLATE,8,300,'gold',{'fall':850}]],
 'sentinel':[[Vfx.SHIELD,0,0,1.3,1.3,0.40,{'tone':'gold'}],[P,Vfx.DROP,10,320,'ice',{'to':'back','fall':700}]],
 'warlord':[[AXE,0,-0.15,1.7,1.7,0.42,{'turn':-0.5,'tone':'steel'}],[Vfx.SLASH,0,0,1.4,1.4,0.38,{'way':true,'turn':0.4}]],
}

# The blow that kills, over the falling body.
const FINISH={
 'ember_spark':[[Vfx.FIRE,0,0,1.7,1.7,0.60,{}],[Vfx.RAYS,0,0,1.9,1.9,0.50,{}],[P,Vfx.STREAK,16,520,'fire',{}]],
 'stoneguard':[[SPIKES,0,0,1.6,1.2,0.90,{'tone':'moss'}],[Vfx.DUST,0,0.3,2.2,1.0,0.70,{'tone':'earth'}],[P,Vfx.LEAF,14,260,'nature',{}]],
 'wolf':[[JAWS,0,0,2.1,2.1,0.55,{'tone':'bite'}],[CLEAVE,0,0,2.8,1.3,0.50,{'turn':-0.62,'tone':'bite','delay':0.10}]],
 'apprentice':[[Vfx.CIRCLE,0,0,1.9,1.9,0.70,{}],[Vfx.ARCANE,0,0,1.8,1.8,0.60,{'delay':0.06}],[P,Vfx.RUNE,14,260,'arcane',{'fall':-160}]],
 'drake':[[CONE,0.5,0,2.6,1.7,0.65,{'way':true}],[Vfx.FIRE,0,0,1.8,1.8,0.60,{'delay':0.06}],[P,Vfx.SMOKE,7,120,'fire',{'size':2.0,'fall':-110}]],
 'dryad':[[Vfx.BLOOM,0,0,2.3,2.3,0.95,{'tone':'blossom'}],[P,Vfx.LEAF,24,300,'blossom',{'fall':-60,'life':1.3}]],
 'panther':[[CLEAVE,0,0,2.7,1.2,0.50,{'turn':-0.75}],[CLEAVE,0,0,2.7,1.2,0.50,{'turn':0.75,'delay':0.09}],[P,Vfx.SMOKE,12,200,'dark',{'size':1.9,'fall':-60}]],
 'beetle':[[CLEAVE,0,0,2.7,1.2,0.50,{'turn':-1.25}],[SHOCK,0,-0.2,2.1,2.1,0.45,{'turn':-PI/2}],[P,Vfx.PLATE,10,420,'gold',{'to':'up','fall':900}]],
 'firelord':[[FLAMES,-0.55,-0.30,1.0,1.7,0.85,{}],[FLAMES,0,-0.45,1.2,2.2,0.90,{'delay':0.05}],[FLAMES,0.55,-0.30,1.0,1.7,0.85,{'delay':0.10}],[P,Vfx.EMBER,22,520,'fire',{'to':'up','fall':500}]],
 'frostling':[[Vfx.ICE,0,0,1.8,1.8,0.70,{}],[Vfx.RING,0,0,2.2,2.2,0.45,{'delay':0.16}],[P,Vfx.SHARD,20,480,'ice',{'fall':700}]],
 'treant':[[ROOTS,0,-0.25,2.1,2.1,1.15,{}],[Vfx.DUST,0,0.4,2.1,0.8,0.65,{'tone':'earth'}],[P,Vfx.LEAF,16,240,'nature',{'fall':150}]],
 'knight':[[BLADE,0,-0.45,1.3,3.0,0.70,{}],[PILLAR,0,-0.9,1.5,3.8,0.75,{}],[Vfx.CRACKS,0,0,1.8,1.8,1.40,{'ground':true}]],
 'necro':[[SKULL,0,0,1.5,1.5,1.00,{'rise':0.9}],[Vfx.VORTEX,0,0,2.1,2.1,0.75,{}],[P,Vfx.BONE,9,330,'bone',{'to':'up','fall':900}]],
 'gryphon':[[Vfx.BOLT,-0.35,-1.3,1.2,3.0,0.45,{}],[Vfx.BOLT,0.35,-1.3,1.2,3.0,0.45,{'delay':0.08}],[Vfx.CLAWS,0,0,1.9,1.9,0.50,{'tone':'steel'}],[P,Vfx.FEATHER,14,300,'steel',{}]],
 'golem':[[SHOCK,0,0,2.7,2.3,0.50,{'turn':PI/2}],[Vfx.CRACKS,0,0,2.9,2.4,2.00,{'ground':true}],[WALL,0,0.15,2.0,1.1,0.85,{'delay':0.05,'mode':1}],[P,Vfx.ROCK,22,560,'earth',{'to':'up','fall':1200}]],
 'familiar':[[TORNADO,0,-0.30,1.6,2.2,0.85,{}],[CLEAVE,0,0,2.4,1.0,0.45,{'turn':0.35}],[P,Vfx.STAR,12,300,'arcane',{}]],
 'serpent':[[SPLASH,0,0.05,2.2,2.0,0.95,{}],[SKULL,0,0,1.3,1.3,1.00,{'rise':0.8,'delay':0.12,'mode':2}],[P,Vfx.DROP,18,380,'venom',{'fall':800}]],
 'dragon':[[WINGS,0,-0.1,3.6,2.4,0.90,{}],[Vfx.FIRE,0,0,2.4,2.4,0.80,{}],[Vfx.RAYS,0,0,2.6,2.6,0.60,{}],[P,Vfx.EMBER,24,420,'amber',{'fall':-140}]],
 'archmage':[[Vfx.ARCANE,0,-0.55,1.2,1.2,0.55,{}],[Vfx.ARCANE,-0.5,0.3,1.2,1.2,0.55,{'delay':0.08}],[Vfx.ARCANE,0.5,0.3,1.2,1.2,0.55,{'delay':0.16}],[PILLAR,0,-1.0,1.7,4.0,0.80,{'delay':0.10}],[P,Vfx.STAR,18,360,'star',{}]],
 'demon':[[SKULL,0,-0.2,2.1,2.1,0.95,{'mode':1}],[FLAMES,0,-0.4,2.2,2.3,0.95,{}],[Vfx.CRACKS,0,0,2.7,2.7,2.20,{'ground':true}]],
 'phoenix':[[WINGS,0,-0.2,3.2,2.2,0.90,{'rise':0.5}],[PILLAR,0,-1.0,1.3,4.0,0.85,{}],[P,Vfx.FEATHER,20,330,'holyfire',{'fall':-40,'life':1.3}]],
 'wyrm':[[SPIKES,0,-0.1,2.7,2.1,1.10,{}],[Vfx.BLIZZARD,0,0,3.0,1.9,0.90,{}],[Vfx.ICE,0,0,2.2,2.2,0.75,{'delay':0.08}],[P,Vfx.SHARD,24,520,'ice',{'fall':650}]],
 'token_skeleton':[[CLEAVE,0,0,2.2,0.9,0.42,{'turn':-0.35,'tone':'bone'}],[P,Vfx.BONE,12,320,'bone',{'fall':850}]],
 'token_wolf':[[JAWS,0,0,1.8,1.8,0.50,{}],[SPIRIT,0,-0.1,2.0,2.0,0.80,{'art':true,'rise':0.6}]],
 'token_pebble':[[Vfx.RING,0,0,1.5,1.5,0.42,{}],[Vfx.DUST,0,0.2,1.7,0.9,0.60,{}],[P,Vfx.ROCK,12,340,'earth',{'fall':950}]],
 'saboteur':[[Vfx.FIRE,0,0,1.5,1.5,0.50,{}],[Vfx.RING,0,0,2.0,2.0,0.40,{}],[Vfx.BOLT,0,-0.9,1.0,2.4,0.40,{'delay':0.10}],[P,Vfx.PLATE,16,480,'gold',{'to':'up','fall':900}]],
 'sentinel':[[Vfx.SHIELD,0,0,1.8,1.8,0.50,{'tone':'gold'}],[SPLASH,0,0.1,2.4,2.0,0.95,{'delay':0.06}],[SHOCK,0,0,2.2,2.2,0.45,{'way':true}]],
 'warlord':[[AXE,0,-0.25,2.5,2.5,0.60,{'turn':0.25,'tone':'steel'}],[CLEAVE,0,0,2.9,1.4,0.52,{'turn':1.2,'delay':0.06}],[Vfx.DUST,0,0.3,2.2,1.0,0.65,{'tone':'earth'}],[P,Vfx.DROP,16,440,'bite',{'fall':850}]],
}

# While the card is in the air: the place where it will land gets ready.
const HERALD={
 'ember_spark':[[Vfx.FLARE,0,0,1.1,1.1,0.65,{}],[P,Vfx.EMBER,10,230,'fire',{'to':'in'}]],
 'stoneguard':[[ROOTS,0,0.25,1.1,0.7,0.90,{'tone':'nature'}],[P,Vfx.ROCK,7,200,'moss',{'to':'up','fall':700}]],
 'wolf':[[Vfx.FLARE,0,-0.65,1.4,1.4,0.65,{'tone':'spirit'}],[P,Vfx.LEAF,8,190,'nature',{'to':'in'}]],
 'apprentice':[[Vfx.CIRCLE,0,0,1.35,1.35,0.72,{}],[P,Vfx.RUNE,7,150,'arcane',{'to':'up','fall':-80}]],
 'drake':[[Vfx.CIRCLE,0,0,1.3,1.0,0.72,{'ground':true}],[P,Vfx.EMBER,12,190,'fire',{'to':'up','fall':-140}]],
 'dryad':[[Vfx.BLOOM,0,0,1.5,1.5,0.80,{'tone':'blossom'}],[P,Vfx.LEAF,12,210,'blossom',{'to':'in'}]],
 'panther':[[Vfx.VORTEX,0,0,1.5,1.5,0.85,{}],[P,Vfx.SMOKE,9,150,'dark',{'size':1.6,'fall':-40}]],
 'beetle':[[Vfx.CIRCLE,0,0,1.2,1.2,0.70,{'ground':true}],[P,Vfx.PLATE,9,240,'gold',{'to':'in'}]],
 'firelord':[[Vfx.CRACKS,0,0,1.8,1.5,1.20,{'ground':true}],[P,Vfx.EMBER,16,260,'fire',{'to':'up','fall':-200}]],
 'frostling':[[Vfx.CIRCLE,0,0,1.4,1.1,0.72,{'ground':true}],[P,Vfx.SHARD,12,240,'ice',{'to':'in'}]],
 'treant':[[ROOTS,0,0.25,1.7,0.9,0.95,{}],[Vfx.CRACKS,0,0,1.7,1.4,1.30,{'ground':true,'tone':'earth'}]],
 'knight':[[PILLAR,0,-1.3,1.25,4.2,0.92,{}],[P,Vfx.STAR,8,170,'gold',{'to':'in'}]],
 'necro':[[Vfx.VORTEX,0,0.1,1.7,1.2,0.90,{'ground':true}],[P,Vfx.BONE,8,280,'bone',{'to':'up','fall':800}]],
 'gryphon':[[TORNADO,0,-0.3,1.5,2.0,0.78,{}],[P,Vfx.FEATHER,10,220,'steel',{'fall':60}]],
 'golem':[[Vfx.CRACKS,0,0,1.9,1.7,1.30,{'ground':true}],[P,Vfx.ROCK,12,320,'earth',{'to':'up','fall':900}]],
 'familiar':[[TORNADO,-0.3,-0.1,0.7,1.2,0.72,{}],[TORNADO,0.3,-0.1,0.7,1.2,0.72,{'delay':0.05}],[P,Vfx.STAR,8,180,'arcane',{}]],
 'serpent':[[SPLASH,0,0.15,1.7,1.25,1.10,{'ground':true}],[P,Vfx.DROP,8,230,'venom',{'to':'up','fall':700}]],
 'dragon':[[Vfx.CIRCLE,0,0,2.4,2.0,0.75,{'ground':true}],[FLAMES,0,-0.2,1.8,1.6,0.70,{'delay':0.15}],[P,Vfx.EMBER,18,260,'amber',{'to':'in'}]],
 'archmage':[[Vfx.CIRCLE,0,-1.1,1.9,0.8,0.80,{}],[Vfx.ARCANE,0,-1.1,1.2,1.2,0.75,{}],[P,Vfx.STAR,16,250,'star',{'to':'in'}]],
 'demon':[[Vfx.CIRCLE,0,0,2.5,2.5,0.80,{'ground':true}],[FLAMES,0,-0.2,1.8,1.8,0.72,{'delay':0.12}],[Vfx.CRACKS,0,0,2.4,2.4,1.40,{'ground':true}]],
 'phoenix':[[PILLAR,0,-1.3,1.25,4.2,0.92,{}],[P,Vfx.FEATHER,14,200,'holyfire',{'fall':90,'life':1.2}]],
 'wyrm':[[Vfx.BLIZZARD,0,0,3.2,2.2,0.90,{}],[Vfx.CIRCLE,0,0,2.3,2.3,0.75,{'ground':true}]],
 'token_skeleton':[[Vfx.DUST,0,0.3,1.2,0.6,0.60,{'tone':'earth'}],[P,Vfx.BONE,6,240,'bone',{'to':'up','fall':800}]],
 'token_wolf':[[ORB,0,-0.8,0.8,0.8,0.75,{}],[P,Vfx.STAR,8,160,'spirit',{'to':'in'}]],
 'token_pebble':[[Vfx.DUST,0,0.3,1.0,0.5,0.55,{}],[P,Vfx.ROCK,6,210,'earth',{'to':'up','fall':900}]],
 'saboteur':[[Vfx.ARCANE,0,0,1.1,1.1,0.60,{}],[P,Vfx.PLATE,8,220,'gold',{'to':'up','fall':700}]],
 'sentinel':[[SPLASH,0,0.15,1.6,1.1,0.95,{'ground':true}],[Vfx.SHIELD,0,0,1.1,1.1,0.72,{'tone':'gold'}]],
 'warlord':[[Vfx.DUST,0,0.3,2.0,0.9,0.75,{'tone':'earth'}],[FLAMES,0,-0.1,1.3,1.2,0.65,{'delay':0.10}],[P,Vfx.EMBER,12,230,'bite',{'to':'up','fall':-120}]],
}

# What sets apart the cards that share an element, on top of tavern_signatures.gd.
const ACCENT={
 'attack':{
  'golem':[[Vfx.CRACKS,0,0.2,2.0,1.4,1.10,{'ground':true}]],
  'token_wolf':[[ORB,0,-0.7,0.8,0.8,0.50,{}]],
  'phoenix':[[FLAMES,0,-0.1,1.2,1.4,0.55,{}]],
 },
 'strike':{
  'token_wolf':[[SPIRIT,0,-0.1,1.7,1.7,0.55,{'art':true}]],
  'drake':[[P,Vfx.SMOKE,6,130,'fire',{'size':1.7,'fall':-110}]],
  'firelord':[[SPLASH,0,0.1,2.0,1.6,0.90,{}]],
  'wyrm':[[Vfx.BLIZZARD,0,0,2.7,1.8,0.80,{}]],
  'archmage':[[P,Vfx.STAR,14,300,'star',{}]],
 },
 'arrive':{
  'dragon':[[Vfx.RAYS,0,0,2.9,2.9,0.90,{}],[Vfx.CRACKS,0,0,3.0,2.7,2.20,{'ground':true}]],
  'wyrm':[[SPIRIT,0,-0.2,2.5,2.5,1.05,{'art':true,'rise':0.3}],[Vfx.BLIZZARD,0,0,3.8,2.4,1.10,{}]],
 },
 'ability':{
  'demon':[[SKULL,0,-0.5,2.3,2.3,1.10,{'rise':0.5,'mode':1}],[Vfx.CRACKS,0,0,2.9,2.7,2.00,{'ground':true}]],
  'frostling':[[Vfx.ICE,0,-0.1,1.7,1.7,0.70,{}],[P,Vfx.SHARD,10,260,'ice',{'fall':120}]],
  'wyrm':[[SPIRIT,0,-0.3,2.8,2.8,1.15,{'art':true}],[Vfx.ICE,0,0,2.6,2.6,0.90,{}]],
  'golem':[[SHOCK,0,0,2.4,2.4,0.50,{'turn':-PI/2}],[Vfx.CRACKS,0,0,2.6,2.2,1.80,{'ground':true}]],
 },
}

# What a shield is made of. The number is the drawing of the plates in the DOME shader:
# 0 hexagons (hero), 1 mossy rubble, 2 beetle shell, 3 bark, 4 granite blocks,
# 5 sun of the knight, 6 moons of the spectral pack. Armour of the hero: 7 crystal faces,
# 8 flames of the solar power, 9 layers of the ground, 10 the round shields
# of the phalanx.
const DOME_DRAWING={'stoneguard':1,'beetle':2,'treant':3,'golem':4,'knight':5,'token_wolf':6}
# Cards and powers that give armour to the hero: drawing, tone, particle, fall.
const ARMOR={'barrier':[0,'gold',Vfx.STAR,-60],'stoneguard':[1,'moss',Vfx.LEAF,60],'crystal':[7,'ice',Vfx.SHARD,120],'solar':[8,'fire',Vfx.EMBER,-160],'power':[9,'earth',Vfx.ROCK,420],'sentinel':[10,'ice',Vfx.DROP,300]}
const DOME_TONE={'stoneguard':'moss','beetle':'gold','treant':'nature','golem':'earth','knight':'holyfire','token_wolf':'spirit'}
const DOME_PIECES={'stoneguard':Vfx.LEAF,'beetle':Vfx.PLATE,'treant':Vfx.DROP,'golem':Vfx.ROCK,'knight':Vfx.STREAK,'token_wolf':Vfx.STAR}

# How each body carries the same kind of attack: height of the arc, recoil, side curve,
# extra size and tremble. All of it is zero again on the contact.
const GAIT={
 'ember_spark':[30,8,46,0.10,3.0],'stoneguard':[0,14,0,0.02,2.0],'wolf':[0,26,-34,0.06,0.0],'apprentice':[10,4,18,0.03,0.0],
 'drake':[16,10,-22,0.05,1.5],'dryad':[6,2,-30,0.04,0.0],'panther':[0,18,0,0.0,0.0],'beetle':[-8,34,0,0.07,4.0],
 'firelord':[22,6,26,0.10,2.5],'frostling':[4,6,-12,0.02,3.5],'treant':[0,0,0,0.09,5.0],'knight':[18,16,10,0.05,0.0],
 'necro':[12,2,38,0.0,1.0],'gryphon':[34,0,60,0.04,0.0],'golem':[46,20,0,0.12,6.0],'familiar':[-14,10,72,0.03,0.0],
 'serpent':[0,22,54,0.02,0.0],'dragon':[8,24,0,0.14,3.0],'archmage':[30,0,0,0.08,0.0],'demon':[60,12,-40,0.18,4.5],
 'phoenix':[54,0,-80,0.10,0.0],'wyrm':[4,18,20,0.12,5.5],'token_skeleton':[0,12,-16,0.0,7.0],'token_wolf':[24,14,40,0.02,0.0],
 'token_pebble':[60,4,-20,0.0,1.0],'saboteur':[80,2,34,-0.04,4.0],'sentinel':[-4,40,0,0.06,1.0],'warlord':[26,30,24,0.15,3.5],
}
