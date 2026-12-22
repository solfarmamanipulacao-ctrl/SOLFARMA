-- SolFarma - estrutura: tabelas, chaves e indices
-- Gerado em 22/12/2026 do projeto tyfspjuiqdcryrqbokkp.
-- Restaure na ordem dos numeros: 01, 02, 03, 04, 05.

create extension if not exists pgcrypto;

create table if not exists public.atividades (
  id uuid not null default gen_random_uuid(),
  codigo text not null,
  nome text not null,
  area text not null,
  unidade text not null default 'un'::text,
  ordem integer not null default 100,
  ativo boolean not null default true
);

create table if not exists public.caixa_dia (
  data date not null,
  troco_abertura numeric(12,2) not null default 0,
  troco_fechamento numeric(12,2) not null default 0,
  conferencia_abertura text,
  conferencia_fechamento text,
  observacao text,
  fechado_em timestamp with time zone,
  fechado_por uuid,
  criado_em timestamp with time zone not null default now(),
  declarado_dinheiro numeric(12,2),
  declarado_cartao numeric(12,2),
  declarado_pix numeric(12,2),
  declarado_outros numeric(12,2),
  declarado_total numeric(12,2),
  origem text not null default 'app'::text,
  declarado_saida numeric(12,2)
);

create table if not exists public.caixa_pagamentos (
  id uuid not null default gen_random_uuid(),
  data date not null,
  requisicao text,
  requisicao_id uuid,
  valor numeric(12,2) not null,
  forma text not null,
  pessoa_id uuid,
  tipo text not null default 'normal'::text,
  observacao text,
  criado_em timestamp with time zone not null default now(),
  origem_planilha boolean not null default false
);

create table if not exists public.caixa_saidas (
  id uuid not null default gen_random_uuid(),
  data date not null,
  valor numeric(12,2) not null,
  categoria text not null default 'Outros'::text,
  descricao text,
  pessoa_id uuid,
  criado_em timestamp with time zone not null default now(),
  origem_planilha boolean not null default false
);

create table if not exists public.config (
  chave text not null,
  valor text not null
);

create table if not exists public.formas_pagamento (
  codigo text not null,
  nome text not null,
  grupo text not null,
  ordem integer not null default 100,
  ativo boolean not null default true
);

create table if not exists public.lancamentos (
  id uuid not null default gen_random_uuid(),
  data date not null,
  pessoa_id uuid not null,
  atividade_id uuid not null,
  quantidade numeric(10,1) not null,
  observacao text,
  criado_em timestamp with time zone not null default now(),
  origem text not null default 'app'::text
);

create table if not exists public.metas (
  id uuid not null default gen_random_uuid(),
  mes date not null,
  pessoa_id uuid,
  unidade_id uuid,
  tipo text not null,
  valor numeric(12,2) not null,
  criado_em timestamp with time zone not null default now()
);

create table if not exists public.mudancas (
  id uuid not null default gen_random_uuid(),
  pedido_em date not null default CURRENT_DATE,
  area text not null,
  titulo text not null,
  detalhe text,
  situacao text not null default 'pedido'::text,
  entregue_em date,
  nota text,
  ordem integer not null default 100,
  criado_em timestamp with time zone not null default now()
);

create table if not exists public.pessoas (
  id uuid not null default gen_random_uuid(),
  nome text not null,
  area text not null,
  funcao text,
  ativo boolean not null default true,
  ordem integer not null default 100,
  criado_em timestamp with time zone not null default now(),
  unidade_id uuid,
  nascimento date,
  admissao date
);

create table if not exists public.pessoas_dados (
  pessoa_id uuid not null,
  cpf text,
  rg text,
  nascimento date,
  admissao date,
  telefone text,
  email text,
  endereco text,
  numero text,
  complemento text,
  bairro text,
  cidade text,
  uf text,
  cep text,
  emergencia_nome text,
  emergencia_telefone text,
  observacao text,
  atualizado_em timestamp with time zone not null default now()
);

create table if not exists public.pessoas_unidades (
  pessoa_id uuid not null,
  unidade_id uuid not null
);

create table if not exists public.ponto (
  id uuid not null default gen_random_uuid(),
  pessoa_id uuid not null,
  data date not null,
  entrada time without time zone,
  saida_almoco time without time zone,
  volta_almoco time without time zone,
  saida time without time zone,
  observacao text,
  criado_em timestamp with time zone not null default now(),
  atualizado_em timestamp with time zone not null default now()
);

create table if not exists public.requisicoes (
  id uuid not null default gen_random_uuid(),
  numero text not null,
  data date not null,
  pessoa_id uuid not null,
  canal text not null default 'presencial'::text,
  valor numeric(12,2) not null,
  status text not null default 'aberto'::text,
  cliente text,
  motivo_perda text,
  fechado_em date,
  observacao text,
  criado_em timestamp with time zone not null default now(),
  atualizado_em timestamp with time zone not null default now(),
  aguardando_pagamento boolean not null default false,
  tipo text not null default 'manipulado'::text
);

