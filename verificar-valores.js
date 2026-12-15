// Confere o leitor de dinheiro do app.js, sem navegador.
//
// A equipe digita valor de todo jeito, e um erro aqui vira dinheiro errado no
// banco sem avisar ninguem. Foi o caso de "230.000": o parseFloat cru devolvia
// 230, e a meta do mes virava R$ 230,00.
//
// Rode com:  node verificar-valores.js
const fs = require('fs');

const src = fs.readFileSync(__dirname + '/app.js', 'utf8');
const corpo = src.match(/const lerValor = txt => \{[\s\S]*?\n\}/);
if (!corpo) { console.error('nao achei lerValor em app.js'); process.exit(2); }
const lerValor = new Function('return (' + corpo[0].replace('const lerValor = ', '') + ')')();

const casos = [
  // como a equipe escreve de verdade
  ['230.000',      230000,     'milhar com ponto, sem centavos'],
  ['230.000,00',   230000,     'milhar com ponto e centavos'],
  ['1.234.567,89', 1234567.89, 'dois pontos de milhar'],
  ['R$ 1.500,00',  1500,       'com simbolo e espaco'],
  ['1.500',        1500,       'mil e quinhentos, nao um e meio'],
  ['23.000',       23000,      'vinte e tres mil'],
  ['2.000,50',     2000.5,     'milhar com centavos quebrados'],
  ['0,50',         0.5,        'so centavos'],
  // como maquina e teclado numerico escrevem
  ['230000',       230000,     'so digito'],
  ['230000.00',    230000,     'ponto decimal, jeito de maquina'],
  ['1234.56',      1234.56,    'ponto decimal com centavos'],
  ['12.5',         12.5,       'ponto decimal, uma casa'],
  ['1500',         1500,       'inteiro'],
  ['19',           19,         'numero de dias uteis']
];

let mau = 0;
for (const [txt, esperado, porque] of casos) {
  const v = lerValor(txt);
  const ok = Math.abs(v - esperado) < 0.001;
  if (!ok) mau++;
  console.log((ok ? 'ok    ' : 'FALHA ') + txt.padEnd(14) + '-> ' + String(v).padEnd(12)
    + (ok ? porque : 'esperava ' + esperado + ' (' + porque + ')'));
}
console.log('\n=== ' + (mau ? mau + ' falha(s)' : casos.length + ' casos, todos certos') + ' ===');
process.exit(mau ? 1 : 0);
