# Equilíbrio de elementos e famílias

## Elementos

| Ataque | Defesa | Ajuste |
| --- | --- | --- |
| Fogo | Natureza | +1 |
| Natureza | Terra | +1 |
| Terra | Vento | +1 |
| Vento | Água | +1 |
| Água | Fogo | +1 |

Cada confronto invertido dá −1. Os outros pares, os ataques a heróis e o dano de fadiga são neutros. O ajuste vale para qualquer efeito de dano com elemento, inclusive feitiços, efeitos em área e cada lado de um combate. Ele incide antes do escudo e do veneno. Um golpe de base zero continua em zero, e a resistência pode reduzir um golpe a zero sem romper o escudo. A inspeção da carta mostra os confrontos do elemento. A prévia e os números de dano mostram ▲ para vantagem e ▼ para fraqueza. A prévia estima o golpe direto.

Em `cards.json`, os elementos são `fire`, `water`, `earth`, `wind` e `nature`. Gelo virou Água. Tempestade, raio e arcano viraram Vento. Aço, sombra e escudo viraram Terra. Mordida e cura viraram Natureza. O campo `fx` preserva o estilo de animação e áudio das cartas migradas.

O ajuste de um ponto interfere mais nas trocas entre criaturas pequenas. A neutralidade dos heróis mantém os valores de dano direto.

## Famílias

| Família | Membros |
| --- | --- |
| Lobos | Lobo Prateado e Lobo Espectral |
| Mortos-vivos | Tecelão de Ossos e Esqueleto |
| Dragões | Draco de Brasa, Dragão Âmbar e Serpe do Inverno |

Com dois ou mais membros vivos da mesma família no mesmo campo, cada membro recebe +1 de ataque e a insígnia de ataque fica verde. Fichas contam. O bônus vale em ataques e contra-ataques, soma-se a outros efeitos de ataque e desaparece assim que sobrar um único membro vivo. Ter um terceiro membro amplia o número de criaturas beneficiadas. O bônus individual continua em +1, o que limita o crescimento da sinergia em campos cheios.

## Guardião de Musgo e alvos

A carta Guardião de Musgo tem a palavra-chave Escudo Celestial. O primeiro dano positivo que atingiria a criatura quebra seu escudo. Seu herói e as outras criaturas seguem disponíveis como alvos. A regra de ataque vale para ambos os lados e a IA consulta a mesma validação ao escolher seu alvo.

## Medição por simulação

`scripts/balance_sim.gd` joga IA contra IA no tempo real, com baralhos legais aleatórios. `scripts/balance_report.py` estima quantos pontos de chance de vitória cada cópia a mais no baralho dá, com as outras cartas iguais.

```sh
godot --headless --path godot --script "$PWD/scripts/balance_sim.gd" -- 20000 1 /tmp/a.csv
python3 scripts/balance_report.py /tmp/a.csv
```

Antes do ajuste, os efeitos iam de −4,7 (Bola de Fogo) a +9,5 (Guardião de Musgo). Depois, em 40 mil partidas (margem de ±0,5; ±0,7 nas lendárias), vão de −2,9 a +3,6. A partida mediana dura 81 s.

Limites: a IA joga feitiços pior que uma pessoa, então eles tendem a aparecer mais fracos do que são. Diferenças abaixo de 3 pontos não justificam novo ajuste sem relatos de jogadores.

O rival passou a guardar energia para cartas de custo 5 ou mais quando domina o campo (`ai_saving`) e só usa magia em área contra duas ou mais criaturas. A mão inicial garante uma criatura de custo até 2.

| Carta | Custo | Pontos por cópia |
| --- | ---: | ---: |
| Aprendiz das Runas | 2 | +3.6 |
| Cristal de Mana | 1 | +3.2 |
| Sabedoria Antiga | 3 | +2.7 |
| Centelha Viva | 1 | +2.5 |
| Colosso de Granito | 6 | +1.8 |
| Paladino Solar | 5 | +1.6 |
| Serpente do Pântano | 4 | +1.4 |
| Besouro de Bronze | 4 | +1.3 |
| Guardião de Musgo | 2 | +1.3 |
| Bênção da Aurora | 2 | +1.0 |
| Alcateia Espectral | 5 | +1.0 |
| Tecelão de Ossos | 5 | +0.9 |
| Draco de Brasa | 3 | +0.8 |
| Fênix Alva | 6 | +0.7 |
| Pantera Umbral | 3 | +0.6 |
| Ancião do Bosque | 5 | +0.3 |
| Grifo da Tempestade | 5 | -0.1 |
| Chuva de Meteoros | 6 | -0.2 |
| Dragão Âmbar | 7 | -0.2 |
| Serpe do Inverno | 7 | -0.5 |
| Familiar Arcano | 3 | -0.5 |
| Soberano das Cinzas | 8 | -0.6 |
| Arquimaga Celeste | 6 | -0.6 |
| Lobo Prateado | 3 | -0.7 |
| Raio Celeste | 1 | -0.8 |
| Nevasca | 5 | -0.8 |
| Lâmina Rúnica | 2 | -1.1 |
| Curandeira Silvestre | 3 | -1.3 |
| Tempestade Arcana | 4 | -1.3 |
| Barreira Solar | 1 | -1.4 |
| Espírito das Brasas | 6 | -1.4 |
| Prisão de Gelo | 2 | -1.4 |
| Vórtice Sombrio | 4 | -1.6 |
| Toque da Floresta | 1 | -1.6 |
| Raízes Vivas | 2 | -1.9 |
| Guardião Glacial | 4 | -1.9 |
| Mísseis Arcanos | 2 | -2.1 |
| Bola de Fogo | 3 | -2.9 |

## Defesa, ritmo e despertar

Medido com `balance_sim.gd` no modo `starter` (baralho inicial contra os seis rivais, IA dos dois lados), 1.200 a 1.500 partidas por linha, margem de cerca de ±2,8 pontos. O quinto argumento é a porcentagem de golpes que o jogador tenta defender.

| Situação | Vitórias do jogador | Duração mediana |
| --- | ---: | ---: |
| Antes destas mecânicas | 61,5% | 87 s |
| Primeira versão do despertar (Elyra: 3 de energia, 4 de armadura) | 71,6% | 100 s |
| Versão atual, sem defender | 60,7% | cerca de 100 s |
| Defesa de 3 sem recarga, 60% dos golpes | 97,9% | 84 s |
| Versão atual (defesa de 2, recarga de 8 s), tentando 60% | 80,8% | |

A recarga existe por causa da quarta linha: sem ela, a defesa decidia o duelo sozinha. O custo de energia da defesa antecipada não entra na simulação, que trata todas como perfeitas. A IA ataca com mais frequência na simulação do que no jogo; os números comparam versões, não preveem a taxa de vitória de uma pessoa.

```sh
godot --headless --path godot --script "$PWD/scripts/balance_sim.gd" -- 1200 5 /tmp/a.csv starter 60
```
