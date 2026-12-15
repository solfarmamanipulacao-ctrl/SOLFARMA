// Prova de que pessoa nova entra na tela da propria area.
//
// Foi exatamente isso que falhou com a Alessandra: a lista de atendentes da
// recepcao vem de `pessoas_unidades`, nao da coluna `area`, e o cadastro
// gravava a area sem criar o vinculo. Este teste cria, confere o vinculo,
// move de area, confere de novo e apaga.
//
// Rode com:  $env:SOLFARMA_PIN = "..."; node verificar-cadastro.js
const puppeteer = require('puppeteer-core');
const CHROME = 'C:/Program Files/Google/Chrome/Application/chrome.exe';
const BASE = 'https://solfarma-lab.vercel.app';
const NOME = 'ZZ Teste Cadastro';
const espera = ms => new Promise(r => setTimeout(r, ms));

const PIN = process.env.SOLFARMA_PIN;
if (!PIN) {
  console.error('Defina SOLFARMA_PIN com o PIN de administracao antes de rodar.');
  process.exit(2);
}

(async () => {
  const b = await puppeteer.launch({ executablePath: CHROME, headless: 'new',
    args: ['--no-sandbox', '--disable-gpu'] });
  const p = await b.newPage();
  // Viewport alta: o botao Adicionar fica no fim de uma pagina longa, e um
  // clique em elemento fora da tela nao chega no handler.
  await p.setViewport({ width: 400, height: 2000 });
  const erros = [];
  p.on('pageerror', e => erros.push('PAGEERROR ' + e.message.slice(0, 160)));
  p.on('console', m => m.type() === 'error' && erros.push(m.text().slice(0, 160)));

  let falhas = 0;
  const diz = (ok, texto) => { if (!ok) falhas++; console.log((ok ? 'OK    ' : 'FALHA ') + texto); };

  await p.goto(BASE + '/config.html', { waitUntil: 'networkidle2', timeout: 60000 });
  await espera(1500);
  await p.type('#pin', PIN);
  await p.click('#btnEntrar');
  await espera(6000);
  diz(await p.evaluate(() => getComputedStyle(document.getElementById('gate')).display) === 'none',
      'entrou em Configurar com o PIN de administracao');

  // 1. cadastrar pelo caminho da tela
  await p.type('#np', NOME);
  await p.select('#ap', 'Recepção');
  await p.$eval('#btnAddP', e => e.scrollIntoView({ block: 'center' }));
  await espera(300);
  await p.click('#btnAddP');
  await espera(2500);
  const aviso = await p.$eval('#msgP', e => e.textContent.trim());
  diz(aviso.includes(NOME), 'botao Adicionar respondeu: "' + aviso + '"');

  // 2. a linha tem de dizer em que tela a pessoa aparece
  const linha = await p.evaluate(nome => {
    const l = [...document.querySelectorAll('.pes-linha')]
      .find(x => x.querySelector('.in-nome').value === nome);
    return l ? { id: l.dataset.id, area: l.querySelector('.in-area').value,
                 uso: l.querySelector('.uso').innerText.trim() } : null;
  }, NOME);
  diz(!!linha, 'a pessoa aparece na lista da equipe');
  if (!linha) { await b.close(); process.exit(1); }
  diz(/aparece em/i.test(linha.uso), 'a linha diz a tela: "' + linha.uso.split('·')[0].trim() + '"');

  // 3. o vinculo de unidade tem de existir, senao ela some das telas
  const vinculo = await p.evaluate(async id => {
    const v = await sb.from('pessoas_unidades').select('unidades(slug)').eq('pessoa_id', id);
    return (v.data || []).map(x => x.unidades.slug);
  }, linha.id);
  diz(vinculo.includes('recepcao'), 'ligada na unidade da area: ' + JSON.stringify(vinculo));

  // 4. trocar a area tem de mover o vinculo, nao acumular
  const depois = await p.evaluate(async (pin, id, nome) => {
    const m = await sb.rpc('admin_salvar_pessoa',
      { p_pin: pin, p_id: id, p_nome: nome, p_area: 'Pesagem', p_funcao: 'Teste', p_ativo: true });
    if (m.error) return { erro: m.error.message };
    const v = await sb.from('pessoas_unidades').select('unidades(slug)').eq('pessoa_id', id);
    return { slugs: (v.data || []).map(x => x.unidades.slug) };
  }, PIN, linha.id, NOME);
  diz(!depois.erro && depois.slugs.length === 1 && depois.slugs[0] === 'pesagem',
      'trocar para Pesagem moveu o vinculo: ' + JSON.stringify(depois.slugs || depois.erro));

  // 5. a tela da recepcao nao pode mais mostrar ela
  const p2 = await b.newPage();
  await p2.setViewport({ width: 400, height: 900 });
  await p2.goto(BASE + '/recepcao.html', { waitUntil: 'networkidle2', timeout: 60000 });
  await espera(1200);
  await p2.type('#pin', PIN);
  await p2.click('#btnEntrar');
  await espera(6000);
  const atendentes = await p2.$$eval('#listaPessoas .person', ns => ns.map(n => n.innerText.trim()));
  diz(atendentes.length >= 3 && !atendentes.some(a => a.includes(NOME)),
      'recepcao lista ' + atendentes.length + ' atendentes e nao mostra quem saiu da area');
  await p2.close();

  // 6. limpar
  const limpeza = await p.evaluate(async (pin, id) => {
    const d = await sb.rpc('admin_excluir_pessoa', { p_pin: pin, p_id: id });
    return d.error ? 'ERRO ' + d.error.message : 'apagada';
  }, PIN, linha.id);
  diz(limpeza === 'apagada', 'ficha de teste removida (' + limpeza + ')');

  if (erros.length) console.log('\nerros na pagina:\n  ' + erros.join('\n  '));
  console.log('\n=== ' + (falhas ? falhas + ' falha(s)' : 'tudo certo') + ' ===');
  await b.close();
  process.exit(falhas ? 1 : 0);
})().catch(e => { console.error('FALHOU:', e.message); process.exit(1); });
