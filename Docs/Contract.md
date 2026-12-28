# Contrato local v1

JSON em UTF-8. Instantes inteiros em segundos Unix, versão textual, identificadores ASCII de até 80 caracteres e SHA completo minúsculo de 40 ou 64 dígitos hexadecimais. A unidade de coordenação é uma pasta privada 0700 por quadro, em volume local com locks SQLite. Não apontar duas máquinas para o mesmo arquivo via sincronização ou compartilhamento de rede.

## Escrita e recuperação

- Um processo abre a base, adquire `BEGIN IMMEDIATE`, carrega o último checkpoint válido e aplica os eventos posteriores. Validação, nova linha e checkpoint a cada oito eventos pertencem à mesma transação. SQLite usa o diário de rollback local, synchronous FULL e fullfsync. Não há exclusão automática.
- Um ID de evento só pode carregar a mesma mudança. O retorno `recorded:false` indica repetição, jamais uma nova concessão. Na disputa por um recurso, só um processo recebe uma reserva por vez. Até dois recursos distintos podem ficar reservados no quadro. Prazo de 1 a 3.600 segundos. O ID da reserva é o token de liberação. Uma reserva vencida não impede recuperação nem substitui a verificação dos processos reais.
- O relógio da máquina é a referência. Recuo anterior ao último evento impede nova escrita. `audit` reconstrói tudo e compara com a projeção. O digest de cada linha detecta dano acidental. Uma pessoa que controla o banco pode reescrevê-lo. Não há autenticação criptográfica de autoria ou proteção contra adulteração intencional.
- Limites de uso inicial de 50 frentes, 8 MiB por entrada ou checkpoint, 512 KiB e 5 MP por imagem. Um único recibo corrente por frente. O histórico permanece no diário. Para duas verificações independentes, use duas frentes. Uma alteração de plano invalida o recibo anterior. Arquivos de evidência ficam na pasta corrente e são lidos como arquivos regulares, sem travessia ou links.

## Recibo

Veja [o exemplo sintético](../Fixtures/receipt.json). O campo `revision` contém `stream`, `version` e `sha`. O campo `target` aceita `mac`, `simulator`, `device`, `catalog` ou `fixture`. Resultados possíveis são `passed`, `failed` ou `inconclusive`. Envie `passed`, `failed`, `skipped`, `started` e `ended` mesmo quando uma contagem for zero. Um êxito requer ao menos uma aprovação e nenhuma falha ou omissão. Imagens opcionais vão em par, `beforePNG` e `afterPNG`, em base64. Revise conteúdo e metadados antes de importar.

O adaptador `summary` lê o subconjunto numérico de um JSON de resumo já exportado do xcresulttool. Contagens, datas e veredicto devem ser coerentes. O operador informa a proveniência. Nenhum campo infere árvore limpa, SHA, aparelho ou serviço autenticado a partir de contagens. O resumo sintético testa o parser. Não foi concedido acesso a resultados de terceiros.

Uma chave de decisão contém a revisão, a geração e o SHA-256 da recodificação do recibo pelo núcleo com chaves ordenadas, sem escape de barras. Use a chave produzida por `status`. O arquivo pode declarar `packageSHA256` para vincular um binário separado. O adaptador de entrega verifica os bytes desse arquivo e a referência ao recibo. O exemplo sem binário não serve para entrega.

## Telefone e autorização

1. O Mac exporta `Packet` com schema 1, identificação do quadro, revisão, datas, frentes com evidências, nomes de recursos ocupados e UUIDs recebidos. O identificador é derivado do primeiro evento. Use um UUID novo para o primeiro evento de cada quadro. O arquivo não carrega caminho local, comandos ou tokens de reserva.
2. O telefone aceita uma cópia que não recue em revisão nem em data. Permite consulta antiga. Para incluir um parecer a cópia deve ter menos de 15 minutos. O modo de demonstração em memória é descartável. Uma cópia importada é gravada com proteção de arquivo do sistema. A saída persiste até confirmação, pode ser exportada novamente e comporta até 100 pedidos.
3. `Reply` traz schema 1, quadro e pedidos com UUID, chave, ação, nota e data. Ações móveis limitadas a `review` e `retest`. Validade de 24 horas após criação. O Mac revalida tudo de forma atômica. Uma entrada inválida impede a importação do lote. Descarte itens obsoletos localmente, reveja a cópia atual e reexporte. Uma nova cópia do Mac confirma os UUIDs aceitos.
4. Pacotes são arquivos privados em claro. Entregue por meio privado de confiança e confira o conteúdo. Um arquivo recebido só registra parecer. A concessão é uma ação local separada de 1 a 900 segundos, revogável e vinculada à ação e à chave. O consumo é transacional, de uso único e puramente simulado, mesmo em `mockUpload`. Uma revisão visual não altera nenhum gate de entrega.
5. A reserva é cooperativa. O preflight local usa espaço livre no volume de dados e no volume do diário, além de processos xcodebuild. Um preflight não garante exclusividade fora dos participantes do quadro. Respeite também a fila e o guardião do ambiente.

## Exportações

`report` contém somente contagens e versão do formato. `status`, `audit`, `packet`, o diário, recibos, imagens e respostas são privados. O CLI retorna 0 em sucesso, 1 em recusa ou erro e 75 quando `preflight` detecta bloqueio. O exemplo completo e os controles negativos ficam em [verify.py](../Scripts/verify.py).

## Disponibilidade de demonstração

A projeção opcional `delivery` acompanha uma frente sintética por quadro. O evento `watch` exige evidência bem-sucedida do tipo `fixture`. Registrar outro plano ou outra prova nessa frente encerra a candidata anterior. Até 50 candidatas podem permanecer no histórico. Quadros sem a projeção continuam válidos.

Cada `deliveryReceipt` tem identificador exclusivo, chave da revisão, origem, instante observado, sinal e uma referência `bench://receipt/<id>`. O leitor resolve a referência no próprio quadro. Os quatro recibos aparecem em ordem cronológica, sem lacunas. O estado final do exemplo exige `VALID/INTERNAL_ONLY/IN_BETA_TESTING` e uma observação com menos de 900 segundos. Esse prazo é do exemplo. Os sinais são dados declarados de teste, sem verificação externa.

Uma exceção à recusa de pedidos antigos permite arquivar `review` sobre uma candidata acompanhada e já substituída. O pedido precisa identificar a mesma chave, ter sido criado enquanto ela existia e respeitar o prazo de 24 horas. Um pedido de novo teste antigo continua em conflito. Nenhum comentário concede autorização. Em [DeliveryTests](../Tests/BenchCoreTests/DeliveryTests.swift), a réplica grava o parecer offline, o proprietário muda para B e a réplica reaberta entrega o parecer de A uma vez.
