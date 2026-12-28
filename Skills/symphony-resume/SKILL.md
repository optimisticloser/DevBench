---
name: symphony-resume
description: Retomar atividades interrompidas ou concorrentes com evidência local. Verificar prazo de reserva, revisão, artefato e mudanças de autorização antes de repetir uma ação.
---

Localize a fonte que controla o efeito. Compare a revisão completa, a árvore suja, o destino e o resultado esperado com o último recibo. Um processo ausente ou uma resposta que expirou não demonstra que a operação falhou. Consulte o resultado persistido antes de repetir.

Quando o CLI estiver disponível, confirme a pasta do diário. Use `status` para resumir e `audit` após interrupção ou suspeita de divergência. Verifique recursos reais e o preflight do ambiente. Respeite prioridade explícita mesmo sem reserva registrada. Use um ID novo para uma reserva nova, o mesmo ID para repetir uma gravação incerta. Se a resposta indicar duplicata, releia o estado. Só prossiga se o token ainda estiver ativo e corresponder ao dono. Depois da expiração, verifique atividade residual antes de recuperar. Libere só seu token.

Uma solicitação recebida é contexto para revisão humana. Antes de qualquer efeito externo, confira novamente a autorização específica no sistema que governa o efeito, inclusive revogações. Este CLI só simula consumo. Não interprete um recibo de simulação como permissão externa.

Ao parar, deixe o objetivo, o que mudou, o último resultado verificável, a ação que continua bloqueada e a próxima verificação barata. Exclua caminhos sensíveis e conteúdo de contas do resumo público.
