# DevBench

**Já posso instalar?** A resposta depende da revisão, da evidência e de quem recebeu acesso. O DevBench reúne esses registros num diário local para quem desenvolve com agentes.

[Explorar a demonstração interativa](https://optimisticloser.github.io/DevBench/) · [Guia de verificação](Docs/Verification.md) · [Contribuir](CONTRIBUTING.md) · [Licença MIT](LICENSE)

O agente terminou a mudança no mapa. Você revisou a posição do marcador no celular e ficou offline. Nesse intervalo, outra versão substituiu a primeira. Ao receber seu parecer, o Mac precisa lembrar **qual versão você viu**. Depois, precisa explicar se alguém já pode instalar a nova versão.

O exemplo Atlas reproduz esse caso. A revisão A fica no histórico com seu comentário. A revisão B ganha quatro recibos independentes. Cada um tem hora, origem, sinal, referência local e a chave da evidência. Nenhum comentário concede permissão.

<p align="center">
  <a href="Site/assets/mac.png"><img width="49%" src="Site/assets/mac.png" alt="Painel nativo do Mac com quatro recibos e uma revisão no histórico"></a>
  &nbsp;
  <a href="Site/assets/iphone.png"><img width="33%" src="Site/assets/iphone.png" alt="A mesma revisão no painel nativo do iPhone"></a>
</p>

*Previews SwiftUI do painel Instalação, renderizados separadamente com dados sintéticos. O exemplo não consulta o TestFlight.*

## Experimente

No Mac com macOS 15 ou posterior e Xcode com Swift 6, execute os comandos abaixo. O pacote não requer bibliotecas externas. Use o guardião de armazenamento do seu ambiente se houver um.

~~~sh
git clone https://github.com/optimisticloser/DevBench.git
cd DevBench
swift build --product devbench
BIN="$(swift build --show-bin-path)/devbench"
Q="$(mktemp -d)"
"$BIN" --home "$Q" demo-ab pending
"$BIN" --home "$Q" demo-ab signed
"$BIN" --home "$Q" demo-ab sent
"$BIN" --home "$Q" demo-ab processing
"$BIN" --home "$Q" demo-ab available
"$BIN" --home "$Q" availability
"$BIN" --home "$Q" receipt bench://receipt/atlas-b-available
"$BIN" --home "$Q" audit
~~~

| Etapa | O que o exemplo registra | Já posso instalar? |
| --- | --- | --- |
| A · pendente | Parecer preparado offline, ainda fora do diário | Ainda não |
| B · assinada | `SIGNED` do arquivo local, A passa ao histórico | Ainda não |
| B · enviada | `RECEIVED` do destino | Ainda não |
| B · processando | `PROCESSING` | Ainda não |
| B · disponível | `VALID/INTERNAL_ONLY/IN_BETA_TESTING` para o mesmo artefato | Sim, para testadores internos, enquanto o recibo estiver atualizado |

O exemplo usa tempos relativos e SHA fictício. Confira `answer`, `availableForInternalTesting` e `grants` no JSON. O último valor continua em zero. Após 15 minutos da observação, o exemplo pede nova confirmação. É um prazo local escolhido para a demonstração. Nenhum estado comprova uma instalação física.

Repetir a etapa atual é seguro. Para voltar, comece com outra pasta vazia. Sem `--home`, os comandos `demo-ab`, `availability` e `receipt` usam o diário `DemoAB`. Os demais usam `Demo`, o mesmo quadro de três frentes da demonstração inicial do Mac. Prefira a pasta explícita para compartilhar exatamente o quadro do exemplo entre interfaces.

## Do terminal ao telefone

1. Abra `Bench.xcodeproj` e execute **BenchMac** em *My Mac*. Em **Arquivos → Abrir pasta do CLI**, escolha a pasta que `echo "$Q"` mostra no terminal. A seção **Instalação** exibe o estado persistido. Abra um recibo para conferir a origem, a referência, o SHA e o resumo da evidência.
2. Selecione **Exportar quadro privado**. Também é possível executar `"$BIN" --home "$Q" packet "$Q/quadro.private.json"`. Use um destino novo e um canal privado.
3. Execute **BenchPhone** em um simulador com iOS 18 ou posterior. Use **Importar quadro** e abra **Instalação**. Na frente de trabalho, escreva um parecer ou solicite novo teste. Use **Saída** para exportar a resposta.
4. No Mac, use **Importar pareceres**. Exporte o quadro atualizado e importe a nova cópia no telefone para reconhecer as mensagens recebidas. Para a demonstração A/B, termine de avançar o roteiro antes de adicionar novos eventos ao diário.
5. Sem importar arquivos, os dois apps oferecem uma simulação em memória na seção **Instalação**, com um seletor de etapa. Ela é independente da cópia do outro aparelho.

O proprietário das decisões é o Mac. O telefone mantém a cópia importada e uma fila offline. **A troca entre aparelhos é manual.** O transporte incremental funciona em testes locais do núcleo. A integração com CloudKit permanece em estudo.

## Onde o DevBench ajuda

| Situação | Mecanismo | Limite |
| --- | --- | --- |
| Retomar após interrupção | Diário SQLite, checkpoints, reconstituição por `audit` | Uma pasta local privada por quadro |
| Duas frentes pedem o mesmo simulador | Reserva com prazo e token de liberação | Coordenação cooperativa entre participantes |
| Conferir o que foi testado | Recibo explícito ou resumo do xcresulttool | O operador fornece a origem, o alvo e a revisão |
| Revisar a mesma mudança | Comparação de PNGs, versão, SHA completo, geração e digest | Um preview não comprova execução em aparelho |
| Decidir sobre uma ação | Concessão local, revogável, com prazo e uso único | Somente simulação, inclusive `mockUpload` |
| Trabalhar com agentes diferentes | JSON e três roteiros portáteis | Sem chamadas de modelo, shell remoto ou serviço de CI |

### Um quadro próprio

Na raiz do projeto, com `BIN` definido acima, use os dados sintéticos do repositório.

~~~sh
BOARD="$(mktemp -d)"
(
  cd Fixtures
  "$BIN" --home "$BOARD" plan exemplo-1 example 1.0 aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa "Revisão do mapa" "Conferir a posição do marcador"
  "$BIN" --home "$BOARD" proof recibo-1 receipt.json
  "$BIN" --home "$BOARD" status
  "$BIN" --home "$BOARD" report
)
~~~

Troque o primeiro ID por um UUID novo ao criar um quadro real. Mantenha a pasta em volume local com permissões `0700`. O CLI aceita evidências declaradas. Use `git-head` para obter o commit atual e registre separadamente árvore suja, ambiente e alvo quando relevantes. `preflight` verifica espaço e processos de build antes de uma reserva. O CLI não executa a compilação.

**Privacidade** — somente `report` foi desenhado para compartilhar contagens agregadas. Revise a saída antes de enviá-la. Pacotes e respostas podem conter textos e imagens em claro. Não adicione diários, arquivos de troca ou registros privados ao Git.

## Arquitetura e método

[BenchCore](Sources/BenchCore) define eventos, estado, recibos e o contrato de troca. O [CLI](Sources/devbench) e as [interfaces SwiftUI](App) consomem esse núcleo. O projeto Xcode está incluído. XcodeGen é opcional para regenerá-lo após alterações em `project.yml`.

Symphony reúne três procedimentos que podem ser usados separadamente por uma pessoa ou um agente. Escolha o esforço de acordo com o risco. Uma tarefa pequena pode precisar apenas de reprodução e teste. Decisões críticas exigem julgamento humano sobre a evidência certa.

- [Definir o menor passo útil](Skills/symphony-scope/SKILL.md)
- [Retomar depois de uma interrupção](Skills/symphony-resume/SKILL.md)
- [Conferir evidências e registrar limites](Skills/symphony-evidence/SKILL.md)

## Testes e documentação

~~~sh
swift test
CHECKS="$(mktemp -d)"
python3 Scripts/verify_availability.py "$BIN" --scratch "$CHECKS"
python3 Scripts/verify.py "$BIN" --scratch "$CHECKS"
~~~

Os ensaios usam processos locais e dados fictícios. O segundo exige Git e um preflight favorável. Cada execução usa uma pasta nova. Não há agente em segundo plano, comandos de publicação ou instalação automática.

- [Contrato v1](Docs/Contract.md) · [Sincronização local, conflitos e próximos passos](Docs/Sync.md)
- [Verificação manual e medições](Docs/Verification.md) · [Código dos testes](Tests/BenchCoreTests)
- [Prioridades, sobreposições e limites de OTA](Docs/Scope.md) · [Cinco lições dos Tech Talks](Docs/Apple.md)
- [Página do projeto](Site) · [Origem e licença dos materiais](Docs/Provenance.md)

DevBench é um nome de trabalho. Este projeto independente não tem vínculo com projetos homônimos. Código e documentação originais sob [licença MIT](LICENSE).