create table if not exists public.sugestoes (
  id uuid not null default gen_random_uuid(),
  texto text not null,
  autor text,
  area text,
  situacao text not null default 'nova'::text,
  resposta text,
  criado_em timestamp with time zone not null default now(),
  respondido_em timestamp with time zone
);

create table if not exists public.unidades (
  id uuid not null default gen_random_uuid(),
  slug text not null,
  nome text not null,
  tipo text not null,
  dominio text,
  ordem integer not null default 100,
  ativo boolean not null default true,
  criado_em timestamp with time zone not null default now()
);

-- Chaves e restricoes

alter table public.atividades add constraint atividades_pkey PRIMARY KEY (id);
alter table public.atividades add constraint atividades_codigo_key UNIQUE (codigo);
alter table public.atividades add constraint atividades_area_check CHECK ((area = ANY (ARRAY['Cápsulas'::text, 'Pesagem'::text, 'Dermato'::text, 'Apoio'::text])));
alter table public.atividades add constraint atividades_unidade_check CHECK ((unidade = ANY (ARRAY['un'::text, 'min'::text])));

alter table public.caixa_dia add constraint caixa_dia_pkey PRIMARY KEY (data);

alter table public.caixa_pagamentos add constraint caixa_pagamentos_pkey PRIMARY KEY (id);
alter table public.caixa_pagamentos add constraint caixa_pagamentos_tipo_check CHECK ((tipo = ANY (ARRAY['normal'::text, 'sinal'::text, 'restante'::text, 'funcionario'::text])));
alter table public.caixa_pagamentos add constraint caixa_pagamentos_valor_check CHECK ((valor > (0)::numeric));

alter table public.caixa_saidas add constraint caixa_saidas_pkey PRIMARY KEY (id);
alter table public.caixa_saidas add constraint caixa_saidas_valor_check CHECK ((valor > (0)::numeric));

alter table public.config add constraint config_pkey PRIMARY KEY (chave);

alter table public.formas_pagamento add constraint formas_pagamento_pkey PRIMARY KEY (codigo);
alter table public.formas_pagamento add constraint formas_pagamento_grupo_check CHECK ((grupo = ANY (ARRAY['dinheiro'::text, 'cartao'::text, 'pix'::text, 'outros'::text])));

alter table public.lancamentos add constraint lancamentos_pkey PRIMARY KEY (id);
alter table public.lancamentos add constraint lancamentos_quantidade_check CHECK ((quantidade >= (0)::numeric));

alter table public.metas add constraint metas_pkey PRIMARY KEY (id);
alter table public.metas add constraint metas_tipo_check CHECK ((tipo = ANY (ARRAY['faturamento'::text, 'fechados'::text, 'conversao'::text, 'producao'::text, 'dias_uteis'::text])));

alter table public.mudancas add constraint mudancas_pkey PRIMARY KEY (id);
alter table public.mudancas add constraint mudancas_area_check CHECK ((area = ANY (ARRAY['laboratorio'::text, 'recepcao'::text, 'caixa'::text, 'adm'::text, 'sistema'::text])));
alter table public.mudancas add constraint mudancas_situacao_check CHECK ((situacao = ANY (ARRAY['pedido'::text, 'fazendo'::text, 'pronto'::text, 'fora'::text])));

alter table public.pessoas add constraint pessoas_pkey PRIMARY KEY (id);
alter table public.pessoas add constraint pessoas_nome_key UNIQUE (nome);
alter table public.pessoas add constraint pessoas_area_check CHECK ((area = ANY (ARRAY['Cápsulas'::text, 'Pesagem'::text, 'Dermato'::text, 'Recepção'::text])));

alter table public.pessoas_dados add constraint pessoas_dados_pkey PRIMARY KEY (pessoa_id);

alter table public.pessoas_unidades add constraint pessoas_unidades_pkey PRIMARY KEY (pessoa_id, unidade_id);

alter table public.ponto add constraint ponto_pkey PRIMARY KEY (id);

alter table public.requisicoes add constraint requisicoes_pkey PRIMARY KEY (id);
alter table public.requisicoes add constraint requisicoes_canal_check CHECK ((canal = ANY (ARRAY['presencial'::text, 'whatsapp'::text, 'telefone'::text, 'outro'::text])));
alter table public.requisicoes add constraint requisicoes_status_check CHECK ((status = ANY (ARRAY['aberto'::text, 'fechado'::text, 'perdido'::text])));
alter table public.requisicoes add constraint requisicoes_tipo_check CHECK ((tipo = ANY (ARRAY['manipulado'::text, 'pronta_entrega'::text])));
alter table public.requisicoes add constraint requisicoes_valor_check CHECK ((valor >= (0)::numeric));

