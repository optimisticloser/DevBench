"use strict";
const one = id => document.getElementById(id);
const steps = Array.from(document.querySelectorAll(".steps button"));
const notes = [
  "O telefone está offline. O parecer visual fica na fila de saída, vinculado à revisão A.",
  "B substituiu A. O comentário “" + window.atlas.note + "” voltou para o histórico de A. A assinatura só identifica o arquivo.",
  "O destino confirmou o recebimento de B. Ainda falta saber como terminou o processamento.",
  "O envio chegou ao destino. Falta um recibo que confirme o acesso dos testadores internos.",
  "O grupo interno já pode instalar B neste exemplo. A instalação em um aparelho exige outra confirmação."
];
const nextLabels = ["Substituir por B →", "Ver envio →", "Ver processamento →", "Ver disponibilidade →", "Recomeçar em A ↺"];
let index = 3;
function selectStep(n) {
  index = n;
  const item = window.atlas.steps[n];
  one("revision").textContent = "Revisão " + item.revision + " · " + item.count + " de 4 recibos";
  one("answer").textContent = item.answer;
  one("answer").classList.toggle("ready", item.available);
  one("source").textContent = item.source || "Parecer visual offline";
  const seconds = item.elapsed || 0;
  one("time").textContent = !n ? "Offline" : "T + " + [Math.floor(seconds / 60), seconds % 60].map(x => String(x).padStart(2, "0")).join(":");
  one("signal").textContent = item.signal || "“" + window.atlas.note + "”";
  one("reference").textContent = item.reference || "Aguardando reconexão";
  one("note").textContent = notes[n];
  one("grants").textContent = window.atlas.grants + " autorizações";
  one("advance").textContent = nextLabels[n];
  steps.forEach((button, i) => {
    button.setAttribute("aria-pressed", String(i === n));
    button.classList.toggle("done", i < n);
  });
}
steps.forEach((button, i) => button.addEventListener("click", () => selectStep(i)));
one("advance").addEventListener("click", () => selectStep((index + 1) % steps.length));
selectStep(index);
one("copy").addEventListener("click", async () => {
  try {
    await navigator.clipboard.writeText(one("commands").textContent);
    one("copy").textContent = "Copiado ✓";
  } catch {
    const range = document.createRange();
    range.selectNodeContents(one("commands"));
    const selection = window.getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
    one("copy").textContent = "Use ⌘C";
  }
  setTimeout(() => { one("copy").textContent = "Copiar"; }, 2600);
});
