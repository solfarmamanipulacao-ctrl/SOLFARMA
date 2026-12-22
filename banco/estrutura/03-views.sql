-- SolFarma - as 6 views
-- security_invoker=on em todas: a view obedece as politicas de quem consulta,
-- nao as de quem a criou. Sem isso, uma view furaria a RLS das tabelas.

create or replace view public.v_producao with (security_invoker=on) as
 SELECT l.id, l.data, p.nome AS pessoa, p.area AS area_pessoa,
    a.codigo, a.nome AS atividade, a.area AS area_atividade,
    a.unidade, l.quantidade, l.observacao, l.criado_em
   FROM lancamentos l
     JOIN pessoas p ON p.id = l.pessoa_id
     JOIN atividades a ON a.id = l.atividade_id
  WHERE l.quantidade > 0::numeric;

create or replace view public.v_recepcao_dia with (security_invoker=on) as
 SELECT r.data, r.pessoa_id, p.nome AS pessoa,
    count(*) AS feitos,
    count(*) FILTER (WHERE r.status = 'fechado'::text) AS fechados,
    count(*) FILTER (WHERE r.status = 'perdido'::text) AS perdidos,
    count(*) FILTER (WHERE r.status = 'aberto'::text) AS abertos,
    COALESCE(sum(r.valor) FILTER (WHERE r.status = 'fechado'::text), 0::numeric) AS faturamento,
    round(count(*) FILTER (WHERE r.status = 'fechado'::text)::numeric / NULLIF(count(*) FILTER (WHERE r.status <> 'aberto'::text), 0)::numeric, 4) AS taxa_conversao,
    round(COALESCE(sum(r.valor) FILTER (WHERE r.status = 'fechado'::text), 0::numeric) / NULLIF(count(*) FILTER (WHERE r.status = 'fechado'::text), 0)::numeric, 2) AS ticket_medio
   FROM requisicoes r
     JOIN pessoas p ON p.id = r.pessoa_id
  GROUP BY r.data, r.pessoa_id, p.nome;

create or replace view public.v_caixa_dia with (security_invoker=on) as
 WITH pag AS (
         SELECT cp.data,
            sum(cp.valor) AS total,
            sum(cp.valor) FILTER (WHERE f.grupo = 'dinheiro'::text) AS dinheiro,
            sum(cp.valor) FILTER (WHERE f.grupo = 'cartao'::text) AS cartao,
            sum(cp.valor) FILTER (WHERE f.grupo = 'pix'::text) AS pix,
            sum(cp.valor) FILTER (WHERE f.grupo = 'outros'::text) AS outros,
            count(*) AS lancamentos
           FROM caixa_pagamentos cp
             JOIN formas_pagamento f ON f.codigo = cp.forma
          GROUP BY cp.data
        ), sai AS (
         SELECT caixa_saidas.data,
            sum(caixa_saidas.valor) AS saidas
           FROM caixa_saidas
          GROUP BY caixa_saidas.data
        )
 SELECT d.data,
    COALESCE(pag.total, 0::numeric) AS total,
    COALESCE(pag.dinheiro, 0::numeric) AS dinheiro,
    COALESCE(pag.cartao, 0::numeric) AS cartao,
    COALESCE(pag.pix, 0::numeric) AS pix,
    COALESCE(pag.outros, 0::numeric) AS outros,
    COALESCE(pag.lancamentos, 0::bigint) AS lancamentos,
    COALESCE(sai.saidas, 0::numeric) AS saidas,
    d.troco_abertura,
    d.troco_fechamento,
    d.troco_abertura + COALESCE(pag.dinheiro, 0::numeric) - COALESCE(sai.saidas, 0::numeric) AS dinheiro_esperado,
    d.fechado_em,
    d.conferencia_abertura,
    d.conferencia_fechamento
   FROM caixa_dia d
     LEFT JOIN pag ON pag.data = d.data
     LEFT JOIN sai ON sai.data = d.data;

create or replace view public.v_a_receber with (security_invoker=on) as
 SELECT r.id, r.numero, r.data, r.valor, r.cliente, r.canal,
    p.nome AS atendente,
    COALESCE(pg.recebido, 0::numeric) AS ja_recebido,
    r.valor - COALESCE(pg.recebido, 0::numeric) AS falta
   FROM requisicoes r
     JOIN pessoas p ON p.id = r.pessoa_id
     LEFT JOIN ( SELECT caixa_pagamentos.requisicao_id,
            sum(caixa_pagamentos.valor) AS recebido
           FROM caixa_pagamentos
          WHERE caixa_pagamentos.requisicao_id IS NOT NULL
          GROUP BY caixa_pagamentos.requisicao_id) pg ON pg.requisicao_id = r.id
  WHERE r.status = 'fechado'::text AND r.aguardando_pagamento AND (r.valor - COALESCE(pg.recebido, 0::numeric)) > 0.009;

create or replace view public.v_aniversariantes with (security_invoker=on) as
 SELECT id, nome, area, nascimento,
    EXTRACT(day FROM nascimento)::integer AS dia,
    EXTRACT(month FROM nascimento)::integer AS mes
   FROM pessoas
  WHERE ativo AND nascimento IS NOT NULL;

create or replace view public.v_ponto with (security_invoker=on) as
 SELECT t.id, t.data, t.pessoa_id, p.nome AS pessoa, p.area,
    t.entrada, t.saida_almoco, t.volta_almoco, t.saida,
    horas_do_ponto(t.*) AS horas,
    t.observacao, t.criado_em
   FROM ponto t
     JOIN pessoas p ON p.id = t.pessoa_id;
