// Navegação em celular e tablet: nada pode estourar a largura, todo botão
// precisa ter alvo de dedo, e o texto tem de ler.
const puppeteer = require('puppeteer-core');
const CHROME = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const BASE = 'https://solfarma-lab.vercel.app';
// O PIN nao mora no repositorio. Rode com:  SOLFARMA_PIN=... node verificar-celular.js
const PIN_TESTE = process.env.SOLFARMA_PIN;
if (!PIN_TESTE) {
  console.error('Defina SOLFARMA_PIN com o PIN de administracao antes de rodar.');
  process.exit(2);
}

const espera = ms => new Promise(r => setTimeout(r, ms));

const TELAS = [
  ['/', 'Laboratório', false], ['/recepcao.html', 'Recepção', true],
  ['/caixa.html', 'Caixa', true], ['/adm.html', 'Administração', true],
  ['/relatorios.html', 'Relatórios', true], ['/apresentacao.html', 'Painel', true],
  ['/acompanhamento.html', 'Acompanhamento', true], ['/mudancas.html', 'Alterações', true],
  ['/importar.html', 'Importar', true], ['/config.html', 'Configurar', true],
  ['/painel.html', 'Painel do lab', true], ['/guia.html', 'Guia', false]
];
const APARELHOS = [
  ['celular pequeno', 320, 640], ['celular', 390, 844], ['tablet', 768, 1024]
];

const MEDIR = () => {
  const achados = [];
  const larguraPag = document.documentElement.scrollWidth;
  if (larguraPag > innerWidth + 1)
    achados.push(`rolagem horizontal: página ${larguraPag}px em tela de ${innerWidth}px`);

  document.querySelectorAll('button, a, select, input[type=date], input[type=file]')
    .forEach(el => {
      const cs = getComputedStyle(el);
      if (cs.display === 'none' || cs.visibility === 'hidden') return;
      const r = el.getBoundingClientRect();
      if (!r.width || !r.height) return;
      // link dentro de texto corrido é exceção prevista na norma
      const noTexto = el.tagName === 'A' && el.parentElement
        && /^(P|SPAN|LI|DIV)$/.test(el.parentElement.tagName)
        && getComputedStyle(el).display === 'inline';
      if (!noTexto && (r.width < 44 || r.height < 44))
        achados.push(`alvo ${Math.round(r.width)}x${Math.round(r.height)}: `
          + `"${(el.innerText || el.getAttribute('aria-label') || el.tagName).trim().slice(0, 24)}"`);
    });

  // elemento mais largo que a tela (tabela sem rolagem própria, por exemplo)
  document.querySelectorAll('table, canvas, pre, img').forEach(el => {
    const r = el.getBoundingClientRect();
    const pai = el.closest('.rolar, .rolarel, .gaveta-corpo');
    if (r.width > innerWidth + 1 && !pai)
      achados.push(`${el.tagName.toLowerCase()} de ${Math.round(r.width)}px sem rolagem própria`);
  });
  return achados;
};

(async () => {
  const b = await puppeteer.launch({ executablePath: CHROME, headless: 'new',
    args: ['--no-sandbox', '--disable-gpu'] });
  let total = 0;

  for (const [rot, w, h] of APARELHOS) {
    console.log(`\n===== ${rot}  ${w}x${h} =====`);
    for (const [url, nome, temPin] of TELAS) {
      const ctx = await b.createBrowserContext();
      const p = await ctx.newPage();
      await p.setViewport({ width: w, height: h, isMobile: w < 700, hasTouch: w < 700 });
      try {
        await p.goto(BASE + url, { waitUntil: 'networkidle2', timeout: 60000 });
        await espera(1100);
        if (temPin) { await p.type('#pin', PIN_TESTE); await p.click('#btnEntrar'); }
        await espera(6000);
        const achados = await p.evaluate(MEDIR);
        total += achados.length;
        console.log(`  ${achados.length ? 'X' : 'ok'} ${nome}`);
        achados.slice(0, 4).forEach(a => console.log('       ' + a));
        if (achados.length > 4) console.log(`       ... e mais ${achados.length - 4}`);
      } catch (e) {
        total++;
        console.log(`  X ${nome}: ${e.message.slice(0, 70)}`);
      }
      await ctx.close();
    }
  }
  console.log(`\n=== ${total} achados de navegação em celular/tablet ===`);
  await b.close();
})().catch(e => { console.error('FALHOU:', e.message); process.exit(1); });
