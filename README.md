# DevBench · laboratório local

Um diário de trabalho para quem precisa retomar uma mudança, conferir a evidência e decidir à distância. Nome provisório. O pacote é privado, sem conta, dependência remota, serviço ou publicação. O app do Mac e o CLI acessam o mesmo SQLite. O iPhone leva uma cópia selecionada manualmente e devolve pareceres em arquivo. Todos usam BenchCore.

## Primeiro contato

No Mac com Xcode e Swift 6, abra `Bench.xcodeproj`, selecione **BenchMac** e **My Mac**. Execute e abra **Chegada no mapa**. Compare a posição do marcador na ilustração, confirme a origem do recibo e experimente revogar uma autorização local pelo inspetor. A barra de menus dá um resumo. A demonstração usa três frentes fictícias, inclusive uma falha e uma sem recibo. Os números do exemplo não são resultados de QA do produto.

O alvo **BenchPhone** roda em um simulador iOS 18 ou posterior. O Mac requer macOS 15 ou posterior. O projeto está incluído. Só é necessário XcodeGen para regenerá-lo após alterar `project.yml`. Não há equipe, conta, perfil, contêiner remoto ou fluxo de distribuição configurado.

O CLI no Mac acessa o mesmo exemplo quando chamado sem `--home`. A pasta padrão fica em Application Support, em `BenchKit/Demo`. Uma pasta explícita inicia vazia. Crie uma pasta por quadro, privada e local. Se usar o binário fornecido, substitua a atribuição de BIN pelo caminho absoluto dele.

~~~sh
swift build --product devbench
BIN="$(swift build --show-bin-path)/devbench"
"$BIN" status
"$BIN" preflight
"$BIN" audit
"$BIN" report
~~~

Em ambientes com guardião obrigatório, siga o [roteiro de verificação](Docs/Verification.md) com o launcher configurado. O próprio CLI não executa builds. Para criar o primeiro quadro isolado, a partir da raiz do repositório, use os arquivos sintéticos.

~~~sh
Q="$PWD/.local/primeiro"
mkdir -p -m 700 "$Q"
cd Fixtures
"$BIN" --home "$Q" plan exemplo-1 example 1.0 aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa "Revisão do mapa" "Conferir a posição do marcador"
"$BIN" --home "$Q" proof recibo-1 receipt.json
"$BIN" --home "$Q" status
"$BIN" --home "$Q" packet "$Q/quadro.json"
~~~

No Mac, use **Arquivos → Abrir pasta do CLI** e escolha a pasta do quadro. Para gerar uma cópia nova, use **Exportar quadro privado**. No telefone, use **Importar quadro**, abra a frente e escreva uma observação. Confirme a revisão ou peça novo teste. Em **Saída**, exporte a resposta e leve-a ao Mac por um canal privado. Use **Importar pareceres**. Exporte e reimporte o quadro atualizado para confirmar o recebimento no telefone. A pessoa no Mac decide separadamente se concede autorização. Não há execução remota.

## Como interpretar

- **Para revisar** significa que o recibo declarou testes bem-sucedidos. Não implica aprovação humana, instalação física ou prontidão para lançamento.
- **Recursos** mostra reservas cooperativas do quadro. Um processo externo pode ocupar o Mac sem reserva. Confira o preflight do ambiente.
- **Pareceres** são intenções recebidas de uma cópia privada. Toda concessão só permite simulação local. Não existe comando de upload.
- Só `report` foi projetado para divulgação agregada. Arquivos de troca podem conter imagens, nomes e comentários. Mantenha-os privados e confira o destino antes de salvar.
- Uma fila vazia de demonstração é independente da fila real. Não há sincronização automática, CloudKit ou acesso pela rede.

## Por onde continuar

- [Verificação e ensaios](Docs/Verification.md) · [Contrato e limites](Docs/Contract.md) · [Transporte incremental local](Docs/Sync.md)
- [Decisões de escopo, ferramentas e OTA](Docs/Scope.md) · [Lições dos cinco Tech Talks](Docs/Apple.md)
- [Definir o corte](Skills/symphony-scope/SKILL.md) · [Retomar](Skills/symphony-resume/SKILL.md) · [Conferir evidência](Skills/symphony-evidence/SKILL.md)
- [Proposta de licença](Docs/License-proposal.md)

As três skills podem ser lidas diretamente por uma pessoa ou por um agente. Cada pasta é independente. Nenhuma foi instalada globalmente. O diário é opcional para aplicar os procedimentos.
