# -*- coding: utf-8 -*-
"""Gera o SQL de importação do AGOSTO 2026.xlsx.

Importa a lista de vendas por atendente (colunas A:E), que reconcilia com o
bloco VENDAS POR VENDEDOR. O bloco de fechamento (DINHEIRO/CARTÃO/PIX) vem
do extrato da maquininha e do PIX e NÃO reconcilia com essa lista — por isso
entra em colunas `declarado_*`, para a diferença ficar visível.
"""
import os
import openpyxl, re, unicodedata
from collections import defaultdict

P = r"C:\Users\nissa\Downloads\pmc clientes\Solfarma\AGOSTO 2026.xlsx"
ANO, MES = 2026, 8

def norm(s):
    s = unicodedata.normalize('NFKD', str(s or '')).encode('ascii', 'ignore').decode()
    return re.sub(r'\s+', ' ', s).strip().upper()

FORMA = {'$': 'DINHEIRO', 'DINHEIRO': 'DINHEIRO', 'PIX': 'PIX', 'LINK': 'LINK',
         'DEPOSITO': 'DEPOSITO', 'VISA DB': 'VISA DB', 'VISA CD': 'VISA CD',
         'VISA 2X': 'VISA 2X', 'VISA 3X': 'VISA 3X', 'VISA 4X': 'VISA 4X',
         'MASTER DB': 'MASTER DB', 'MASTER CD': 'MASTER CD', 'MASTER 2X': 'MASTER 2X',
         'MASTER 3X': 'MASTER 3X', 'MASTER3X': 'MASTER 3X', 'MASTER 4X': 'MASTER 4X',
         'MAESTRO DB': 'MAESTRO DB', 'ELO DB': 'ELO DB', 'ELO CD': 'ELO CD',
         'ELO': 'ELO CD', 'ELO 3X': 'ELO 3X', 'AMEX': 'AMEX',
         'CARTAO DE TODOS': 'CARTAO DE TODOS'}

PESSOA = {'LUANA': 'Luana', 'SENA': 'Caroline Sena', 'SATO': 'Caroline Sato',
          'NA SATO': 'Caroline Sato', 'SANTOS': 'Caroline Santos',
          'ANA': 'Ana Caroline', 'ANA CAROLINE': 'Ana Caroline', 'GEO': 'Geovana',
          'GEOVANA': 'Geovana', 'MARTA': 'Marta', 'NATALIA': 'Natalia',
          'LEANDRA': 'Leandra', 'MEIRE': 'Meire'}

def tipo_de(m):
    m = norm(m)
    if 'FUNC' in m: return 'funcionario'
    if 'SINAL' in m: return 'sinal'
    if 'RESTANTE' in m: return 'restante'
    return 'normal'

def sq(v):
    return 'null' if v is None else "'" + str(v).replace("'", "''") + "'"

wb = openpyxl.load_workbook(P, data_only=True)
pag, sai, dia_rows = [], [], []
sem_forma, sem_pessoa = defaultdict(int), defaultdict(int)

for nome in wb.sheetnames:
    if not nome.strip().isdigit():
        continue
    ws = wb[nome]
    data = f"{ANO}-{MES:02d}-{int(nome):02d}"
    fech, confs, n = {}, [], 0

    for r in ws.iter_rows(min_row=2, max_row=ws.max_row, max_col=16, values_only=True):
        c = list(r) + [None] * (16 - len(r))

        # A:E — venda: requisição, valor, forma, atendente, marcação
        if c[0] is not None and isinstance(c[1], (int, float)) and c[2]:
            bruto = norm(c[2])
            f = FORMA.get(bruto)
            obs = None
            if not f:
                # Pagamento dividido entre duas formas: sem saber o rateio,
                # vai para MISTO em vez de inflar dinheiro/cartão/pix.
                if '/' in bruto:
                    f, obs = 'MISTO', 'Forma na planilha: ' + bruto
                else:
                    f, obs = 'OUTROS', 'Forma na planilha: ' + bruto
                    sem_forma[bruto] += 1
            p = PESSOA.get(norm(c[3])) if c[3] else None
            if c[3] and not p:
                sem_pessoa[norm(c[3])] += 1
            marca = str(c[4]).strip() if c[4] else None
            if marca and tipo_de(marca) == 'normal':
                obs = (obs + ' | ' if obs else '') + marca
            pag.append((data, str(c[0]).strip(), float(c[1]), f, p, tipo_de(marca), obs))
            n += 1

        # F:G — bloco de fechamento
        if c[5] and isinstance(c[6], (int, float)):
            rot = norm(c[5])
            if rot in ('DINHEIRO', 'OUTROS', 'CARTAO', 'SAIDA', 'PIX', 'TROCO', 'TROCO ANT'):
                fech.setdefault(rot, float(c[6]))

        # I:J — saídas
        if isinstance(c[8], (int, float)) and c[9] and not isinstance(c[9], (int, float)):
            sai.append((data, float(c[8]), str(c[9]).strip()))

        # I — conferência de abertura e de fechamento, em texto livre
        if isinstance(c[8], str) and 'R$' in c[8]:
            confs.append(c[8].strip())

    if n:
        dia_rows.append((data, fech, confs))

