# Contribuir com o DevBench

Comece por uma pergunta que alguém não conseguiu responder. Por exemplo, “qual revisão estava aberta quando o parecer foi escrito?”. Descreva a sequência mínima com uma frente e dois commits fictícios. Inclua o que deveria aparecer, o que apareceu e como verificar a diferença.

## Desenvolvimento local

Use macOS 15 ou posterior, Xcode com Swift 6 e, para o companion, um simulador iOS 18 ou posterior. O pacote não depende de bibliotecas de terceiros. Abra o projeto já incluído. Se mudar os alvos, atualize também `project.yml` e confira o projeto regenerado.

1. Preserve a divisão entre o diário do Mac e a réplica. Mantenha regras de estado e validação em BenchCore.
2. Acrescente um caso de êxito e um caso de recusa. Ao mudar formatos, verifique leitura de entradas anteriores, replay e reenvio.
3. Execute `swift test` e os [ensaios aplicáveis](Docs/Verification.md). Mudanças visuais pedem previews com dados locais e verificação da interação relevante. Registre limitações.
4. Abra uma contribuição pequena com a decisão de produto, os caminhos afetados, os testes e o que continua pendente. Use apenas material que possa compartilhar sob a [licença MIT](LICENSE).

Use dados fictícios. Não envie bancos, capturas pessoais, logs completos, respostas de contas ou arquivos privados de troca. Para uma falha que exponha dados, use um canal privado com os responsáveis pelo projeto. Evite publicar detalhes sensíveis em uma issue.

## Página pública

O site é estático. Abra `Site/index.html` em um navegador e percorra as cinco etapas com o teclado e em largura de celular. Os assets são locais. Para regenerar a projeção pública, com o binário compilado como no README, execute o comando abaixo.

~~~sh
python3 Scripts/verify_availability.py "$BIN" --scratch "$(mktemp -d)" --site-data Site/atlas.js
~~~

Confira o diff. A página deve incluir só valores sintéticos, tempos relativos e referências locais. O GitHub Pages serve a árvore de `Site` na raiz de `gh-pages`. A publicação é uma operação separada de manutenção. Nenhum ensaio precisa de credenciais remotas.
