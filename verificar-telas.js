// Vistoria antes de liberar para a cliente.
// Cada tela precisa PASSAR do login e MOSTRAR conteúdo de verdade.
// Ontem a auditoria deu "sem achados" numa página que nem abria: não basta
// olhar erro de console, tem que exigir conteúdo na tela.
const puppeteer = require('puppeteer-core');
const CHROME = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const BASE = 'https://solfarma-lab.vercel.app';
// O PIN nao mora no repositorio. Rode com:  SOLFARMA_PIN=... node verificar-telas.js
const PIN_TESTE = process.env.SOLFARMA_PIN;
if (!PIN_TESTE) {
  console.error('Defina SOLFARMA_PIN com o PIN de administracao antes de rodar.');
  process.exit(2);
}

const espera = ms => new Promise(r => setTimeout(r, ms));

const TELAS = [
  { url: '/',                   nome: 'Laboratório',    pin: false,
    prova: 'lista de pessoas',  seletor: '.person', minimo: 3 },
  { url: '/recepcao.html',      nome: 'Recepção',       pin: true,
    prova: 'lista de atendentes', seletor: '#listaPessoas .person', minimo: 3 },
  { url: '/caixa.html',         nome: 'Caixa',          pin: true,
    prova: 'resumo do dia',     seletor: '.res', minimo: 4 },
  { url: '/adm.html',           nome: 'Administração',  pin: true,
    prova: 'indicadores',       seletor: '#kpis .kpi', minimo: 4 },
  { url: '/ranking.html',       nome: 'Ranking',        pin: true,
    prova: 'quadros',           seletor: '.quadro', minimo: 2 },
  { url: '/sugestoes.html',     nome: 'Sugestões',      pin: false,
    prova: 'campos',            seletor: '#texto, #quem .opcao', minimo: 3 },
  { url: '/inicio.html',        nome: 'Início',         pin: false,
    prova: 'áreas',             seletor: '.area', minimo: 5 },
  { url: '/relatorios.html',    nome: 'Relatórios',     pin: true,
    prova: 'lista de relatórios', seletor: '#listaTipos .esc', minimo: 10 },
  { url: '/apresentacao.html',  nome: 'Painel',         pin: true,
    prova: 'indicadores',       seletor: '#grandes .g', minimo: 4 },
  { url: '/acompanhamento.html', nome: 'Acompanhamento', pin: true,
    prova: 'cartões de hoje',   seletor: '#faixaHoje .kpi', minimo: 3 },
  { url: '/mudancas.html',      nome: 'Alterações',     pin: true,
    prova: 'itens',             seletor: '#lista .item', minimo: 5 },
  { url: '/importar.html',      nome: 'Importar',       pin: true,
    prova: 'campo de arquivo',  seletor: 'input[type=file]', minimo: 1 },
  { url: '/config.html',        nome: 'Configurar',     pin: true,
    prova: 'campos',            seletor: 'input, select, button', minimo: 3 },
  { url: '/painel.html',        nome: 'Painel do lab',  pin: true,
    prova: 'conteúdo',          seletor: 'canvas, table, .kpi', minimo: 1 },
  { url: '/guia.html',          nome: 'Guia',           pin: false,
    prova: 'texto do guia',     seletor: 'h2, h3', minimo: 3 }
];

(async () => {
  const b = await puppeteer.launch({ executablePath: CHROME, headless: 'new',
    args: ['--no-sandbox', '--disable-gpu'] });
  let reprovadas = 0;

  for (const t of TELAS) {
    // navegador limpo por tela: sessionStorage do PIN não vaza de uma para outra
    const ctx = await b.createBrowserContext();
    const p = await ctx.newPage();
    const erros = [];
    p.on('pageerror', e => erros.push('PAGEERROR ' + e.message.slice(0, 110)));
    p.on('console', m => m.type() === 'error'
      && !/favicon|manifest/i.test(m.text()) && erros.push(m.text().slice(0, 110)));
    await p.setViewport({ width: 400, height: 860, isMobile: true, hasTouch: true });

    let http = 0;
    p.on('response', r => { if (r.url().endsWith(t.url) || r.url().endsWith(t.url + '/')) http = r.status(); });

    try {
      await p.goto(BASE + t.url, { waitUntil: 'networkidle2', timeout: 60000 });
      await espera(1200);
      let gateAntes = 'n/a';
      if (t.pin) {
        gateAntes = await p.evaluate(() =>
          getComputedStyle(document.getElementById('gate')).display);
        await p.type('#pin', PIN_TESTE);
        await p.click('#btnEntrar');
      }
      await espera(6500);

      const r = await p.evaluate(sel => ({
        gate: document.getElementById('gate')
          ? getComputedStyle(document.getElementById('gate')).display : 'sem gate',
        achou: document.querySelectorAll(sel).length,
        texto: (document.body.innerText || '').replace(/\s+/g, ' ').trim().length,
        estouraLargura: document.documentElement.scrollWidth > innerWidth + 1
      }), t.seletor);

      const passouLogin = !t.pin || r.gate === 'none';
      const temConteudo = r.achou >= t.minimo;
      const ok = passouLogin && temConteudo && !erros.length && !r.estouraLargura;
      if (!ok) reprovadas++;

      console.log(`${ok ? 'OK  ' : 'FALHA'} ${t.nome.padEnd(16)} HTTP ${http || '?'} · `
        + `login ${passouLogin ? 'passou' : 'TRAVOU'} · ${t.prova}: ${r.achou}`
        + (temConteudo ? '' : ` (esperava ${t.minimo}+) <<<`)
        + ` · ${r.texto} caracteres na tela`
        + (r.estouraLargura ? ' · ROLAGEM HORIZONTAL <<<' : ''));
      if (erros.length) console.log('      erros: ' + erros.join(' | '));
    } catch (e) {
      reprovadas++;
      console.log(`FALHA ${t.nome.padEnd(16)} não carregou: ${e.message.slice(0, 90)}`);
    }
    await ctx.close();
  }

  console.log(`\n=== ${TELAS.length - reprovadas} de ${TELAS.length} telas passaram ===`);
  await b.close();
  process.exit(reprovadas ? 1 : 0);
})().catch(e => { console.error('FALHOU:', e.message); process.exit(1); });
