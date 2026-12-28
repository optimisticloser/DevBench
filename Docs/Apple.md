# Cinco episódios, cinco decisões

A [série publicada em 17 de dezembro de 2026](https://developer.apple.com/news/?id=35iax50x) foi consultada pelas páginas oficiais e pelas legendas inglesas WebVTT listadas no HLS da Apple. Foi possível obter todos os 1.231 segmentos e indexar 2.721 entradas por tempo inicial. Análise de trechos relevantes das legendas dos cinco episódios, sem assistir às imagens ou avaliar o áudio. As durações abaixo são aproximadas, somando os segmentos. As interpretações e escolhas de produto são nossas. Nenhum vídeo, legenda ou transcrição foi incorporado ao projeto.

## 1 · [What has changed?](https://developer.apple.com/videos/play/tech-talks/111470/) · 22 min 27 s

- [05:35](https://developer.apple.com/videos/play/tech-talks/111470/?time=335) e [11:19](https://developer.apple.com/videos/play/tech-talks/111470/?time=679). Uma intenção pouco precisa e uma mudança grande deixam o revisor sem referência. Cada frente começa com um critério observável, uma versão e um commit completo. Na retomada, localize o diff antes de aceitar o resultado.
- [13:59](https://developer.apple.com/videos/play/tech-talks/111470/?time=839) e [20:59](https://developer.apple.com/videos/play/tech-talks/111470/?time=1259). A responsabilidade pelo código continua com quem o entrega. Registre a razão da decisão e o que ela permite. O histórico de eventos complementa o histórico do Git.

## 2 · [Prototype with intention](https://developer.apple.com/videos/play/tech-talks/111471/) · 17 min 59 s

- [10:49–11:30](https://developer.apple.com/videos/play/tech-talks/111471/?time=649). Um título longo e uma capa real revelam problemas que dados escolhidos para caber escondem. Incluímos casos sem recibo, com falha, comparação de PNGs e texto ampliado. O exemplo do mapa é ilustrativo. Para revisar um app, traga capturas reais sanitizadas, nas mesmas dimensões e estado.
- [14:45–15:10](https://developer.apple.com/videos/play/tech-talks/111471/?time=885). Quando o que se ajusta é movimento, um painel temporário de parâmetros evita recompilar para cada variação. Não há animação própria a calibrar aqui. Reservar esse custo para uma transição que precise dele.

## 3 · [Plans and Validations](https://developer.apple.com/videos/play/tech-talks/111472/) · 37 min 39 s

- [04:45–05:39](https://developer.apple.com/videos/play/tech-talks/111472/?time=285). Diagnóstico ao vivo e preview fecham ciclos diferentes. Para layout, renderize o estado que expõe o risco. Para persistência, reabra o processo. Para navegação, use o app.
- [29:06](https://developer.apple.com/videos/play/tech-talks/111472/?time=1746) e [34:08](https://developer.apple.com/videos/play/tech-talks/111472/?time=2048). Tornar decisões verificáveis nos tipos e nas interfaces. Um parecer de celular tem estrutura diferente de uma permissão local. A lista de ações é fechada. O núcleo valida combinações e reavalia a chave dentro da transação.

## 4 · [Performance is the feature](https://developer.apple.com/videos/play/tech-talks/111476/) · 19 min 54 s

- [09:21](https://developer.apple.com/videos/play/tech-talks/111476/?time=561), [11:06](https://developer.apple.com/videos/play/tech-talks/111476/?time=666) e [14:29–15:25](https://developer.apple.com/videos/play/tech-talks/111476/?time=869). Exportar só a janela e os dados necessários para investigar uma pausa. Reproduzir o gesto, identificar a thread responsável e confirmar com outra medição. A especialização do Instruments já existe.
- [16:42–17:16](https://developer.apple.com/videos/play/tech-talks/111476/?time=1002). O especialista fornece o método. Definimos a pergunta e o critério antes da coleta. O ensaio de retomada mede tempo de processos, sem alegar fluidez da interface ou diagnóstico por Instruments.

## 5 · [Beyond the task](https://developer.apple.com/videos/play/tech-talks/111478/) · 25 min 01 s

- [03:49–04:29](https://developer.apple.com/videos/play/tech-talks/111478/?time=229). Uma tarefa não supervisionada precisa de condição de parada. Um processo que perde a reserva não pode liberar a do sucessor. O recibo de encerramento identifica o que segue em aberto.
- [13:06–13:25](https://developer.apple.com/videos/play/tech-talks/111478/?time=786) e [15:06–15:19](https://developer.apple.com/videos/play/tech-talks/111478/?time=906). Começar por uma falha reproduzível. Avaliar se a instrução ainda ajuda quando retirada. O roteiro de ensaio inclui controle sem CLI, resultados negativos e contagem de comandos. Eficácia de skills sobre modelos ainda requer avaliação separada.
- [18:14](https://developer.apple.com/videos/play/tech-talks/111478/?time=1094) e [20:25](https://developer.apple.com/videos/play/tech-talks/111478/?time=1225). Usar o servidor do Xcode para recursos do IDE. O diário continua legível mesmo quando o IDE está fechado.
