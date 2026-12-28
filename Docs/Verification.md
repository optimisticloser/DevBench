# Verificação manual

Use um diretório privado em volume com espaço suficiente. Preserve os logs fora do cache. Respeite a fila local. Nunca use um aparelho físico sem instrução específica.

## Pacote e dois processos

Na raiz do repositório, em um ambiente Swift padrão, rode `swift test`. Para o launcher XcodeBuildMCP instalado, após o guardião aprovar, use `xcodebuildmcp swift-package test --package-path "$PWD" --parallel false`. Verifique o resumo final de Swift Testing no log completo. O indicador inicial de zero testes do launcher não é o total.

~~~sh
mkdir -p -m 700 .local
BIN="$(swift build --show-bin-path)/devbench"
python3 Scripts/verify.py "$BIN" --scratch .local
~~~

Com o backend SwiftPM do Xcode, o executável pode estar em `.build/out/Products/Debug/devbench`. O ensaio requer Git com um commit local e Python 3. O script consulta o SHA real e usa resultados sintéticos. Começa apenas se o preflight autorizar. Os processos disputam a palavra xcode dentro de um diário descartável. Nenhum deles inicia o Xcode.

O ensaio interrompe um escritor SQLite antes do commit, lê a base de novo, recupera uma reserva vencida, recusa o token antigo e verifica recebimento idempotente. O pacote de OTA é uma pequena sequência de bytes de exemplo. As declarações não confirmam nenhuma assinatura. Para comparar a retomada, ele lê dois SHAs, um dono de reserva e um veredicto com quatro processos cat versus um processo do CLI. Os arquivos já estão preparados e o custo de preparação é excluído. As onze duplas alternam ordem. A mediana local mede apenas esses processos, não tempo humano, custo de modelo ou ganho universal.

## Mac

1. Rode BenchMac em My Mac. Na visão geral confirme as três frentes e a origem fictícia. Abra a primeira e amplie a comparação. Alterne Antes e Candidata.
2. Confira versão, SHA completo e digest. Autorize uma simulação, revogue e confirme o estado depois de reabrir. A tela de falha deve oferecer novo teste. A tela sem recibo deve bloquear aprovação.
3. Abra Recursos. Uma reserva expirada não deve permanecer como ativa. Confira o resumo da barra de menus. O CLI e app usam o mesmo quadro quando a pasta coincide.
4. Exporte JSON para uma pasta privada. Não coloque o arquivo no Git. Tente trazer uma resposta de outra revisão e confirme que o Mac a recusa.

## iPhone em simulador

1. Rode BenchPhone em simulador. Abra a frente do mapa e a comparação, navegue de volta e inspecione a falha. Experimente texto ampliado e aparência escura.
2. Importe uma cópia nova do Mac a partir de Arquivos. Faça um pedido, feche e abra o app e confira a persistência da saída. Uma cópia com 15 minutos continua legível e impede novos pedidos. Na demonstração interna os pareceres ficam em memória.
3. Exporte a resposta. No Mac, importe duas vezes. Deve haver um único pedido e zero novas concessões. Exporte uma cópia atualizada e importe-a no telefone. A saída deve ficar vazia.
4. Troque o recibo no Mac, tente importar um parecer ainda não recebido sobre o anterior e confirme a recusa. Descarte manualmente o item antigo da saída antes de enviar o restante.
5. Interrompa diante de exigência de conta, perfil, instalação real ou ação de rede. O roteiro termina na revisão local.

## Evidência

Capture o ambiente, commit, tempos, inconsistências, comandos essenciais e limites. Separe screenshot de preview, captura do app executado, teste automatizado, aparelho e serviço. A existência de um roteiro não comprova sua execução.

## Exemplo Atlas

Com o binário do [README](../README.md), rode o ensaio em uma pasta privada.

~~~sh
python3 Scripts/verify_availability.py "$BIN" --scratch "$(mktemp -d)"
~~~

O ensaio percorre A pendente e os quatro recibos de B no mesmo diário. Reabre o CLI entre passos, repete cada gravação, resolve as referências e compara o pacote exportado com a leitura auditada. Reenvia duas vezes a resposta já importada, recusa uma concessão com a chave anterior e rejeita retrocesso e referência inexistente. Esperam-se 11 eventos, um parecer arquivado e nenhuma concessão.

A medição alterna 11 pares de leituras. Um lado consulta as quatro referências conhecidas em quatro processos. O outro chama `availability` em um processo. Os dois precisam devolver os mesmos quatro recibos. A mediana inclui lançamento, acesso ao diário e leitura do JSON. A criação dos dados fica fora do intervalo. O ensaio mede custo local dos processos. Tempo de coordenação humana e impacto de modelos continuam sem medição.

Nos apps, abra **Instalação**. Alterne entre etapas no exemplo independente, selecione uma linha e confira referência, origem, hora e SHA. Na cópia importada, a etapa vem do proprietário. Confira também o texto ampliado, a ausência de autorização em A, a leitura após 15 minutos e a troca de uma frente para outra. Para verificar a fila persistida de fato, use o teste de réplica em [DeliveryTests](../Tests/BenchCoreTests/DeliveryTests.swift) e faça o ensaio manual com dois arquivos privados.