alter table public.sugestoes add constraint sugestoes_pkey PRIMARY KEY (id);
alter table public.sugestoes add constraint sugestoes_situacao_check CHECK ((situacao = ANY (ARRAY['nova'::text, 'lida'::text, 'vai_fazer'::text, 'feita'::text, 'nao_vamos'::text])));
alter table public.sugestoes add constraint sugestoes_texto_check CHECK (((length(TRIM(BOTH FROM texto)) >= 3) AND (length(TRIM(BOTH FROM texto)) <= 4000)));

alter table public.unidades add constraint unidades_pkey PRIMARY KEY (id);
alter table public.unidades add constraint unidades_dominio_key UNIQUE (dominio);
alter table public.unidades add constraint unidades_slug_key UNIQUE (slug);
alter table public.unidades add constraint unidades_tipo_check CHECK ((tipo = ANY (ARRAY['laboratorio'::text, 'recepcao'::text, 'caixa'::text, 'adm'::text])));

-- Indices

CREATE INDEX caixa_pagamentos_data_idx ON public.caixa_pagamentos USING btree (data);
CREATE INDEX caixa_pagamentos_planilha_idx ON public.caixa_pagamentos USING btree (origem_planilha);
CREATE INDEX caixa_saidas_data_idx ON public.caixa_saidas USING btree (data);
CREATE INDEX idx_lanc_data ON public.lancamentos USING btree (data DESC);
CREATE INDEX idx_lanc_pessoa ON public.lancamentos USING btree (pessoa_id, data DESC);
CREATE UNIQUE INDEX idx_lanc_unico ON public.lancamentos USING btree (data, pessoa_id, atividade_id);
CREATE UNIQUE INDEX metas_unica_idx ON public.metas USING btree (mes, tipo, COALESCE(pessoa_id, '00000000-0000-0000-0000-000000000000'::uuid), COALESCE(unidade_id, '00000000-0000-0000-0000-000000000000'::uuid));
CREATE INDEX ponto_data_idx ON public.ponto USING btree (data DESC);
CREATE UNIQUE INDEX ponto_pessoa_dia ON public.ponto USING btree (pessoa_id, data);
CREATE INDEX requisicoes_aguardando_idx ON public.requisicoes USING btree (aguardando_pagamento) WHERE aguardando_pagamento;
CREATE INDEX requisicoes_data_idx ON public.requisicoes USING btree (data);
CREATE UNIQUE INDEX requisicoes_numero_manipulado_key ON public.requisicoes USING btree (numero) WHERE (tipo = 'manipulado'::text);
CREATE INDEX requisicoes_pessoa_idx ON public.requisicoes USING btree (pessoa_id, data);
CREATE INDEX requisicoes_tipo_idx ON public.requisicoes USING btree (tipo, data DESC);

-- Chaves estrangeiras: por ultimo, depois que todas as chaves primarias existem.
-- (No arquivo original vinham antes, e o Postgres recusava na linha 208.)
alter table public.caixa_dia add constraint caixa_dia_fechado_por_fkey FOREIGN KEY (fechado_por) REFERENCES pessoas(id);
alter table public.caixa_pagamentos add constraint caixa_pagamentos_forma_fkey FOREIGN KEY (forma) REFERENCES formas_pagamento(codigo);
alter table public.caixa_pagamentos add constraint caixa_pagamentos_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id);
alter table public.caixa_pagamentos add constraint caixa_pagamentos_requisicao_id_fkey FOREIGN KEY (requisicao_id) REFERENCES requisicoes(id);
alter table public.caixa_saidas add constraint caixa_saidas_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id);
alter table public.lancamentos add constraint lancamentos_atividade_id_fkey FOREIGN KEY (atividade_id) REFERENCES atividades(id) ON DELETE RESTRICT;
alter table public.lancamentos add constraint lancamentos_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id) ON DELETE RESTRICT;
alter table public.metas add constraint metas_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id);
alter table public.metas add constraint metas_unidade_id_fkey FOREIGN KEY (unidade_id) REFERENCES unidades(id);
alter table public.pessoas add constraint pessoas_unidade_id_fkey FOREIGN KEY (unidade_id) REFERENCES unidades(id);
alter table public.pessoas_dados add constraint pessoas_dados_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id) ON DELETE CASCADE;
alter table public.pessoas_unidades add constraint pessoas_unidades_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id) ON DELETE CASCADE;
alter table public.pessoas_unidades add constraint pessoas_unidades_unidade_id_fkey FOREIGN KEY (unidade_id) REFERENCES unidades(id) ON DELETE CASCADE;
alter table public.ponto add constraint ponto_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id) ON DELETE CASCADE;
alter table public.requisicoes add constraint requisicoes_pessoa_id_fkey FOREIGN KEY (pessoa_id) REFERENCES pessoas(id);
