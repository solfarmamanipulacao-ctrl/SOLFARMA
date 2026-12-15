/* SolFarma — base comum das quatro áreas.
   Cliente Supabase, formatação, avisos, porta de PIN e descoberta de unidade. */

const SUPABASE_URL = 'https://tyfspjuiqdcryrqbokkp.supabase.co';
const SUPABASE_KEY = 'sb_publishable_q-QId4mFs3Jst-puD6oa9Q_H8XxfPE4';
const sb = supabase.createClient(SUPABASE_URL, SUPABASE_KEY);

/* ---------- datas ---------- */
// Sempre no fuso local. `new Date().toISOString()` devolveria o dia de
// ontem depois das 21h em Brasília — no caixa isso seria um erro caro.
const hoje = () => {
  const d = new Date();
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};
const diasAtras = n => {
  const d = new Date();
  d.setDate(d.getDate() - n);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
};
const fmtData = iso => iso ? iso.slice(8, 10) + '/' + iso.slice(5, 7) : '';
const fmtDataLonga = iso => {
  if (!iso) return '';
  const [a, m, d] = iso.split('-').map(Number);
  const dt = new Date(a, m - 1, d);
  const dias = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'];
  return `${dias[dt.getDay()]}, ${String(d).padStart(2, '0')}/${String(m).padStart(2, '0')}`;
};

/* ---------- números ---------- */
const fmtMoeda = v => (Number(v) || 0).toLocaleString('pt-BR',
  { style: 'currency', currency: 'BRL' });
const fmtNum = (v, casas = 0) => (Number(v) || 0).toLocaleString('pt-BR',
  { minimumFractionDigits: casas, maximumFractionDigits: casas });
const fmtPct = v => v == null ? '—' : (Number(v) * 100).toFixed(1).replace('.', ',') + '%';

// Aceita "1.234,56", "1234.56", "1234,56" e "230.000" — a equipe digita de
// todo jeito. O ponto sozinho é ambíguo: em "1234.56" separa centavos, em
// "230.000" separa milhar. Quem escreve "230.000" quer duzentos e trinta mil,
// e o parseFloat cru devolvia 230 — uma meta de R$ 230,00 no lugar de
// R$ 230.000,00. Por isso ponto em grupos de três, sem vírgula, é milhar.
const lerValor = txt => {
  if (txt == null) return NaN;
  let s = String(txt).trim().replace(/[R$\s]/g, '');
  if (s.includes(',')) s = s.replace(/\./g, '').replace(',', '.');
  else if (/^\d{1,3}(\.\d{3})+$/.test(s)) s = s.replace(/\./g, '');
  return parseFloat(s);
};

