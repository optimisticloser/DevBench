# O que vale construir

A pergunta de produto é "posso decidir com segurança, agora, sobre esta revisão?". A primeira versão precisa mostrar o objetivo, o que foi efetivamente conferido, onde, por quem o recurso foi reservado e o que ainda depende de julgamento.

| Prioridade | Resultado observável | Critério |
| --- | --- | --- |
| P0 | Retomar após interrupção | Replay completo igual ao checkpoint mais eventos, inclusive após matar um escritor |
| P0 | Evitar disputas | Um vencedor entre processos simultâneos, recuperação por prazo e recusa ao dono antigo |
| P0 | Evitar aprovação errada | Rejeitar revisão divergente, geração trocada, validade vencida, revogação e consumo repetido |
| P0 | Levar a decisão no bolso | O mesmo contrato mostra origem e risco, aceita parecer offline e deduplica na volta |
| P1 | Reduzir espera | Medir retomada, investigar pausas só se reproduzíveis, verificar o custo de abrir pacotes maiores |
| P1 | Tornar a transferência mais fácil | Avaliar sincronização privada só após testar o ciclo externo, conflitos, autenticação e autorização |
| P1 | Instalar sob demanda | Rever um único provedor privado, assinatura, destino e encerramento sob permissão específica |

**Cortes.** Não construir agente de programação, chat, editor, CI, serviço em segundo plano, túnel, loja de plugins, catálogo de modelos, estimador de custos ou progresso fictício. Nenhum comando ordinário usa modelo. Não fazer instalações, limpeza automática, troca de credenciais ou publicação. O relatório público é agregado. Os pacotes privados têm outro formato.

**Colaboração adaptativa.** Use só as etapas que mudam o resultado. Descobrir o objetivo e a prova, localizar a fronteira arquitetural, escolher o menor corte, separar decisões humanas, testar como poderia falhar, implementar com recuperação e registrar o aprendizado. Em correções isoladas basta reproduzir, corrigir e verificar. Para uma decisão crítica, peça aceitação da pessoa sobre a revisão exata. Custo de transferência, benefício de especialização e aprendizado são hipóteses. Não há multiplicador medido ou número obrigatório de chamadas.

## Reutilização e sobreposição

Consulta em 28/12/2026. Licenças são os identificadores declarados pelos repositórios naquele momento, consultados na API pública do GitHub. Nenhum código incorporado e nenhuma instalação. Verificar licença e versão de novo ao selecionar uma dependência.

| Referência primária | Licença ou regime | Decisão |
| --- | --- | --- |
| [Xcode MCP](https://developer.apple.com/documentation/xcode/giving-external-agents-access-to-xcode) e [ACP](https://developer.apple.com/documentation/xcode/setting-up-coding-intelligence) | Ferramentas da Apple | Xcode expõe recursos a agentes externos, ACP integra agentes compatíveis ao IDE. Consumir o resultado fora dessas sessões. |
| [MobileBuildMCP](https://github.com/getsentry/MobileBuildMCP) e [AXe](https://github.com/cameroncooke/AXe) | MIT e GPL-3.0 | Delegar build e interação de simulador à instalação do operador. Contribuir correções de destino ou saída na origem. Não embutir o controlador. |
| [App Store Connect CLI](https://github.com/rorkai/App-Store-Connect-CLI) | MIT | Manter a integração de distribuição já existente separada. Zero chamadas pelo produto. |
| [xceval](https://github.com/rudrankriyam/evaluations-framework-cli), [FoundationModelsBench](https://github.com/rudrankriyam/FoundationModelsBench), [FoundationModelsAgent](https://github.com/rudrankriyam/FoundationModelsAgent) | MIT nos três | Já há ferramentas para avaliações e agentes. Uma futura integração pode receber resultados, sem executar modelos. |
| [Maestro](https://github.com/mobile-dev-inc/Maestro) e [Spec Kit](https://github.com/github/spec-kit) | Apache-2.0 e MIT | Referenciar fluxos de interface e critérios de especificação existentes. Não adotar uma segunda linguagem de automação. |
| [VibeChard](https://github.com/Maples7/VibeChard) | Apache-2.0 | O isolamento de worktrees e simuladores é complementar. Reserva cooperativa para o recurso que continua compartilhado. |
| [apple-design-skill](https://github.com/NutshellEngineering/apple-design-skill) e [gstack](https://github.com/garrytan/gstack/blob/main/docs/skills.md) | Apache-2.0 e MIT | Há projetos homônimos. Esta comparação usa o da NutshellEngineering. Registrar decisão visual e imagens, sem incorporar ponte de depuração nem assumir acesso físico. |
| [DevBench](https://github.com/microsoft/devbench) e [Symphony](https://github.com/openai/symphony) | MIT e Apache-2.0 | Há projetos homônimos. Este repositório independente usa DevBench como nome de trabalho e Symphony para os roteiros de colaboração. Não há vínculo com os projetos citados. |

## Instalação privada em estudo

| Provedor | Licença | O que aproveitar e o que excluir |
| --- | --- | --- |
| [Remote Installer](https://github.com/icodesign/remote-installer) | MIT | Progresso de transferência é útil. Descoberta automática pode abrir provedores públicos. Bloquear fallback e descoberta. |
| [RemoteDeploy](https://github.com/ThroughlineTech/mac-remote-deploy) | MIT | Referência para Safari, IPA e rede privada. Deixar de fora o servidor de comandos, notificações e build remoto. |
| [ios-ota-plugin](https://github.com/svkozak/ios-ota-plugin) | MIT | Melhor candidato para um ensaio futuro. Rota temporária, localhost, porta livre e encerramento por transferência ou prazo. Revisar scripts antes. |
| [vibe2phone](https://github.com/jystervinou/vibe2phone) | MIT | Bom exemplo de manifesto. Evitar URL permanente, escolha implícita de equipe e incremento automático de build. |

O comando local `ota-check` recebe declarações estruturadas sobre os quatro provedores. Não examina assinatura real, não habilita contas ou serviços e não entrega um IPA. Antes de qualquer integração viva, conferir [provisionamento ad hoc](https://developer.apple.com/help/account/provisioning-profiles/create-an-ad-hoc-provisioning-profile/), [distribuição para desenvolvimento](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices) e [Tailscale Serve](https://tailscale.com/docs/features/tailscale-serve). Proposta de política local abaixo.

1. Com autorização específica, verificar certificado, assinatura, identificador, expiração, entitlements, aparelho registrado incluído no perfil e correspondência do binário com o recibo. Gerar uma exportação de desenvolvimento ou ad hoc específica. Recusar IPA de loja ou TestFlight.
2. Verificar ACL privada, HTTPS e porta livre. Servir apenas a pasta efêmera mínima com rota aleatória, manifesto e IPA. Proibir Funnel, Cloudflare, diretório do projeto e fallback público. Remover só a rota criada na sessão, em até dez minutos ou antes por interrupção e término.
3. A pessoa abre a página privada no Safari e aceita o prompt do sistema. Não alterar Developer Mode ou perfis. Registrar "transferido" separadamente de "instalado". A última afirmação exige verificação no aparelho e autorização própria.
