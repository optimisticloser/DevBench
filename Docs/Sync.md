# Troca incremental e próximos passos

**Disponibilidade hoje.** O app do Mac e o CLI usam o mesmo diário. A interface do iPhone importa um Packet e exporta um Reply. Só a camada compartilhada tem transporte incremental em execução local nos testes. Ainda não há transferência automática entre aparelhos. O exemplo interno do iPhone é independente e volátil.

## Contrato exercitado

[ReviewTransport](../Sources/BenchCore/Sync.swift) separa leitura de mudanças e envio de pareceres. O proprietário mantém a ordem dos eventos. O consumidor mantém o identificador do quadro e o último número aceito, além da saída durável.

1. A primeira leitura traz todas as frentes. Uma leitura seguinte envia só frentes cuja geração é posterior ao cursor. Confirmações, nomes de recursos e projeção das autorizações são substituídos em bloco, inclusive quando as imagens não mudaram. Não existem exclusões de frente neste contrato.
2. Um delta declara a base exata. Outra origem, revisão futura ou resposta fora de ordem é recusada. Cada mensagem é serializada em JSON pelo transporte local. O receptor valida o pacote reconstruído antes de usá-lo.
3. O consumidor retira apenas UUIDs confirmados e separa itens antigos ou em conflito, sem mudar o SHA a que pertencem. Pedidos independentes seguem. O proprietário revalida a chave em transação. Mudança concorrente entre leitura e envio rejeita o lote. A próxima tentativa começa por nova leitura.
4. Se o envio chegou e a resposta se perdeu, conservar a réplica anterior, reler e reconhecer o UUID. Persista a nova réplica em uma gravação atômica antes de avançar o cursor. A projeção de concessões informa revogações, prazo e uso sem entregar a chave de consumo. Uma cópia offline nunca deve autorizar efeitos.
5. Para executar os casos isolados, use os testes de [SyncTests.swift](../Tests/BenchCoreTests/SyncTests.swift). O escritor é um Journal real, o leitor é o mesmo Companion usado no iPhone. A falha de transporte é injetada. Não há servidor, rede, chamada paga ou conexão de conta.

## Escolha futura, sujeita a autorização

**Preferência para uso pessoal em uma conta Apple.** [CloudKit privado](https://developer.apple.com/documentation/cloudkit/ckcontainer/privateclouddatabase) com [CKSyncEngine](https://developer.apple.com/documentation/cloudkit/cksyncengine-5sie5). Evita depender de o Mac permanecer acessível para ler a última cópia enviada. Não promete entrega imediata.

- Antes de ativar, confirmar os identificadores definitivos, titularidade e a conta privada comum. Só com autorização, criar contêiner de desenvolvimento compartilhado, configurar capacidades e perfis. Verificar com dados genéricos. Nenhuma alteração desse tipo foi feita.
- Usar zona por quadro, identificador de registro determinístico por sequência e UUID para pareceres. O Mac permanece único escritor das decisões. Armazenar imagens autorizadas como assets deduplicados pelo digest. Persistir o estado serializado do motor, cursor, pendências e conta associada. Ao trocar de conta, separar ou bloquear a base anterior.
- Ligar o adaptador ao ciclo de atualização dos dois apps. Reconciliar ao voltar ao primeiro plano, em notificações e a pedido. Mostrar última data efetiva, pendências e conflitos. Testar interrupção, revogação anterior à ação, perda de confirmação, expiração e reconexão em dois aparelhos de teste antes de considerar produção.

**Alternativa com Mac alcançável.** [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve) e [grants](https://tailscale.com/docs/features/access-control/grants) mínimos. Exigiria serviço local explicitamente autorizado, identidade autenticada no aplicativo, ACL restrita e sessões curtas. Limitar o listener a loopback, verificar o proxy e a identidade permitida e rejeitar ausência de credencial. Uma rede privada sozinha não concede autoridade. Separar totalmente do servidor temporário de instalação. Só expor leitura incremental e entrega idempotente de pareceres. Sem shell, upload de build, diretório estático ou entrada pública.

## Troca de revisão durante o período offline

A projeção opcional de entrega viaja inteira com os metadados. É possível receber o quarto recibo sem transferir de novo a imagem da frente. Uma nota visual de A criada durante a vigência de A pode voltar ao histórico quando B já está ativa. A chave original é preservada. O reenvio de um UUID já aceito com o mesmo conteúdo não cria outro evento. Outros conflitos continuam na fila.

O adaptador disponível é `LocalTransport`, que serializa os dados e usa o Journal local. Não há contrato de registros CloudKit implementado. Para um experimento futuro seria preciso autorizar separadamente a equipe e os identificadores dos dois alvos, um contêiner iCloud de desenvolvimento, capacidades e perfis, uma conta de teste compartilhada e a transferência de dados sintéticos na base privada em dois destinos de teste. A produção, a distribuição e os dados pessoais ficam fora desse ensaio.