print(f"pagamentos={len(pag)}  saidas={len(sai)}  dias={len(dia_rows)}")
print("formas sem mapa:", dict(sem_forma) or "nenhuma")
print("atendentes sem mapa:", dict(sem_pessoa) or "nenhum")

L = ["-- Importação do AGOSTO 2026.xlsx — lista de vendas por atendente.",
     "-- Reexecutável: apaga só o que veio da planilha, preserva o que o app lançou.",
     "delete from public.caixa_pagamentos where origem_planilha is true;",
     "delete from public.caixa_saidas     where origem_planilha is true;",
     "delete from public.caixa_dia        where origem = 'planilha';"]

vals = [f"('{d}',{sq(req)},{v},{sq(f)},{sq(p)},{sq(t)},{sq(obs)})"
        for d, req, v, f, p, t, obs in pag]
for i in range(0, len(vals), 350):
    L.append("insert into public.caixa_pagamentos "
             "(data,requisicao,valor,forma,pessoa_id,tipo,observacao,origem_planilha)\n"
             "select x.d::date,x.req,x.v::numeric,x.f,p.id,x.t,x.obs,true from (values\n"
             + ",\n".join(vals[i:i + 350])
             + "\n) as x(d,req,v,f,pnome,t,obs) left join public.pessoas p on p.nome=x.pnome;")

vals = [f"('{d}'::date,{v},{sq(cat)},true)" for d, v, cat in sai]
if vals:
    L.append("insert into public.caixa_saidas (data,valor,categoria,origem_planilha) values\n"
             + ",\n".join(vals) + ";")

vals = []
for d, f, confs in dia_rows:
    ab = sq(confs[0]) if len(confs) > 0 else 'null'
    fe = sq(confs[1]) if len(confs) > 1 else 'null'
    g = lambda k: (f[k] if k in f else 'null')   # declarado aceita null
    g0 = lambda k: (f[k] if k in f else 0)       # troco é NOT NULL
    # "TROCO ANT" é o troco herdado do dia anterior, lançado como negativo.
    troco_ab = abs(f['TROCO ANT']) if 'TROCO ANT' in f else 0
    total = None
    if f:
        total = round(g0('DINHEIRO') + g0('CARTAO') + g0('PIX') + g0('OUTROS')
                      + g0('SAIDA') + g0('TROCO') + (f.get('TROCO ANT') or 0), 2)
    vals.append(f"('{d}'::date,{troco_ab},{g0('TROCO')},{ab},{fe},"
                f"{g('DINHEIRO')},{g('CARTAO')},{g('PIX')},{g('OUTROS')},{g('SAIDA')},"
                f"{total if total is not None else 'null'},'planilha',now())")
L.append("insert into public.caixa_dia (data,troco_abertura,troco_fechamento,"
         "conferencia_abertura,conferencia_fechamento,declarado_dinheiro,declarado_cartao,"
         "declarado_pix,declarado_outros,declarado_saida,declarado_total,origem,fechado_em) values\n"
         + ",\n".join(vals) + ";")

# Sai ao lado deste arquivo. Antes apontava para uma pasta de trabalho de
# outro projeto, que nao tem nada que fazer no repositorio da SolFarma.
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "import_caixa.sql")
sql = "\n".join(L)
open(out, "w", encoding="utf-8").write(sql)
print("SQL gerado:", len(sql), "bytes,", len(L), "comandos")