/* ---------- interface ---------- */
const $ = sel => document.querySelector(sel);
const $$ = sel => [...document.querySelectorAll(sel)];
const esc = s => String(s ?? '').replace(/[&<>"']/g,
  c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

let _toastTimer;
function toast(msg, tipo = '') {
  let t = $('#toast');
  if (!t) {
    t = document.createElement('div');
    t.id = 'toast';
    t.className = 'toast';
    document.body.appendChild(t);
  }
  t.textContent = msg;
  t.className = 'toast show ' + tipo;
  clearTimeout(_toastTimer);
  _toastTimer = setTimeout(() => { t.className = 'toast ' + tipo; }, 2600);
}

/* ---------- unidade ---------- */
// Ordem de descoberta: domínio próprio → ?u=slug → o que ficou salvo.
// É isso que faz `capsulas.solfarma...` abrir já na unidade certa quando
// os domínios existirem, sem tocar em uma linha de código.
async function resolverUnidade(tipoEsperado) {
  const { data: unidades } = await sb.from('unidades')
    .select('*').eq('ativo', true).order('ordem');
  if (!unidades || !unidades.length) return { unidades: [], atual: null };

  const host = location.hostname;
  const qs = new URLSearchParams(location.search).get('u');
  const salvo = localStorage.getItem('solfarma_unidade');

  let atual = unidades.find(u => u.dominio && u.dominio === host)
           || unidades.find(u => u.slug === qs)
           || unidades.find(u => u.slug === salvo);

  const candidatas = tipoEsperado
    ? unidades.filter(u => u.tipo === tipoEsperado)
    : unidades;

  // Se a unidade lembrada não serve para esta tela, ignora.
  if (atual && tipoEsperado && atual.tipo !== tipoEsperado) atual = null;
  if (!atual && candidatas.length === 1) atual = candidatas[0];

  return { unidades, candidatas, atual };
}

function guardarUnidade(slug) {
  localStorage.setItem('solfarma_unidade', slug);
}

/* ---------- equipe ---------- */
// Pessoas de uma unidade, considerando quem atua em mais de uma
// (a Marta faz Dermato e atende na recepção).
async function pessoasDaUnidade(unidadeId) {
  const { data, error } = await sb.from('pessoas_unidades')
    .select('pessoas!inner(id,nome,area,funcao,ativo,ordem)')
    .eq('unidade_id', unidadeId);
  if (error) throw error;
  return (data || [])
    .map(r => r.pessoas)
    .filter(p => p && p.ativo)
    .sort((a, b) => (a.ordem - b.ordem) || a.nome.localeCompare(b.nome));
}

/* ---------- porta de PIN ---------- */
// O PIN nunca fica salvo em texto puro sem prazo: guarda por 8h e some.
const PIN_CHAVE = 'solfarma_pin';
const PIN_HORAS = 8;

function pinGuardado() {
  try {
    const bruto = sessionStorage.getItem(PIN_CHAVE);
    if (!bruto) return null;
    const { pin, ate } = JSON.parse(bruto);
    if (Date.now() > ate) { sessionStorage.removeItem(PIN_CHAVE); return null; }
    return pin;
  } catch { return null; }
}

function guardarPin(pin) {
  sessionStorage.setItem(PIN_CHAVE,
    JSON.stringify({ pin, ate: Date.now() + PIN_HORAS * 3600 * 1000 }));
}

async function validarPin(pin, nivel) {
  const { data, error } = await sb.rpc('validar_pin',
    { p_pin: pin, p_nivel: nivel || 'admin' });
  if (error) throw error;
  return data === true;
}

// Monta a tela de PIN e só chama `aoEntrar` quando o PIN confere.
// nivel: 'operacao' nas telas de recepcao e caixa, 'admin' no resto.
// O PIN de administracao abre as duas, entao quem administra nao precisa
// decorar dois numeros.
async function protegerComPin(subtitulo, aoEntrar, nivel) {
  const gate = $('#gate');
  const entrar = async pin => {
    try {
      if (!await validarPin(pin, nivel)) return false;
      guardarPin(pin);
      gate.style.display = 'none';
      await aoEntrar(pin);
      return true;
    } catch (e) {
      $('#erroPin').textContent = 'Erro de conexão. Tente de novo.';
      return false;
    }
  };

  const salvo = pinGuardado();
  if (salvo && await entrar(salvo)) return;
  // Chegou aqui com PIN guardado significa que ele nao vale NESTA tela -
  // tipicamente o de operacao tentando abrir administracao. Limpa para a
  // pessoa nao ficar vendo "PIN incorreto" sem ter digitado nada.
  if (salvo) { try { sessionStorage.removeItem('solfarma_pin'); } catch (e) {} }

  const campo = $('#pin'), botao = $('#btnEntrar'), erro = $('#erroPin');
  if ($('#gateSub') && subtitulo) $('#gateSub').textContent = subtitulo;
  const tentar = async () => {
    erro.textContent = '';
    botao.disabled = true;
    if (!await entrar(campo.value.trim())) {
      erro.textContent = erro.textContent || 'PIN incorreto.';
      campo.value = '';
      campo.focus();
    }
    botao.disabled = false;
  };
  botao.onclick = tentar;
  campo.onkeydown = e => { if (e.key === 'Enter') tentar(); };
  campo.focus();
}

/* ---------- exportação ---------- */
function baixarCsv(nome, linhas) {
  // Ponto e vírgula e BOM: é assim que o Excel em português abre certo.
  const csv = '﻿' + linhas
    .map(l => l.map(c => {
      const s = String(c ?? '');
      return /[;"\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
    }).join(';'))
    .join('\n');
  const url = URL.createObjectURL(new Blob([csv], { type: 'text/csv;charset=utf-8' }));
  const a = document.createElement('a');
  a.href = url;
  a.download = nome;
  // Precisa estar na página e o endereço só pode ser descartado depois que o
  // navegador leu o arquivo. Revogar na mesma linha do clique cancela o
  // download sem avisar ninguém: o botão parecia funcionar e nada baixava.
  a.style.display = 'none';
  document.body.appendChild(a);
  a.click();
  setTimeout(() => { URL.revokeObjectURL(url); a.remove(); }, 4000);
}

/* ---------- painel deslizante ---------- */
function abrirSheet(id) { $(id).classList.add('show'); }
function fecharSheet(id) { $(id).classList.remove('show'); }
// Tocar fora fecha; tocar dentro, não.
function ligarSheet(id) {
  const s = $(id);
  s.addEventListener('click', e => { if (e.target === s) fecharSheet(id); });
}

/* ---------- gaveta: os lançamentos por trás de um número ----------
   Um só motor para as três telas. Quem chama só diz qual recorte quer;
   montar tabela, fichas de resumo e CSV é problema daqui. É o que torna
   barato deixar todo número clicável em vez de escolher dois ou três. */

// Teto da tabela: acima disso a gaveta trava o celular da farmácia.
// O CSV continua levando tudo, e o corte é declarado na tela.
const TETO_GAVETA = 500;
let GAVETA_ABERTA = null;

function montarGaveta() {
  if ($('#sheetGaveta')) return;
  const d = document.createElement('div');
  d.className = 'sheet largo';
  d.id = 'sheetGaveta';
  d.innerHTML =
    '<div class="box">'
    + '<div class="gaveta-topo"><div><h3 id="gavetaTitulo">Detalhe</h3>'
    + '<p id="gavetaConta"></p></div>'
    + '<div class="gaveta-acoes">'
    + '<button class="btn" id="btnCsvGaveta">Exportar CSV</button>'
    + '<button class="btn" id="btnFechaGaveta">Fechar</button></div></div>'
    + '<div class="fichas hide" id="gavetaFichas"></div>'
    + '<div class="aviso hide" id="gavetaCorte"></div>'
    + '<div class="gaveta-corpo rolar"><table id="gavetaTabela"></table></div>'
    + '</div>';
  document.body.appendChild(d);

  $('#btnFechaGaveta').onclick = () => fecharSheet('#sheetGaveta');
  $('#btnCsvGaveta').onclick = () => {
    if (!GAVETA_ABERTA) return;
    baixarCsv(`solfarma-${GAVETA_ABERTA.arquivo || 'detalhe'}-${hoje()}.csv`,
              [GAVETA_ABERTA.colunas, ...GAVETA_ABERTA.linhas]);
  };
  document.addEventListener('keydown', e => {
    if (e.key === 'Escape') fecharSheet('#sheetGaveta');
  });
  ligarSheet('#sheetGaveta');
}

function abrirGaveta(d) {
  montarGaveta();
  GAVETA_ABERTA = d;
  const mostradas = d.linhas.slice(0, TETO_GAVETA);
  const cortadas = d.linhas.length - mostradas.length;

  $('#gavetaTitulo').textContent = d.titulo;
  $('#gavetaConta').textContent = d.conta || '';

  const fichas = (d.fichas || []).filter(Boolean);
  $('#gavetaFichas').innerHTML = fichas
    .map(f => `<div class="ficha"><span>${esc(f[0])}</span><b>${esc(f[1])}</b></div>`).join('');
  $('#gavetaFichas').classList.toggle('hide', !fichas.length);

  $('#gavetaCorte').classList.toggle('hide', cortadas <= 0);
  if (cortadas > 0) $('#gavetaCorte').innerHTML =
    `Mostrando as ${fmtNum(TETO_GAVETA)} primeiras de ${fmtNum(d.linhas.length)} linhas. `
    + '<b>Exportar CSV</b> leva todas.';

  // As últimas colunas são numéricas e vão alinhadas à direita.
  const ehNum = i => i >= d.colunas.length - (d.numericas || 1);
  $('#gavetaTabela').innerHTML =
    '<thead><tr>' + d.colunas.map((c, i) =>
      `<th${ehNum(i) ? ' class="n"' : ''}>${esc(c)}</th>`).join('') + '</tr></thead><tbody>'
    + (mostradas.length
        ? mostradas.map(l => '<tr>' + l.map((c, i) =>
            `<td${ehNum(i) ? ' class="n"' : ''}>${esc(c)}</td>`).join('') + '</tr>').join('')
        : `<tr><td colspan="${d.colunas.length}" class="vazio">`
          + `${esc(d.vazio || 'Nenhum lançamento neste recorte.')}</td></tr>`)
    + '</tbody>';

  abrirSheet('#sheetGaveta');
  $('#btnFechaGaveta').focus();
}


/* ---------- campo de dinheiro ----------
   Duas coisas de uma vez:

   1. autocomplete="off". Sem isso o navegador guarda o que ja foi digitado e
      abre a lista de sugestoes por cima do que vem logo abaixo do campo. Foi
      o que travou a recepcao no video: a lista com "70" e "70,00" cobria os
      botoes Integral / Sinal / Restante e o clique nao chegava neles.

   2. Sempre duas casas. Quem digita 70 quer dizer setenta reais, e "70" ao
      lado de "70,00" na mesma tela faz a pessoa parar para conferir se e a
      mesma coisa. Formata ao sair do campo, nao enquanto digita, senao a
      virgula pula na frente do dedo. */
function ligarCampoDinheiro(sel) {
  const el = $(sel);
  if (!el) return;
  el.setAttribute('autocomplete', 'off');
  el.setAttribute('autocorrect', 'off');
  el.setAttribute('spellcheck', 'false');
  el.addEventListener('blur', () => {
    const v = lerValor(el.value);
    el.value = isFinite(v) && el.value.trim() !== ''
      ? v.toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
      : '';
  });
  // Tocar num campo que so tem zero seleciona tudo: digita por cima.
  el.addEventListener('focus', () => { if (lerValor(el.value) === 0) el.select(); });
}
