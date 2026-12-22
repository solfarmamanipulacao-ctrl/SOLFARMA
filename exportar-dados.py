# Exporta os dados do sistema para CSV e JSON e fecha tudo num zip.
#
# Backup de DADOS, nao do banco inteiro: a chave publica usada aqui nao enxerga
# config (os PINs), pessoas_dados (CPF, RG) nem sugestoes, e nao traz a
# estrutura - funcoes, views e politicas. Para o backup completo, use o painel
# do Supabase em Database -> Backups.
#
#   python -I exportar-dados.py "C:/caminho/da/pasta"
#
# Sem argumento, grava em ../entregas ao lado do repositorio.

import csv, datetime, io, json, os, sys, urllib.request, zipfile

URL = 'https://tyfspjuiqdcryrqbokkp.supabase.co/rest/v1'
KEY = 'sb_publishable_q-QId4mFs3Jst-puD6oa9Q_H8XxfPE4'
PASSO = 1000

TABELAS = ['atividades', 'caixa_dia', 'caixa_pagamentos', 'caixa_saidas',
           'formas_pagamento', 'lancamentos', 'metas', 'mudancas',
           'pessoas', 'pessoas_unidades', 'ponto', 'requisicoes', 'unidades']


def buscar(tabela, inicio, fim):
    req = urllib.request.Request(
        URL + '/' + tabela + '?select=*',
        headers={'apikey': KEY, 'Authorization': 'Bearer ' + KEY,
                 'Range': '%d-%d' % (inicio, fim), 'Range-Unit': 'items'})
    with urllib.request.urlopen(req, timeout=180) as r:
        return json.loads(r.read().decode('utf-8'))


def todas_as_linhas(tabela):
    linhas, inicio = [], 0
    while True:
        lote = buscar(tabela, inicio, inicio + PASSO - 1)
        linhas.extend(lote)
        if len(lote) < PASSO:
            return linhas
        inicio += PASSO


def colunas(linhas):
    # Uma linha pode vir sem uma chave nula; junta o conjunto de todas.
    vistas, ordem = set(), []
    for l in linhas:
        for k in l:
            if k not in vistas:
                vistas.add(k)
                ordem.append(k)
    return ordem


def csv_de(linhas):
    cols = colunas(linhas)
    # utf-8-sig: sem o BOM o Excel em portugues abre acentos errados.
    buf = io.StringIO(newline='')
    w = csv.DictWriter(buf, fieldnames=cols or ['sem_dados'], delimiter=';')
    w.writeheader()
    for l in linhas:
        w.writerow({c: ('' if l.get(c) is None else l.get(c)) for c in cols})
    return buf.getvalue().encode('utf-8-sig')


def main():
    destino = sys.argv[1] if len(sys.argv) > 1 else os.path.join(
        os.path.dirname(os.path.abspath(__file__)), '..', 'entregas')
    destino = os.path.abspath(destino)
    os.makedirs(destino, exist_ok=True)

    hoje = datetime.date.today().isoformat()
    caminho = os.path.join(destino, 'solfarma-backup-dados-%s.zip' % hoje)

    resumo = [['tabela', 'linhas', 'data_mais_antiga', 'data_mais_recente']]
    total = 0

    with zipfile.ZipFile(caminho, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for t in TABELAS:
            linhas = todas_as_linhas(t)
            total += len(linhas)
            z.writestr('json/%s.json' % t,
                       json.dumps(linhas, ensure_ascii=False, indent=1))
            z.writestr('csv/%s.csv' % t, csv_de(linhas))
            datas = [l['data'] for l in linhas if l.get('data')]
            resumo.append([t, len(linhas),
                           min(datas) if datas else '',
                           max(datas) if datas else ''])
            print('%-18s %6d linhas' % (t, len(linhas)))

        buf = io.StringIO(newline='')
        csv.writer(buf, delimiter=';').writerows(resumo)
        z.writestr('resumo.csv', buf.getvalue().encode('utf-8-sig'))

    print('\n%d linhas em %s' % (total, caminho))
    return caminho


if __name__ == '__main__':
    main()
