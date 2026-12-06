# Dungeon — Duelos da Taverna

Jogo de cartas tático em **Godot 4.4.1 / GDScript**, com duelos em tempo real contra a IA.

[Jogar Duelos da Taverna](https://mariomarques01.github.io/dungeon/)

## Como jogar

Arraste uma criatura da mão para o seu lado do tabuleiro. Uma criatura pode atacar inimigos, inclusive o herói rival, assim que é invocada. **Escudo Celestial** absorve o primeiro dano recebido pela criatura e se quebra. Os ataques automáticos estão ligados por padrão e podem ser desligados nas configurações. A criatura recarrega por 5 segundos após usar seus ataques disponíveis ou ser congelada. **Fúria dos Ventos** permite dois ataques antes da recarga. Arraste um feitiço até seu alvo; feitiços sem alvo podem ser soltos sobre o tabuleiro. Jogadas inválidas devolvem a carta sem gastar mana. Segure uma carta ou criatura para ler seus detalhes.

Escolha a IA na taverna antes de duelar. A Fácil age a cada 4,5 s e mantém o foco nas trocas do tabuleiro, sem armar armadilhas. A Normal age a cada 3 s e pode manter uma armadilha armada. A Difícil age a cada 2 s, prioriza o herói quando pode e pode manter duas armadilhas armadas. Esses intervalos usam o relógio de combate.

O indicador **Próxima carta** mostra o topo do baralho, o tempo até a compra e a quantidade restante. Durante a partida, use **Emotes** para exibir uma das quatro reações e **Pausa** ou `Esc` para suspender o duelo. Volte pelo botão **Continuar** ou por `Esc`.

Cada herói começa com 30 de vida. Cada jogador tem um baralho de 30 cartas, até cinco cartas na mão e espaço para cinco criaturas no campo. Você começa com 1 de energia e recupera 1 a cada 3 segundos de jogo, até 10. Ao jogar uma carta ou equipá-la como apoio, ela permanece na mão e recarrega por 5 segundos. A borda azul mostra o progresso e a verde indica uma carta disponível. Cada cópia recarrega separadamente. A IA age durante o duelo e os apoios ativam a cada 12 segundos de jogo.

Toque em uma carta pronta e escolha **Trocar · 1 energia** para colocá-la no fundo do baralho e receber a carta do topo no mesmo espaço. Ao selecionar uma criatura pronta para atacar ou um feitiço com alvo, os alvos válidos ficam destacados. Cada criatura mostra ataque em dourado e vida atual em vermelho.

Com 10/10 de energia, toque em **Lançar Erupção Solar** na barra abaixo da mão. A habilidade consome os 10 pontos, causa 6 de dano ao herói rival e concede 4 de armadura à sua heroína. Você também pode guardar a carga para jogar cartas.

O conjunto tem **44 cartas colecionáveis**: 22 criaturas, 16 feitiços e 6 armadilhas, além de três fichas de invocação. Há Escudo Celestial, Fúria dos Ventos, Veneno, Roubo de Vida, efeitos ao entrar e efeitos ao morrer. Ataques entre criaturas causam dano simultâneo. Feitiços de alvo, dano em área, cura, armadura, congelamento, compra e fortalecimento têm regras próprias.

A coleção permite adicionar cartas, remover pelo contador e restaurar o baralho inicial. O limite é de duas cópias por carta e uma cópia por lendária. Todas as cartas estão disponíveis, sem compras.

## Visual e animações

Tabuleiro pintado de taverna, versões horizontal e vertical, cartas físicas com molduras e ilustrações próprias, retratos de criaturas no campo, setas de ataque, alvos válidos destacados, invocações, investidas, partículas elementais, efeitos de dano/cura, escudos e animações de morte. A mão é apresentada em leque; passar o mouse ou selecionar eleva a carta.

As referências de Hearthstone orientaram a composição e o gênero. As artes, nomes e regras do projeto são próprios. Não são usados assets, logos ou personagens dessa franquia.

## Progresso e áudio

Vitórias, derrotas, moedas, XP e baralho são salvos neste navegador. O novo perfil usa `dungeon_tavern_v3`; moedas e estatísticas do perfil anterior são importadas, mas o baralho é reconstruído porque o conjunto de cartas mudou.

Efeitos gravados por elemento e trilha orquestral em loop, com mute e controle de velocidade. Créditos em Configurações → Créditos de áudio e `godot/assets/v2/audio/CREDITS.txt`.

## Desenvolvimento

Importe `godot/project.godot` no Godot 4.4.1. O jogo ativo usa:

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

## Verificação no navegador

Com Chromium disponível:

```sh
npm install --prefix /tmp/dungeon-browser playwright-core
NODE_PATH=/tmp/dungeon-browser/node_modules node tests/tavern_browser.cjs
```

O teste joga por gestos reais: arraste inválido, invocação, ataque imediato ao herói, ataque entre criaturas, feitiços com alvo, partida completa, recompensa, persistência e arraste por toque no celular. `DUNGEON_URL`, `SCREENSHOT_DIR` e `CHROMIUM_PATH` podem ser definidos. `?qa=1` expõe um retrato somente de leitura do estado do motor para as verificações; não injeta jogadas.

O GitHub Actions executa os testes de regras e publica o Godot no Pages com pacotes exclusivos por tentativa e arquivos com versão, com redirecionamentos de `/classic/` e `/godot/` para a Taverna.

As texturas usam compressão com qualidade 0,78. `scripts/optimize_web.py` separa o motor do pacote de cartas usando nomes derivados do conteúdo: atualizar o jogo não invalida o download do motor. Os arquivos grandes são guardados no Cache Storage quando disponível; a abertura continua normalmente se o navegador negar armazenamento. A primeira visita ainda precisa baixar e inicializar o motor WebAssembly.

`tests/loading_browser.cjs` verifica primeira abertura, reabertura sem downloads grandes, armazenamento indisponível e toques/arraste em uma tela móvel com densidade 3. O controle web por toque usa coordenadas relativas ao canvas para compensar resolução e posição da tela, incluindo cancelamento do gesto.

As animações em `godot/scripts/tavern_fx.gd` usam desenho vetorial com contornos suavizados, preservando nitidez em telas de alta densidade sem acrescentar atlas pesados. Cada feitiço tem sua sequência: meteoros em área, raios ramificados, nevasca, projéteis de gelo, mísseis, raízes, cura, bênção, lâmina, vórtice, invocação de lobos, compra e cristal de mana. Criaturas possuem entradas por família, avanço/recuo, reação ao dano e morte; escudos, bloqueios, armadura e congelamento têm efeitos próprios. O áudio de manuseio é uma gravação curta e discreta de papel, com eventos separados para invocação e impacto.

`godot --headless --path godot --script "$PWD/tests/tavern_fx.gd"` exercita as 47 sequências de cartas e fichas com alvos legais e confirma que cada ação conclui e libera a interação. O teste do navegador também verifica o som de papel e a ausência do antigo som genérico de carga.

Ao escolher uma carta, a elevação é suave e o elemento aparece fora da moldura, incluindo uma manifestação acima dela. Ao arrastar, a carta mantém sua aura e deixa um rastro da mesma cor; criaturas exibem um círculo no ponto de chegada. A aura acompanha quem ataca e reaparece no defensor ao receber dano ou bloquear. Conjuradores permanecem em posição enquanto lançam o ataque; criaturas corpo a corpo avançam até o alvo. O teste das 44 cartas também exercita os ataques das criaturas.

O painel de resultado fica numa camada acima de todas as imagens e efeitos, com medalha e recompensas em espaços próprios. A rotação preserva o duelo, recalcula a proporção para preencher o canvas e mantém a mão visível no horizontal. Os controles laterais têm margem extra para telas com recorte.

Impactos ampliados iluminam o cenário e deixam reflexos/brasas, gelo nas bordas, raízes ou energia residual. Durante o combate, uma projeção da criatura ultrapassa a moldura. A derrota usa fragmentos do próprio retrato, com queima, estilhaçamento ou desintegração conforme o elemento recebido, incluindo o contra-ataque. O áudio diferencia golpes leves/pesados, mordidas, madeira, pedra, armadura e ruptura de escudo; ataques em área não empilham o mesmo som para cada alvo.
