-- SolFarma - as 21 funcoes do banco
-- Aqui mora a seguranca real do sistema: a exclusao so acontece por estas
-- funcoes, que conferem o PIN antes. Nenhuma tabela tem policy de DELETE.

CREATE OR REPLACE FUNCTION public.validar_pin(p_pin text, p_nivel text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_admin text;
  v_oper  text;
  v_lab   text;
  v_ok    boolean;
begin
  select valor into v_admin from config where chave = 'pin_admin';
  select valor into v_oper  from config where chave = 'pin_operacao';
  select valor into v_lab   from config where chave = 'pin_laboratorio';

  if p_nivel = 'operacao' then
    v_ok := (p_pin = v_oper or p_pin = v_admin);
  elsif p_nivel = 'laboratorio' then
    -- Enquanto nao existir PIN de laboratorio gravado, so a administracao
    -- entra. E proposital: melhor a gestao abrir a tela do que a tela ficar
    -- aberta para qualquer um enquanto o numero nao foi definido.
    v_ok := (v_lab is not null and p_pin = v_lab) or (p_pin = v_admin);
  else
    v_ok := (p_pin = v_admin);
  end if;

  -- Atraso no erro freia quem fica chutando quatro digitos.
  if not coalesce(v_ok, false) then
    perform pg_sleep(0.4);
  end if;
  return coalesce(v_ok, false);
end;
$function$;

CREATE OR REPLACE FUNCTION public.validar_pin(p_pin text)
 RETURNS boolean
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select public.validar_pin(p_pin, 'admin'::text);
$function$;

CREATE OR REPLACE FUNCTION public.unidade_da_area(p_area text)
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  select u.id from unidades u
  where u.slug = case lower(btrim(coalesce(p_area,'')))
    when 'recepção'     then 'recepcao'
    when 'recepcao'     then 'recepcao'
    when 'atendimento'  then 'recepcao'
    when 'cápsulas'     then 'capsulas'
    when 'capsulas'     then 'capsulas'
    when 'encapsulação' then 'capsulas'
    when 'pesagem'      then 'pesagem'
    when 'dermato'      then 'dermato'
    when 'dermatológico' then 'dermato'
    when 'comprimidos'  then 'comprimidos'
    when 'caixa'        then 'caixa'
    when 'administração' then 'adm'
    when 'administracao' then 'adm'
    when 'adm'          then 'adm'
    else null
  end
  limit 1;
$function$;

CREATE OR REPLACE FUNCTION public.caixa_dia_aberto(p_data date)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  select not exists (
    select 1 from public.caixa_dia d
     where d.data = p_data and d.fechado_em is not null
  );
$function$;

CREATE OR REPLACE FUNCTION public.horas_do_ponto(p ponto)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select case
    when p.entrada is null or p.saida is null then null
    else round(
      (extract(epoch from (p.saida - p.entrada))
        - coalesce(extract(epoch from (p.volta_almoco - p.saida_almoco)), 0)
      ) / 3600.0, 2)
  end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_trocar_pin(p_pin_atual text, p_pin_novo text, p_qual text DEFAULT 'admin'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_chave text;
begin
  if not public.validar_pin(p_pin_atual, 'admin'::text) then
    return jsonb_build_object('ok', false, 'erro', 'PIN de administração incorreto');
  end if;
  if p_pin_novo !~ '^[0-9]{4,8}$' then
    return jsonb_build_object('ok', false, 'erro', 'O PIN novo precisa ter de 4 a 8 dígitos');
  end if;

  v_chave := case p_qual
               when 'operacao'    then 'pin_operacao'
               when 'laboratorio' then 'pin_laboratorio'
               else 'pin_admin'
             end;

  if v_chave = 'pin_admin' then
    -- O de administracao nao pode repetir nenhum PIN de equipe.
    if exists (select 1 from config
                where chave in ('pin_operacao', 'pin_laboratorio')
                  and valor = p_pin_novo) then
      return jsonb_build_object('ok', false,
        'erro', 'Esse número já é um PIN da equipe. A administração precisa de outro.');
    end if;
  else
    -- Um PIN de equipe nao pode ser o da administracao.
    if p_pin_novo = (select valor from config where chave = 'pin_admin') then
      return jsonb_build_object('ok', false,
        'erro', 'Esse número é o PIN da administração. Escolha outro.');
    end if;
  end if;

  insert into config (chave, valor) values (v_chave, p_pin_novo)
  on conflict (chave) do update set valor = excluded.valor;

  return jsonb_build_object('ok', true, 'qual', v_chave);
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_trocar_pin(p_pin_atual text, p_pin_novo text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.validar_pin(p_pin_atual) then raise exception 'PIN invalido'; end if;
  if length(p_pin_novo) < 4 then raise exception 'PIN novo precisa de ao menos 4 digitos'; end if;
  update config set valor=p_pin_novo where chave='pin_admin';
  return true;
end $function$;

CREATE OR REPLACE FUNCTION public.admin_excluir(p_pin text, p_tabela text, p_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.validar_pin(p_pin) then raise exception 'PIN invalido'; end if;
  case p_tabela
    when 'requisicoes'      then delete from public.requisicoes      where id = p_id;
    when 'caixa_pagamentos' then delete from public.caixa_pagamentos where id = p_id;
    when 'caixa_saidas'     then delete from public.caixa_saidas     where id = p_id;
    when 'metas'            then delete from public.metas            where id = p_id;
    else raise exception 'Tabela nao permitida: %', p_tabela;
  end case;
  return true;
end $function$;

CREATE OR REPLACE FUNCTION public.excluir_lancamento(p_id uuid, p_pin text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.validar_pin(p_pin) then
    raise exception 'PIN invalido';
  end if;
  delete from public.lancamentos where id = p_id;
  return true;
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_excluir_pessoa(p_pin text, p_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_nome text;
  v_lanc int;
  v_req  int;
  v_pag  int;
  v_sai  int;
  v_meta int;
begin
  if not public.validar_pin(p_pin, 'admin'::text) then
    return jsonb_build_object('ok', false, 'erro', 'PIN de administração incorreto');
  end if;

  select nome into v_nome from pessoas where id = p_id;
  if v_nome is null then
    return jsonb_build_object('ok', false, 'erro', 'Ficha não encontrada');
  end if;

  select count(*) into v_lanc from lancamentos      where pessoa_id = p_id;
  select count(*) into v_req  from requisicoes      where pessoa_id = p_id;
  select count(*) into v_pag  from caixa_pagamentos where pessoa_id = p_id;
  select count(*) into v_sai  from caixa_saidas     where pessoa_id = p_id;
  select count(*) into v_meta from metas            where pessoa_id = p_id;

  if v_lanc + v_req + v_pag + v_sai + v_meta > 0 then
    return jsonb_build_object(
      'ok', false,
      'erro', format('%s tem histórico: %s lançamentos, %s orçamentos, %s pagamentos. '
                  || 'Apagar levaria tudo junto. Use Juntar, se for a mesma pessoa de '
                  || 'outra ficha, ou deixe Inativo para tirar do aplicativo sem perder nada.',
                  v_nome, v_lanc, v_req, v_pag),
      'lancamentos', v_lanc, 'orcamentos', v_req, 'pagamentos', v_pag);
  end if;

  delete from pessoas_unidades where pessoa_id = p_id;
  delete from pessoas where id = p_id;
  return jsonb_build_object('ok', true, 'nome', v_nome);
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_juntar_pessoas(p_pin text, p_de uuid, p_para uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_nome_de text;
  v_nome_para text;
  v_lanc int := 0;
  v_req int := 0;
  v_pag int := 0;
begin
  if not public.validar_pin(p_pin) then
    return jsonb_build_object('ok', false, 'erro', 'PIN incorreto');
  end if;
  if p_de = p_para then
    return jsonb_build_object('ok', false, 'erro', 'As duas fichas são a mesma');
  end if;

  select nome into v_nome_de   from pessoas where id = p_de;
  select nome into v_nome_para from pessoas where id = p_para;
  if v_nome_de is null or v_nome_para is null then
    return jsonb_build_object('ok', false, 'erro', 'Ficha não encontrada');
  end if;

  -- Lançamento de produção tem índice único por (data, pessoa, atividade).
  -- Se as duas fichas lançaram o MESMO trabalho no MESMO dia, mover daria
  -- conflito: nesse caso somamos na ficha que fica e removemos a de origem.
  update lancamentos d
     set quantidade = d.quantidade + o.quantidade
    from lancamentos o
   where o.pessoa_id = p_de
     and d.pessoa_id = p_para
     and d.data = o.data
     and d.atividade_id = o.atividade_id;

  delete from lancamentos o
   where o.pessoa_id = p_de
     and exists (select 1 from lancamentos d
                  where d.pessoa_id = p_para
                    and d.data = o.data
                    and d.atividade_id = o.atividade_id);

  update lancamentos set pessoa_id = p_para where pessoa_id = p_de;
  get diagnostics v_lanc = row_count;

  update requisicoes set pessoa_id = p_para where pessoa_id = p_de;
  get diagnostics v_req = row_count;

  update caixa_pagamentos set pessoa_id = p_para where pessoa_id = p_de;
  get diagnostics v_pag = row_count;

  update caixa_saidas set pessoa_id = p_para where pessoa_id = p_de;
  update metas        set pessoa_id = p_para where pessoa_id = p_de;

  -- Vínculo de unidade: leva só o que a ficha que fica ainda não tem.
  insert into pessoas_unidades (pessoa_id, unidade_id)
  select p_para, pu.unidade_id from pessoas_unidades pu
   where pu.pessoa_id = p_de
     and not exists (select 1 from pessoas_unidades x
                      where x.pessoa_id = p_para and x.unidade_id = pu.unidade_id);
  delete from pessoas_unidades where pessoa_id = p_de;

  delete from pessoas where id = p_de;

  return jsonb_build_object(
    'ok', true,
    'de', v_nome_de, 'para', v_nome_para,
    'lancamentos', v_lanc, 'orcamentos', v_req, 'pagamentos', v_pag);
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_salvar_pessoa(p_pin text, p_id uuid, p_nome text, p_area text, p_funcao text, p_ativo boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_id  uuid;
  v_uni uuid;
begin
  if not public.validar_pin(p_pin) then raise exception 'PIN invalido'; end if;

  if p_id is null then
    insert into pessoas(nome, area, funcao, ativo)
    values (p_nome, p_area, nullif(p_funcao,''), coalesce(p_ativo,true))
    returning id into v_id;
  else
    update pessoas
       set nome=p_nome, area=p_area, funcao=nullif(p_funcao,''), ativo=coalesce(p_ativo,true)
     where id=p_id
    returning id into v_id;
  end if;

  if v_id is null then
    raise exception 'Pessoa nao encontrada';
  end if;

  v_uni := public.unidade_da_area(p_area);

  if v_uni is not null then
    -- remove vinculos de outras unidades e garante o da area atual
    delete from pessoas_unidades where pessoa_id = v_id and unidade_id <> v_uni;
    insert into pessoas_unidades(pessoa_id, unidade_id)
    values (v_id, v_uni)
    on conflict do nothing;
  end if;

  return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.admin_salvar_atividade(p_pin text, p_id uuid, p_codigo text, p_nome text, p_area text, p_unidade text, p_ativo boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v uuid;
begin
  if not public.validar_pin(p_pin) then raise exception 'PIN invalido'; end if;
  if p_id is null then
    insert into atividades(codigo,nome,area,unidade,ativo)
    values (upper(p_codigo),p_nome,p_area,coalesce(p_unidade,'un'),coalesce(p_ativo,true))
    returning id into v;
  else
    update atividades set codigo=upper(p_codigo), nome=p_nome, area=p_area,
      unidade=coalesce(p_unidade,'un'), ativo=coalesce(p_ativo,true)
    where id=p_id returning id into v;
  end if;
  return v;
end $function$;

CREATE OR REPLACE FUNCTION public.admin_salvar_meta(p_pin text, p_mes date, p_tipo text, p_valor numeric, p_pessoa_id uuid DEFAULT NULL::uuid, p_unidade_id uuid DEFAULT NULL::uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_id uuid;
begin
  if not public.validar_pin(p_pin) then raise exception 'PIN invalido'; end if;
  select id into v_id from public.metas
   where mes = date_trunc('month', p_mes)::date and tipo = p_tipo
     and pessoa_id is not distinct from p_pessoa_id
     and unidade_id is not distinct from p_unidade_id;
  if v_id is null then
    insert into public.metas (mes, tipo, valor, pessoa_id, unidade_id)
    values (date_trunc('month', p_mes)::date, p_tipo, p_valor, p_pessoa_id, p_unidade_id)
    returning id into v_id;
  else
    update public.metas set valor = p_valor where id = v_id;
  end if;
  return v_id;
end $function$;

CREATE OR REPLACE FUNCTION public.admin_ler_dados(p_pin text)
 RETURNS SETOF pessoas_dados
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.validar_pin(p_pin, 'admin'::text) then
    raise exception 'PIN de administração incorreto';
  end if;
  return query select * from pessoas_dados;
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_salvar_dados(p_pin text, p_pessoa_id uuid, p_dados jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_nasc date; v_adm date;
begin
  if not public.validar_pin(p_pin, 'admin'::text) then
    return jsonb_build_object('ok', false, 'erro', 'PIN de administração incorreto');
  end if;
  if not exists (select 1 from pessoas where id = p_pessoa_id) then
    return jsonb_build_object('ok', false, 'erro', 'Pessoa não encontrada');
  end if;

  v_nasc := nullif(p_dados->>'nascimento','')::date;
  v_adm  := nullif(p_dados->>'admissao','')::date;

  insert into pessoas_dados (
    pessoa_id, cpf, rg, nascimento, admissao, telefone, email,
    endereco, numero, complemento, bairro, cidade, uf, cep,
    emergencia_nome, emergencia_telefone, observacao, atualizado_em)
  values (
    p_pessoa_id,
    nullif(trim(p_dados->>'cpf'),''), nullif(trim(p_dados->>'rg'),''),
    v_nasc, v_adm,
    nullif(trim(p_dados->>'telefone'),''), nullif(trim(p_dados->>'email'),''),
    nullif(trim(p_dados->>'endereco'),''), nullif(trim(p_dados->>'numero'),''),
    nullif(trim(p_dados->>'complemento'),''), nullif(trim(p_dados->>'bairro'),''),
    nullif(trim(p_dados->>'cidade'),''), nullif(upper(trim(p_dados->>'uf')),''),
    nullif(trim(p_dados->>'cep'),''),
    nullif(trim(p_dados->>'emergencia_nome'),''),
    nullif(trim(p_dados->>'emergencia_telefone'),''),
    nullif(trim(p_dados->>'observacao'),''), now())
  on conflict (pessoa_id) do update set
    cpf = excluded.cpf, rg = excluded.rg,
    nascimento = excluded.nascimento, admissao = excluded.admissao,
    telefone = excluded.telefone, email = excluded.email,
    endereco = excluded.endereco, numero = excluded.numero,
    complemento = excluded.complemento, bairro = excluded.bairro,
    cidade = excluded.cidade, uf = excluded.uf, cep = excluded.cep,
    emergencia_nome = excluded.emergencia_nome,
    emergencia_telefone = excluded.emergencia_telefone,
    observacao = excluded.observacao, atualizado_em = now();

  -- A agenda de aniversários lê de `pessoas`; mantém as duas em dia.
  update pessoas set nascimento = v_nasc, admissao = v_adm where id = p_pessoa_id;

  return jsonb_build_object('ok', true);
end;
$function$;

CREATE OR REPLACE FUNCTION public.admin_reabrir_caixa(p_pin text, p_data date)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.validar_pin(p_pin) then raise exception 'PIN invalido'; end if;
  update public.caixa_dia set fechado_em = null, fechado_por = null where data = p_data;
  return true;
end $function$;

CREATE OR REPLACE FUNCTION public.admin_importar_caixa(p_pin text, p_payload jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_datas date[];
  v_pag int := 0;
  v_sai int := 0;
  v_dia int := 0;
begin
  if not public.validar_pin(p_pin) then
    raise exception 'PIN invalido';
  end if;

  select array_agg(distinct (x->>'data')::date)
    into v_datas
    from jsonb_array_elements(coalesce(p_payload->'pagamentos', '[]'::jsonb)) x;

  if v_datas is null or array_length(v_datas, 1) is null then
    raise exception 'Nenhuma venda encontrada no arquivo';
  end if;

  delete from public.caixa_pagamentos where origem_planilha and data = any(v_datas);
  delete from public.caixa_saidas     where origem_planilha and data = any(v_datas);
  delete from public.caixa_dia        where origem = 'planilha' and data = any(v_datas);

  insert into public.caixa_pagamentos
    (data, requisicao, valor, forma, pessoa_id, tipo, observacao, origem_planilha)
  select (x->>'data')::date,
         nullif(x->>'requisicao', ''),
         (x->>'valor')::numeric,
         coalesce(f.codigo, 'OUTROS'),
         p.id,
         coalesce(nullif(x->>'tipo', ''), 'normal'),
         nullif(x->>'observacao', ''),
         true
    from jsonb_array_elements(p_payload->'pagamentos') x
    left join public.formas_pagamento f on f.codigo = upper(trim(x->>'forma'))
    left join public.pessoas p          on p.nome   = x->>'pessoa';
  get diagnostics v_pag = row_count;

  insert into public.caixa_saidas (data, valor, categoria, descricao, origem_planilha)
  select (x->>'data')::date,
         (x->>'valor')::numeric,
         coalesce(nullif(x->>'categoria', ''), 'Outros'),
         nullif(x->>'descricao', ''),
         true
    from jsonb_array_elements(coalesce(p_payload->'saidas', '[]'::jsonb)) x;
  get diagnostics v_sai = row_count;

  insert into public.caixa_dia
    (data, troco_abertura, troco_fechamento, conferencia_abertura, conferencia_fechamento,
     declarado_dinheiro, declarado_cartao, declarado_pix, declarado_outros,
     declarado_saida, declarado_total, origem, fechado_em)
  select (x->>'data')::date,
         coalesce((x->>'troco_abertura')::numeric, 0),
         coalesce((x->>'troco_fechamento')::numeric, 0),
         nullif(x->>'conferencia_abertura', ''),
         nullif(x->>'conferencia_fechamento', ''),
         (x->>'declarado_dinheiro')::numeric,
         (x->>'declarado_cartao')::numeric,
         (x->>'declarado_pix')::numeric,
         (x->>'declarado_outros')::numeric,
         (x->>'declarado_saida')::numeric,
         (x->>'declarado_total')::numeric,
         'planilha',
         now()
    from jsonb_array_elements(coalesce(p_payload->'dias', '[]'::jsonb)) x;
  get diagnostics v_dia = row_count;

  return jsonb_build_object(
    'pagamentos', v_pag,
    'saidas', v_sai,
    'dias', v_dia,
    'de', (select min(d) from unnest(v_datas) d),
    'ate', (select max(d) from unnest(v_datas) d)
  );
end $function$;

CREATE OR REPLACE FUNCTION public.enviar_sugestao(p_texto text, p_autor text DEFAULT NULL::text, p_area text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare v_id uuid;
begin
  if length(trim(coalesce(p_texto,''))) < 3 then
    return jsonb_build_object('ok', false, 'erro', 'Escreva a sugestão antes de enviar');
  end if;
  insert into sugestoes (texto, autor, area)
  values (trim(p_texto), nullif(trim(coalesce(p_autor,'')), ''), nullif(trim(coalesce(p_area,'')), ''))
  returning id into v_id;
  return jsonb_build_object('ok', true, 'id', v_id);
end;
$function$;

CREATE OR REPLACE FUNCTION public.listar_sugestoes(p_pin text)
 RETURNS SETOF sugestoes
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.validar_pin(p_pin, 'admin'::text) then
    raise exception 'PIN de administração incorreto';
  end if;
  return query select * from sugestoes order by
    case situacao when 'nova' then 0 when 'lida' then 1 when 'vai_fazer' then 2
                  when 'feita' then 3 else 4 end,
    criado_em desc;
end;
$function$;

CREATE OR REPLACE FUNCTION public.responder_sugestao(p_pin text, p_id uuid, p_situacao text, p_resposta text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.validar_pin(p_pin, 'admin'::text) then
    return jsonb_build_object('ok', false, 'erro', 'PIN de administração incorreto');
  end if;
  update sugestoes
     set situacao = coalesce(p_situacao, situacao),
         resposta = nullif(trim(coalesce(p_resposta,'')), ''),
         respondido_em = now()
   where id = p_id;
  return jsonb_build_object('ok', true);
end;
$function$;
