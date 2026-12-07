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
