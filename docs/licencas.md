# Revisão de licenças

Feita em 28/12/2026 sobre os arquivos do repositório. É um levantamento técnico, não um parecer jurídico.

## Resultado

| Grupo | Origem | Licença | Pode vender? | Situação |
| --- | --- | --- | --- | --- |
| Música `dungeon-score.ogg` | "Dark Descent", Matthew Pablo | CC BY 3.0 | Sim, com crédito | Crédito completo no jogo |
| Sons de magia (e sons de carta feitos com eles) | "8 RPG Battle Magic SFX", leohpaz | CC BY 4.0 | Sim, com crédito | Crédito completo no jogo |
| Impactos, criaturas, interface | "80 CC0 RPG SFX", rubberduck | CC0 | Sim | Crédito por cortesia |
| Som de gelo | "Freeze Spell", artisticdude | CC0 | Sim | Crédito por cortesia |
| Demais sons | Sintetizados por `scripts/art/make_sfx.py` e `make_card_sfx.py` | Do projeto | Sim | — |
| Fontes Noto Serif e Noto Sans | Google | SIL OFL 1.1 | Sim, dentro do jogo | Texto da licença no jogo |
| Fonte DejaVu Sans | Bitstream / DejaVu | Bitstream Vera | Sim, dentro do jogo | Texto da licença no jogo |
| Godot Engine e componentes | godotengine.org | MIT e outras | Sim | Avisos no jogo |
| Molduras, texturas de efeito, ícones de `premium/` | Scripts em `scripts/art` | Do projeto | Sim | Usam as pinturas abaixo quando há pintura |
| `creatures.png`, `spells.png`, `frames.png`, `board*.png`, `assets/v2/*.png` | Geradas com ferramenta da OpenAI (a marca C2PA está dentro dos arquivos) | Termos da OpenAI | Sim, se foram geradas na sua conta | **Confirmar** |
| `creatures_extra.png`, `menu/home.jpg` | Editadas por script a partir das pinturas do projeto | As mesmas | As mesmas | — |
| `royal/crystal_*`, `royal/frame_*`, `royal/ember_table_*`, `environments/ember_*` | Recortadas e refeitas por `scripts/art/ember_arena.py` a partir de uma imagem enviada pelo usuário; o desenho do pano (`scripts/art/quilt.png`) vem da arena antiga, sem origem registrada | Desconhecida | **Só depois de confirmar** | **Confirmar** como a imagem foi feita |
| Demais de `royal/`, `environments/`, `menu/`, `collection/`, `result/` | Sem informação de origem nos arquivos | Desconhecida | **Só depois de confirmar** | **Confirmar** |
| `Meshy_AI_Fantasy_Card_Game_UI…zip` | Meshy AI | Plano grátis: CC BY 4.0. Plano pago: sua | Não entra no jogo | **Confirmar ou retirar** |

As licenças das quatro obras de som foram conferidas nas páginas originais do OpenGameArt nesta data.

## O que foi corrigido

- A tela **Configurações › Créditos e licenças** mostra obra, autor, licença e alterações. Antes faltavam o título da obra de leohpaz e os endereços.
- **Licenças completas** abre os textos das fontes, do Godot e de seus componentes, com os links. O texto do projeto fica em `godot/tavern_assets/licenses.txt` e vai junto em todas as versões.
- Os créditos informam que as pinturas foram criadas com inteligência artificial.

## O que só você pode confirmar

1. **Pinturas da OpenAI:** foram geradas na sua conta? Os termos dão a você os direitos sobre o resultado, mas avisam que ele pode não ser exclusivo.
2. **Pinturas sem origem** (`royal`, `environments`, `menu`, `collection`, `result`): qual ferramenta ou pessoa fez cada grupo? Se foi alguém contratado, guarde a autorização por escrito.
3. **Meshy:** o plano era grátis ou pago quando os modelos foram criados? Os dois modelos do zip não são usados por nenhum código. A comparação visual não mostrou relação com o tabuleiro atual, mas ela não prova a origem.

## Riscos que continuam

- **Proteção da arte:** em vários países, imagem feita só por IA pode não ter direito autoral. Isso não impede vender, mas dificulta barrar uma cópia. Uma arte final feita ou bastante retocada por ilustrador reduz o risco.
- **Aviso nas lojas:** a Steam exige declarar conteúdo gerado por IA que o jogador vê ou ouve.
- **Nome e marca:** não foi feita busca de marca para "Duelo das Lendas". Pesquise no INPI antes de investir em divulgação.
- **Hearthstone:** não há arquivos, nomes nem personagens da franquia no projeto. Evite citar a marca na página da loja.
