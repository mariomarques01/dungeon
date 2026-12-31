# Duelo das Lendas

Duelo de cartas em Godot (GDScript), publicado em https://mariomarques01.github.io/dungeon/ a cada push na `main` que mexa no jogo. O `README.md` explica cada sistema. O usuário não é técnico: responda em português simples.

## Quem faz o quê

Cada área tem um agente fixo em `.claude/agents/`. Para economizar, o usuário quer agentes só nos trabalhos grandes. Decida sem perguntar e avise quando chamar um.

| Pedido sobre | Agente |
| --- | --- |
| Arena, mesa, rio, coração, bordas de vida, temas | `cenario` |
| IA rival, níveis, ritmo, números e regras das cartas | `dificuldade` |
| Movimento das cartas, golpes, feitiços, partículas | `animacoes-efeitos` |
| Sons, volume, música | `sons` |

- **Ajuste pequeno ou médio:** leia o arquivo do agente da área e faça direto, seguindo as regras dele.
- **Trabalho grande** (refazer um sistema, várias rodadas de imagem): chame o agente. Passe o pedido nas palavras do usuário, a imagem ou o exemplo que ele deu e o que já foi tentado. O resto ele já sabe.
- **Retoque no que um agente acabou de fazer:** continue com o mesmo agente, que ainda lembra do trabalho, em vez de abrir outro.
- **Pedido que cruza áreas:** um agente de cada vez quando mexerem nos mesmos arquivos. Quase todos usam `tavern_view.gd`.
- **Nenhum agente serve:** faça direto ou avise.

Quem recebeu o pedido revisa o resultado, olha as imagens e publica.

## O que o usuário já decidiu

- Cada carta, habilidade e efeito é único em forma, não só em cor.
- Não polua a tela: uma coisa de cada vez, com a arte das criaturas sempre legível.
- A mesa rival precisa ser um alvo óbvio. O coração gigante pulsa e se quebra a cada dano.
- Todas as cartas têm o mesmo layout, limpo: só o custo no topo, imagem grande, nome, regra e um medalhão. Nada além disso em repouso.
- Não crie modos de jogo sem pedido.

## Ferramentas

- `scripts/dev/test_all.sh`: roda as cinco suítes ao mesmo tempo, com perfis limpos. Baixa o Godot se faltar.
- `scripts/dev/capture.sh PASTA kill:14,22,30 card.frost:10,24`: imagens quadro a quadro de um golpe ou de qualquer carta. `--wide` mostra a tela deitada.

## Aprender com cada tarefa

Quando o usuário corrigir algo, aprovar um caminho ou aparecer uma armadilha, registre em uma linha na seção "Aprendizados" do agente da área. Se valer para todas, registre aqui. Só o que não dá para ver no código. Corrija a linha antiga em vez de repetir.
