/* SolFarma — tema claro/escuro (botão sol e lua).
   A escolha fica salva no aparelho (localStorage). Sem escolha, segue o claro,
   que é como o sistema sempre foi. Carregado no <head> de toda tela, antes do
   CSS pintar, para não piscar branco ao abrir no escuro. */
(function () {
  var CHAVE = 'solfarma_tema';
  var raiz = document.documentElement;
  function ler() { try { return localStorage.getItem(CHAVE); } catch (e) { return null; } }
  function aplicar(t) {
    if (t === 'escuro') raiz.setAttribute('data-tema', 'escuro');
    else raiz.removeAttribute('data-tema');
    var m = document.querySelector('meta[name="theme-color"]');
    if (m) m.setAttribute('content', t === 'escuro' ? '#0B1622' : '#16365E');
  }
  aplicar(ler());

  var SOL = '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4.2"/><path d="M12 2.5v2.2M12 19.3v2.2M4.6 4.6l1.6 1.6M17.8 17.8l1.6 1.6M2.5 12h2.2M19.3 12h2.2M4.6 19.4l1.6-1.6M17.8 6.2l1.6-1.6"/></svg>';
  var LUA = '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M20.5 14.6A8.5 8.5 0 0 1 9.4 3.5a8.5 8.5 0 1 0 11.1 11.1z"/></svg>';


  /* Gráficos (Chart.js, em adm, painel e apresentação): as telas escrevem as
     cores fixas do tema claro. No escuro, troca linha de grade, texto e a borda
     das fatias pelas cores do tema; no claro, devolve exatamente as originais. */
  // Voltar ao claro: o que a tela não tinha definido volta a não existir,
  // para o Chart.js usar o padrão dele, como antes do botão existir.
  function poe(obj, k, v) { if (v === undefined) delete obj[k]; else obj[k] = v; }
  function cor(v) { return getComputedStyle(raiz).getPropertyValue(v).trim(); }
  var pluginGrafico = {
    id: 'temaSolfarma',
    beforeUpdate: function (chart) {
      var escuro = raiz.getAttribute('data-tema') === 'escuro';
      var o = chart.options;
      if (!o.$temaOrig) o.$temaOrig = { escalas: {}, legenda: o.plugins && o.plugins.legend && o.plugins.legend.labels ? o.plugins.legend.labels.color : undefined };
      var orig = o.$temaOrig;
      Object.keys(o.scales || {}).forEach(function (k) {
        var sc = o.scales[k];
        if (!(k in orig.escalas)) orig.escalas[k] = { grade: sc.grid && sc.grid.color, texto: sc.ticks && sc.ticks.color };
        if (sc.grid) poe(sc.grid, 'color', escuro ? cor('--line') : orig.escalas[k].grade);
        if (sc.ticks) poe(sc.ticks, 'color', escuro ? cor('--txt-dim') : orig.escalas[k].texto);
      });
      if (o.plugins && o.plugins.legend && o.plugins.legend.labels)
        poe(o.plugins.legend.labels, 'color', escuro ? cor('--txt-dim') : orig.legenda);
      // Séries pintadas de azul-marinho somem no fundo escuro: usa um azul claro.
      var MARINHO = /^#(16365E|0E2745|1B4173)$/i;
      function troca(v) {
        if (Array.isArray(v)) return v.map(troca);
        return (typeof v === 'string' && MARINHO.test(v)) ? '#6FA3E0' : v;
      }
      chart.data.datasets.forEach(function (d) {
        ['backgroundColor', 'borderColor', 'pointBackgroundColor'].forEach(function (c) {
          if (!d.$corOrig) d.$corOrig = {};
          if (!(c in d.$corOrig)) d.$corOrig[c] = d[c];
          if (d.$corOrig[c] !== undefined) d[c] = escuro ? troca(d.$corOrig[c]) : d.$corOrig[c];
        });
      });
      var tipo = chart.config.type;
      if (tipo === 'doughnut' || tipo === 'pie') chart.data.datasets.forEach(function (d) {
        if (!('$bordaOrig' in d)) d.$bordaOrig = d.borderColor;
        poe(d, 'borderColor', escuro ? cor('--surface') : d.$bordaOrig);
      });
    }
  };
  var defaultsOrig = null;
  function ajustarGraficos() {
    var C = window.Chart;
    if (!C || !C.register) return;
    if (!C.registry.plugins.get('temaSolfarma')) C.register(pluginGrafico);
    if (!defaultsOrig) defaultsOrig = { texto: C.defaults.color, borda: C.defaults.borderColor };
    var escuro = raiz.getAttribute('data-tema') === 'escuro';
    C.defaults.color = escuro ? cor('--txt-dim') : defaultsOrig.texto;
    C.defaults.borderColor = escuro ? cor('--line') : defaultsOrig.borda;
    Object.values(C.instances || {}).forEach(function (g) { g.update('none'); });
  }

  var botoes = [];
  function pintar() {
    var escuro = raiz.getAttribute('data-tema') === 'escuro';
    // Mostra o destino: no claro aparece a lua (ir para o escuro), e vice-versa.
    var txt = escuro ? 'Mudar para o fundo claro' : 'Mudar para o fundo escuro';
    botoes.forEach(function (b) {
      b.innerHTML = escuro ? SOL : LUA;
      b.setAttribute('aria-label', txt);
      b.title = txt;
    });
  }
  function criar(classe, pai, depoisDe) {
    var b = document.createElement('button');
    b.type = 'button';
    b.className = 'btn-tema ' + classe;
    b.onclick = function () {
      var novo = raiz.getAttribute('data-tema') === 'escuro' ? 'claro' : 'escuro';
      try { localStorage.setItem(CHAVE, novo); } catch (e) {}
      aplicar(novo);
      pintar();
      ajustarGraficos();
    };
    if (depoisDe) depoisDe.insertAdjacentElement('afterend', b); else pai.appendChild(b);
    botoes.push(b);
  }
  function montar() {
    if (botoes.length) return;
    // No cabeçalho, quando a tela tem um; senão, flutuando no canto.
    var cab = document.querySelector('header .hdr-in');
    // Logo depois do botão Áreas, que fica na primeira linha do cabeçalho em
    // todas as telas: no celular o botão não cai sozinho numa linha nova.
    if (cab) criar('no-cabecalho', cab, cab.querySelector('a[href*="inicio"]'));
    else criar('flutuante', document.body);
    // A tela de PIN cobre o cabeçalho: ela ganha o seu próprio botão, que some junto com ela.
    var gate = document.getElementById('gate');
    if (gate && cab) criar('flutuante', gate);
    pintar();
    ajustarGraficos();
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', montar);
  else montar();

  // Outra aba mudou o tema: acompanha.
  window.addEventListener('storage', function (e) { if (e.key === CHAVE) { aplicar(e.newValue); pintar(); ajustarGraficos(); } });
})();
