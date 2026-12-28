# Progresso na nuvem

O código está pronto e **desligado**. Sem configuração, o botão não aparece e o jogo salva só no aparelho, como antes.

## Recomendação

**Supabase**, com entrada por código enviado ao e-mail. Motivos:

- é um Postgres comum, então dá para sair dele levando os dados;
- as regras de acesso ficam no banco, e cada conta só enxerga a própria linha;
- o plano grátis basta para começar (500 MB; um perfil ocupa poucos KB);
- não há senha para vazar ou recuperar.

O plano grátis pausa projetos parados. Para o jogo à venda, use o plano pago.

## Como ligar

1. Crie um projeto em supabase.com. Escolha a região de São Paulo.
2. No **SQL Editor**, cole e rode `supabase/migrations/20261228143437_salvamento_na_nuvem.sql`.
3. **Configure um serviço de e-mail próprio** (Authentication › SMTP): Resend, Brevo, Amazon SES ou outro, com um domínio seu. É obrigatório: o envio padrão do Supabase só chega à sua equipe, com 2 mensagens por hora, e projetos grátis novos não podem editar os textos sem isso.
4. Em **Email Templates**, nos modelos *Magic Link* e *Confirm signup*, troque o link pelo código: `Seu código do Duelo das Lendas: {{ .Token }}`.
5. Em **Project Settings › API Keys**, copie o endereço do projeto e a chave que começa com `sb_publishable_`. Coloque os dois em `godot/tavern_assets/cloud.json`.
6. Gere o jogo de novo. O botão **Salvar na nuvem** aparece em Configurações.

A chave `sb_publishable_` pode ficar no jogo. A chave `sb_secret_` **nunca**: ela abre todas as contas. O jogo se recusa a ligar com ela.

## Como funciona

- O jogo sempre usa o perfil do aparelho. A nuvem é uma cópia, enviada seis segundos depois de cada mudança.
- Cada envio diz sobre qual versão foi feito. Se outro aparelho salvou antes, o banco recusa e o jogo compara.
- Só um lado mudou: o jogo resolve sozinho. Os dois mudaram: o jogador escolhe, vendo vitórias, campanha, cartas e moedas de cada um.
- O perfil nunca muda durante um duelo. Antes de trocar, o jogo guarda uma cópia do perfil substituído.
- Tema, dificuldade e movimento reduzido ficam em cada aparelho.
- O jogador pode sair ou excluir a conta dentro do jogo.

## Testes

```sh
supabase/tests/saves_local.sh                                             # banco e permissões, em um Postgres temporário
godot --headless --path godot --script "$PWD/tests/tavern_cloud.gd"       # sincronização, conflitos, falta de internet
node tests/cloud_browser.cjs                                              # formulários no navegador, com servidor simulado
```

Ainda não foi testado contra um projeto real do Supabase, porque ele não existe. Ao criar, teste entrada, dois aparelhos e exclusão de conta.

## Antes de abrir ao público

- Publique uma **política de privacidade** (LGPD): e-mail e progresso, para quê, por quanto tempo e como excluir.
- Ative cópias de segurança do banco.

## Limite importante

O progresso é calculado no aparelho, então um jogador pode adulterar o próprio perfil. Para jogo solo, isso é aceitável. **Compras com dinheiro e partidas online não podem usar esta tabela:** precisam de validação no servidor, em tabelas que o jogador não altera.
