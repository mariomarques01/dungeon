# Como vender

## Recomendação

1. **Steam primeiro, com preço único e todo o conteúdo incluído.** A loja cuida de cobrança, impostos e reembolso. O jogo não precisa de sistema de pagamento.
2. **Site como demonstração grátis**, com o primeiro caminho da campanha.
3. **Android depois**, também com preço único.
4. **iPhone por último:** exige um Mac e conta de desenvolvedor da Apple.

**Não venda baús por dinheiro.** A Lei 15.211/2025 (ECA Digital) proíbe caixas de recompensa pagas em jogos acessíveis a menores no Brasil. Hoje os baús são comprados só com moedas ganhas jogando. Confirme com um advogado antes de mudar isso.

## O que está pronto

| Versão | Situação |
| --- | --- |
| Android (APK de teste) | Gerado e assinado com chave de teste. Ainda não aberto em um celular |
| Windows | Gerado. Ainda não aberto em um Windows |
| Linux | Gerado e aberto com sucesso |
| Android para a Play Store (AAB) | Gerado com API 36, **mas a loja vai recusar** até a troca do Godot (abaixo) |
| iPhone | Não iniciado |

Para gerar de novo: GitHub › **Actions › Gerar versões Android e PC › Run workflow**. Esse botão só aparece depois que o arquivo estiver na `main`. Os arquivos ficam na página da execução, e nada é enviado a lojas.

Fora do navegador, o jogo salva em arquivo, respeita o recorte da câmera, pausa ao trocar de aplicativo, vibra e usa o botão voltar do Android.

## Steam

1. Conta no Steamworks e taxa de US$ 100 por jogo, devolvida depois de US$ 1.000 em vendas.
2. Declaração de conteúdo gerado por IA.
3. Página da loja com imagens, vídeo e textos.
4. Envio da versão de Windows.

## Play Store

1. **Trocar o Godot 4.4.1 pelo 4.5.1 ou mais novo.** A loja exige bibliotecas com páginas de 16 KB. As do 4.4.1 usam 4 KB; as do 4.5.1 usam 16 KB. A troca pede uma rodada completa de testes visuais.
2. Exportar em AAB com `target_sdk` 36 e uma chave sua. **Guarde a chave em dois lugares e nunca no repositório.** O `.gitignore` já bloqueia `.keystore` e `.jks`.
3. Confirmar o identificador `com.duelodaslendas.app` em `godot/export_presets.cfg`. Ele não pode mudar depois da primeira publicação.
4. Conta de desenvolvedor. Contas pessoais novas precisam de 12 pessoas testando por 14 dias antes de publicar.
5. Classificação indicativa, política de privacidade e, com a nuvem ligada, um endereço para excluir a conta.

## O que falta no conteúdo

O jogo tem 41 cartas e 12 duelos de campanha. Para cobrar, a meta sugerida é de 80 a 100 cartas. Cada carta nova precisa de uma pintura própria, e as do projeto acabaram: todas já estão em uso.

O que preciso de você, por carta: uma pintura quadrada de 512 px ou mais, sem texto e sem moldura, com licença comercial. O resto (regra, equilíbrio, animação, sons e testes) é feito no código. Lotes de 10 a 15 cartas permitem equilibrar aos poucos.

Partidas online ficam para depois da nuvem: exigem servidor que decide as jogadas, não só o banco.
