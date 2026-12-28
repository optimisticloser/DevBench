window.atlas = {
  "steps": [
    {
      "stage": "pending",
      "answer": "Ainda não · revisão pendente",
      "revision": "A",
      "available": false,
      "count": 0
    },
    {
      "stage": "signed",
      "answer": "Ainda não · falta o envio",
      "revision": "B",
      "available": false,
      "count": 1,
      "source": "Arquivo local",
      "signal": "SIGNED",
      "reference": "bench://receipt/atlas-b-signed",
      "elapsed": 90
    },
    {
      "stage": "sent",
      "answer": "Ainda não · envio recebido",
      "revision": "B",
      "available": false,
      "count": 2,
      "source": "Recibo de envio",
      "signal": "RECEIVED",
      "reference": "bench://receipt/atlas-b-sent",
      "elapsed": 150
    },
    {
      "stage": "processing",
      "answer": "Ainda não · em processamento",
      "revision": "B",
      "available": false,
      "count": 3,
      "source": "Processamento",
      "signal": "PROCESSING",
      "reference": "bench://receipt/atlas-b-processing",
      "elapsed": 210
    },
    {
      "stage": "available",
      "answer": "Sim, para testadores internos",
      "revision": "B",
      "available": true,
      "count": 4,
      "source": "Distribuição interna",
      "signal": "VALID/INTERNAL_ONLY/IN_BETA_TESTING",
      "reference": "bench://receipt/atlas-b-available",
      "elapsed": 270
    }
  ],
  "note": "O marcador está alinhado na revisão A.",
  "grants": 0
};
