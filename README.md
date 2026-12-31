# Duelo das Lendas

Jogo de cartas tático em **Godot 4.5.2 / GDScript**, com duelos em tempo real contra a IA.

[Jogar Duelo das Lendas](https://mariomarques01.github.io/dungeon/)

## Como jogar

Arraste uma criatura da mão para o seu lado do tabuleiro. Uma criatura pode atacar inimigos, inclusive a mesa rival, assim que é invocada. **Escudo Celestial** absorve o primeiro dano recebido pela criatura e se quebra. O Guardião de Musgo tem esse escudo e a mesa continua disponível como alvo. Para atacar, arraste a criatura até o alvo ou toque na criatura e depois em um alvo destacado. O grande coração marca onde a mesa rival é atacada: é um cristal vermelho em brasa, cujos ombros escorrem até virar a própria borda da metade rival; ele bate o duelo inteiro, mais rápido quando a vida está baixa, e tem 30 cacos, um por ponto de vida, que se soltam a cada dano enquanto a borda se apaga. Quando ela pode ser atingida, o tecido ondula e o coração da vida pulsa: solte ou toque em qualquer ponto livre do tecido, no próprio coração ou nos ombros dele. Se o rival não tiver criaturas, a metade inteira dele é o alvo. Toque novamente no atacante ou em uma área vazia para cancelar. Suas ordens saem uma de cada vez, em sequência rápida; as criaturas que esperam mostram **Preparado**, e o rival aguarda um instante (até 0,8 s) o seu golpe terminar. A criatura recarrega por 5 segundos após usar seus ataques disponíveis ou ser congelada. **Fúria dos Ventos** permite dois ataques antes da recarga. Arraste um feitiço até seu alvo; feitiços sem alvo podem ser soltos sobre o tabuleiro. Jogadas inválidas devolvem a carta sem gastar mana. Segure uma carta ou criatura para ler seus detalhes.

Escolha a IA no menu antes de duelar. A Fácil age a cada 4,5 s e mantém o foco nas trocas do tabuleiro. A Normal age a cada 3 s. A Difícil age a cada 2 s, prioriza a mesa quando pode. Esses intervalos usam o relógio de combate.

**Leitura do combate.** O rival anuncia cada ataque 1,4 s antes de sair (nunca menos de 0,9 s): o atacante ganha um contorno vermelho, uma seta aponta o alvo e a etiqueta na ponta dela diz quanto dói, com uma caveira se o golpe matar. Congelar, atordoar ou destruir a criatura nesse intervalo evita o golpe. Ao mirar com a sua criatura, a etiqueta sobre ela mostra o que o revide vai custar; feitiços em área mostram a perda de cada inimigo. A ordem de ataque pode ser dada até 1,5 s antes de a criatura ficar pronta.

**Defesa.** Quando um golpe vem, um escudo azul aparece sobre a sua carta ou o seu coração. Toque nele, ou no botão fixo **DEFESA** perto do coração, ou use a barra de espaço, para tirar 2 do golpe. É sempre grátis e recarrega em 8 s; o botão enche enquanto isso, e o alvo não mostra escudo. O contorno que se fecha marca o tempo até o golpe. Tocar no último instante, com o escudo dourado, dá uma defesa **PERFEITA**: é só comemoração, o valor é o mesmo. A criatura pronta para atacar também defende ao toque; se você arrastar o dedo para fora da carta, vira ordem de ataque e a defesa volta. Um feitiço para aliados já selecionado continua mirando nela. Se o ataque for evitado, a defesa volta. Até a primeira defesa, uma dica aparece e o rival espera 1,4 s a mais (até três vezes por duelo). O desenho e as áreas de toque ficam em `godot/scripts/tavern_guard.gd`.

**Cartas.** Todas usam o mesmo desenho: custo no topo, ilustração larga, nome, regra e um medalhão com o símbolo da habilidade. A cor do fundo mostra o elemento. Ataque e vida aparecem nos cantos de baixo quando a carta é selecionada, arrastada ou aberta para leitura; no campo, a criatura mostra os dois o tempo todo. O nome da habilidade fica na leitura. As molduras saem de `scripts/art/make_card_ui.py`.

**Três proteções, três sinais.** Escudo azul: a defesa por toque. Moldura dourada com uma gema em cada canto: o Escudo Celestial da criatura, sem número. Placa de metal: a armadura da mesa, que é vida extra.

**Ritmo do duelo.** Aos 1:30 chega a **Maré de Energia** (1 de energia a cada 2 s). Aos 3:00 começa a **Tempestade Final** (1 a cada 1,5 s): a cada 8 s um raio atinge as duas mesas, um ponto mais forte por vez. A mesa com menos vida é atingida primeiro, e por isso quem está na frente vence. O relógio abaixo do nome do rival mostra o que vem a seguir; toque nele para ler a regra.

**Mesa viva.** Ninguém se senta à mesa: cada metade é a vida de quem joga. Ela racha da borda para o rio conforme a vida cai e assume a matéria dos golpes que levou (fogo queima, água congela, natureza cria raízes, vento eletriza, terra só quebra). Perto do fim, pedaços caem; na derrota, a metade se parte em duas. A sua vida fica num coração pequeno de cristal, e a borda sai dele pelos dois lados e contorna a sua metade até o rio, onde começa a do rival. A borda é a vida: apaga do rio para o coração. O código está em `godot/scripts/tavern_table.gd` e a arte em `scripts/art/living_table.py`.

**Grande coração.** `godot/scripts/tavern_heart.gd` desenha o coração, os ombros e as duas bordas como uma peça só de cristal. O coração mantém a forma em qualquer tela; só os ombros esticam até a borda. Os primeiros 24% da borda rival são os ombros, os últimos a apagar. Os sombreadores dão a batida, o fogo interno, o reflexo que anda e as fagulhas; com movimento reduzido fica tudo parado. As texturas do cristal, da mesa, da sala e das molduras saem da imagem que o usuário enviou como alvo, por `scripts/art/ember_arena.py imagem.png`. A mesa guarda na transparência onde a sala aparece (de metade a inteiro). A sala de tijolo é só do tema Castelo; Masmorra e Floresta usam as próprias pinturas, escurecidas, com a mesma mesa.

**Cenas do duelo.** A partida abre com os dois lados frente a frente (um toque pula). A energia gasta voa da barra até a carta, golpes rápidos deixam rastro do corpo, e criaturas feridas mostram rachaduras. Cada combo de elemento e cada queda de mesa tem cena própria; `tests/tavern_match.gd` falha se duas se repetirem. "Movimento reduzido" desliga a abertura, a energia em voo e os rastros.

**Despertar.** Na primeira vez que um lado chega a 15 de vida ou menos, ele desperta. Uma faixa anuncia o poder 1,6 s antes, e o rival não age nesse tempo.

| Lado | Despertar | Efeito |
| --- | --- | --- |
| Você | Última Chama | 2 de energia e 3 de armadura |
| Brasa | Coração em Chamas | 2 de dano às suas criaturas |
| Musgár | Bosque Desperto | Cura 5 e dá +1/+1 ao campo dele |
| Granito | Pele de Montanha | 6 de armadura e um Escudo Celestial |
| Zéfira | Olho do Furacão | Criaturas prontas e 3 de energia |
| Névia | Inverno Súbito | 2 de dano e gelo nas suas 2 mais fortes, 4 de armadura |
| Malgruk | Pacto Final | Rouba 2 de vida (nunca o último ponto) e ergue 2 Esqueletos |

O indicador **Próxima carta** mostra o topo do baralho, o tempo até a compra e a quantidade restante. Durante a partida, use **Emotes** para exibir uma das quatro reações e **Pausa** ou `Esc` para suspender o duelo. Volte pelo botão **Continuar** ou por `Esc`; **Desistir do duelo** pede um segundo toque e conta como derrota.

Uma carta solta enquanto outra ainda está no ar espera a vez com o selo **A seguir**, e um ataque contra um alvo ocupado sai assim que o golpe anterior acerta. A energia de uma carta em voo fica reservada. Segurar uma carta para ler congela regras e efeitos juntos. Cada mudança de estado aparece escrita sobre a criatura (`+2/+2`, `CONGELADA`, `ATORDOADA`, `SEM ESCUDO`).

Cada mesa começa com 30 de vida. Cada jogador tem um baralho de 30 cartas, quatro cartas na mão e espaço para cinco criaturas no campo. Você começa com 1 de energia e recupera 1 a cada 3 segundos de jogo, até 10 (mais rápido no fim do duelo). Sua mão inicial tem ao menos uma criatura de custo 1 ou 2. Ao jogar uma carta, ela volta ao fundo do baralho e a próxima ocupa seu lugar na mão.

Toque em uma carta pronta e escolha **Trocar · 1 energia** para colocá-la no fundo do baralho e receber a carta do topo no mesmo espaço. Ao selecionar uma criatura pronta para atacar ou um feitiço com alvo, os alvos válidos ficam destacados. Cada criatura mostra ataque em dourado e vida atual em vermelho.

Com 10/10 de energia, toque em **Lançar Erupção Solar** na barra abaixo da mão. A habilidade consome os 10 pontos, causa 6 de dano à mesa rival e concede 4 de armadura à sua mesa. Você também pode guardar a carga para jogar cartas.

### Campanha

**Campanha** no menu reúne 12 duelos em três caminhos. Cada duelo tem um rival e uma condição própria, como armadura extra ou criaturas já em campo. A primeira vitória paga o prêmio do duelo; três deles dão uma carta nova: Goblin Sabotador, Sentinela do Farol e Senhor da Horda. A campanha não altera troféus. Os duelos ficam em `CAMPAIGN`, em `godot/scripts/tavern_rules.gd`.

### Habilidades únicas e combo

Cada uma das 41 cartas tem uma habilidade com nome próprio, escrita na própria carta. Exemplos: **Bote das Sombras** (Pantera ataca sem contra-ataque), **Punho Sísmico** (Colosso atordoa o alvo), **Rasante Trovejante** (Grifo fere as outras criaturas), **Renascer** (Fênix volta uma vez com 2 de vida). As regras ficam em `on_attack`, `on_kill`, `on_break`, `on_spell`, `battlecry` e `deathrattle` no `cards.json`.

**Peso das cartas.** A carta jogada cai no espaço e vira a criatura na hora: achata, assenta, acende o contorno do espaço na cor do elemento e faz as vizinhas pularem. Quem ataca se inclina e projeta sombra; quem apanha é empurrado e gira. Na morte, a ilustração se parte em cacos próprios de cada criatura. O rio toma por uns segundos a cor da última carta jogada, e a carta nova vem do monte **Próxima**. A luz dos golpes fica atrás das criaturas ou mantém a cor, para a arte continuar legível. Com movimento reduzido, tudo fica parado (`godot/scripts/tavern_body.gd`).

**Efeitos únicos.** Chegada, ataque, impacto, defesa, revide, golpe final, escudo e habilidade são próprios de cada carta (`godot/scripts/tavern_recipes.gd` e `tavern_signatures.gd`). `tests/tavern_fx.gd` compara as formas, sem olhar a cor, e falha se duas cartas repetirem o mesmo efeito.

**Combo elemental:** duas cartas seguidas do mesmo elemento liberam um bônus. Fogo causa 2 à mesa rival, Água congela uma criatura, Terra dá 3 de armadura, Vento dá 1 de energia e Natureza cura 3. Vale para os dois lados. O medalhão ao lado da energia mostra o elemento preparado.

**Controles rápidos:** toque duas vezes em uma carta para jogá-la. Uma carta solta durante o intervalo de 1 s entre jogadas espera e entra sozinha. Soltar perto de um alvo válido conta como acerto.

O conjunto tem **41 cartas colecionáveis**: 25 criaturas e 16 feitiços, além de três fichas de invocação. Há Escudo Celestial, Fúria dos Ventos, Veneno, Roubo de Vida, efeitos ao entrar e efeitos ao morrer. Ataques entre criaturas causam dano simultâneo. Feitiços de alvo, dano em área, cura, armadura, congelamento, compra e fortalecimento têm regras próprias.

Ao carregar um perfil antigo com armadilhas, o jogo preenche as vagas com cartas iniciais, preserva as cartas válidas e mantém um baralho de 30 cartas.

A coleção permite adicionar cartas, remover pelo contador e restaurar o baralho inicial. O limite é de duas cópias por carta e uma cópia por lendária. Baús desbloqueiam cartas para o grimório.

## Visual e animações

Tabuleiro pintado, versões horizontal e vertical, cartas físicas com molduras e ilustrações próprias, retratos de criaturas no campo, setas de ataque, alvos válidos destacados, invocações, investidas, partículas elementais, efeitos de dano/cura, escudos e animações de morte. A mão é apresentada em leque; passar o mouse ou selecionar eleva a carta.

As referências de Hearthstone orientaram a composição e o gênero. As artes, nomes e regras do projeto são próprios. Não são usados assets, logos ou personagens dessa franquia.

## Progresso e áudio

Vitórias, derrotas, moedas, XP e baralho são salvos neste navegador. O perfil usa `dungeon_tavern_v3`. O salvamento na nuvem está pronto e desligado: veja `docs/nuvem.md`. A migração também se aplica ao restaurar uma cópia de segurança.

Efeitos gravados por elemento e trilha orquestral em loop, com mute e controle de velocidade. Créditos em Configurações → Créditos e licenças, `docs/licencas.md` e `godot/assets/v2/audio/CREDITS.txt`.

Cada carta tem coreografia e sons próprios. O elemento dá cor e matéria; a habilidade dá a forma. `godot/scripts/tavern_signatures.gd` define como a criatura se move, o que surge na invocação, no ataque, na defesa e quando a habilidade dispara.

Nenhum efeito sonoro pode soar como acorde: magia, metal e luz são feitos de estilhaços, sopro e choque, não de notas. `python3 scripts/art/check_chords.py godot/tavern_assets/premium/*/*.ogg --max 0.15` aponta notas simultâneas. Os uivos dos lobos e do Senhor da Horda ainda aparecem na lista, mas são uma voz só. A trilha musical fica fora dessa regra.

Os sons por carta (`in_`, `atk_`, `def_`, `abl_`, `sp_`) começam no gesto e já trazem o contato gravado no instante do golpe: 0,34 s no ataque (`ATTACK_IMPACT`) e 0,42 s no feitiço (`CAST_IMPACT`). Ao mudar um desses tempos, gere os sons de novo. Um limitador na página evita distorção quando vários golpes coincidem. O volume do dano segue em quatro tamanhos de explosão. Molduras, texturas e sons podem ser refeitos com Python:

```sh
python3 scripts/art/make_card_ui.py godot/tavern_assets/premium
python3 scripts/art/make_fx_textures.py godot/tavern_assets/premium
python3 scripts/art/make_sfx.py godot/tavern_assets/premium/sfx
python3 scripts/art/make_card_sfx.py godot/tavern_assets/premium/cards
```

A marca **Duelo das Lendas** sai de `scripts/art/make_brand.py`: ele recorta o emblema da pintura inicial (`web/pwa/logo.webp`, tela de carregamento), monta os ícones e apaga os rótulos pintados nos botões; o jogo escreve os rótulos na resolução da tela. Precisa da pintura original com rótulos (`git show ae55f5c:godot/tavern_assets/menu/home.jpg`).

As telas de vitória e derrota usam as pinturas em `godot/tavern_assets/result`. `scripts/art/make_result_art.py` separa fundo e placas e apaga os números pintados; o jogo escreve troféus, moedas, XP e baú. As placas mantêm a proporção em qualquer tela, e só o fundo estica.

## Desenvolvimento

Importe `godot/project.godot` no Godot 4.5.2. O jogo ativo usa:

- `godot/scripts/tavern_rules.gd`: regras, recursos, combate e decisões da IA.
- `godot/scripts/tavern_game.gd`: entrada por mouse/toque, arraste, turnos e persistência.
- `godot/scripts/tavern_view.gd`: composição responsiva, cartas, tabuleiro e animações.
- `godot/tavern_assets/cards.json`: definições das cartas.
- `godot/tavern_assets`: ilustrações e molduras.

```sh
godot --headless --path godot --editor --import
godot --headless --path godot --script "$PWD/tests/tavern_rules.gd"
mkdir -p web/godot
godot --headless --path godot --export-release Web ../web/godot/index.html
python3 -m http.server 8766 --directory web
```

As versões de Android, Windows e Linux usam os outros perfis de exportação. O caminho até as lojas está em `docs/venda.md`.

## Verificação no navegador

Com Chromium disponível:

```sh
npm install --prefix /tmp/dungeon-browser playwright-core
NODE_PATH=/tmp/dungeon-browser/node_modules node tests/tavern_browser.cjs
```

`tests/tavern_match.gd` cobre a defesa, o relógio do duelo e os despertares, e falha se dois despertares repetirem as mesmas formas.

O teste joga por gestos reais: arraste inválido, invocação, ataque imediato à mesa, ataque entre criaturas, feitiços com alvo, partida completa, recompensa, persistência e arraste por toque no celular. `DUNGEON_URL`, `SCREENSHOT_DIR` e `CHROMIUM_PATH` podem ser definidos. `?qa=1` expõe um retrato somente de leitura do estado do motor para as verificações; não injeta jogadas.

O GitHub Actions executa os testes de regras e publica o Godot no Pages com pacotes exclusivos por tentativa e arquivos com versão, com redirecionamentos de `/classic/` e `/godot/` para o jogo.

As texturas usam compressão com qualidade 0,78. `scripts/optimize_web.py` separa o motor do pacote de cartas usando nomes derivados do conteúdo: atualizar o jogo não invalida o download do motor. Os arquivos grandes são guardados no Cache Storage quando disponível; a abertura continua normalmente se o navegador negar armazenamento. A primeira visita ainda precisa baixar e inicializar o motor WebAssembly.

`tests/loading_browser.cjs` verifica primeira abertura, reabertura sem downloads grandes, armazenamento indisponível e toques/arraste em uma tela móvel com densidade 3. O controle web por toque usa coordenadas relativas ao canvas para compensar resolução e posição da tela, incluindo cancelamento do gesto.

Os efeitos ficam em `godot/scripts/tavern_vfx.gd`: um único shader desenha explosões, raios, gelo, vórtices, garras e escudos, com nós e partículas reutilizados. O dano define a potência (1–2, 3–4, 5–7, 8+), que controla tamanho, tremor, clarão e som. `tavern_fx.gd` mantém os estados das criaturas. Cada feitiço tem sua sequência: meteoros em área, raios ramificados, nevasca, projéteis de gelo, mísseis, raízes, cura, bênção, lâmina, vórtice, invocação de lobos, compra e cristal de mana. Criaturas possuem entradas por família, avanço/recuo, reação ao dano e morte; escudos, bloqueios, armadura e congelamento têm efeitos próprios. O áudio de manuseio é uma gravação curta e discreta de papel, com eventos separados para invocação e impacto.

`godot --headless --path godot --script "$PWD/tests/tavern_fx.gd"` exercita as 44 sequências de cartas e fichas com alvos legais e confirma que cada ação conclui e libera a interação. O teste do navegador também verifica o som de papel e a ausência do antigo som genérico de carga.

Ao escolher uma carta, a elevação é suave e o elemento aparece fora da moldura, incluindo uma manifestação acima dela. Ao arrastar, a carta mantém sua aura e deixa um rastro da mesma cor; criaturas exibem um círculo no ponto de chegada. A aura acompanha quem ataca e reaparece no defensor ao receber dano ou bloquear. Conjuradores permanecem em posição enquanto lançam o ataque; criaturas corpo a corpo avançam até o alvo. O teste das 38 cartas também exercita os ataques das criaturas.

O painel de resultado fica numa camada acima de todas as imagens e efeitos, com medalha e recompensas em espaços próprios. A rotação preserva o duelo, recalcula a proporção para preencher o canvas e mantém a mão visível no horizontal. Os controles laterais têm margem extra para telas com recorte.

Impactos ampliados iluminam o cenário e deixam reflexos/brasas, gelo nas bordas, raízes ou energia residual. Durante o combate, uma projeção da criatura ultrapassa a moldura. A derrota usa fragmentos do próprio retrato, com queima, estilhaçamento ou desintegração conforme o elemento recebido, incluindo o contra-ataque. O áudio diferencia golpes leves/pesados, mordidas, madeira, pedra, armadura e ruptura de escudo; ataques em área não empilham o mesmo som para cada alvo.
