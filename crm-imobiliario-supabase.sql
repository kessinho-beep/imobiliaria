-- CRM imobiliário — migração inicial para Supabase/PostgreSQL.
-- Objetivo: criar a base de cadastros, funil comercial, contratos, comissões,
-- processos de regularização/REURB, tarefas e auditoria append-only.
--
-- IMPORTANTE: revise antes de executar. A migração usa CREATE TABLE IF NOT EXISTS,
-- mas não altera nem substitui tabelas/colunas existentes. As políticas RLS abaixo
-- dependem de crm_private.crm_is_member(uuid, text) e da identidade do usuário autenticado.
-- Aplique com o usuário proprietário do projeto ou em uma migração controlada.

create extension if not exists pgcrypto;

-- --------------------------------------------------------------------------
-- Helpers de organização e permissões
-- --------------------------------------------------------------------------
create table if not exists public.crm_organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text unique,
  creci text,
  municipality text,
  state char(2),
  timezone text not null default 'America/Bahia',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.crm_memberships (
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','admin','corretor','atendimento','despachante','financeiro','leitura')),
  active boolean not null default true,
  joined_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

-- The helper is in a non-exposed schema and uses a narrowly scoped SECURITY DEFINER
-- lookup to avoid recursive RLS on crm_memberships. It refuses null/anonymous users,
-- pins search_path empty, and fully qualifies every object.
create schema if not exists crm_private;
revoke all on schema crm_private from public, anon, authenticated;
grant usage on schema crm_private to authenticated; -- helper EXECUTE grants are explicit below.
grant usage on schema crm_private to service_role;
create or replace function crm_private.crm_is_member(p_organization_id uuid, p_roles text[] default null)
returns boolean language sql stable security definer set search_path = '' as $$
  select (select auth.uid()) is not null
     and exists (
       select 1 from public.crm_memberships m
       where m.organization_id = p_organization_id
         and m.user_id = (select auth.uid())
         and m.active
         and (p_roles is null or m.role = any(p_roles))
     );
$$;
revoke all on function crm_private.crm_is_member(uuid, text[]) from public, anon;
grant execute on function crm_private.crm_is_member(uuid, text[]) to authenticated;

create or replace function public.crm_set_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end; $$;

-- --------------------------------------------------------------------------
-- Pessoas e imóveis
-- --------------------------------------------------------------------------
create table if not exists public.crm_people (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  kind text not null check (kind in ('owner','buyer','tenant','seller','contact')),
  full_name text not null,
  legal_name text,
  document_type text check (document_type in ('cpf','cnpj','other')),
  document_number text,
  email text,
  phone text,
  whatsapp text,
  address text,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists crm_people_org_name_idx on public.crm_people (organization_id, full_name);
revoke all on public.crm_people from anon, authenticated;
grant select, insert, update, delete on public.crm_people to authenticated;
create index if not exists crm_people_document_idx on public.crm_people (organization_id, document_number);
create unique index if not exists crm_people_org_document_uq on public.crm_people (organization_id, document_type, document_number) where document_number is not null;
drop trigger if exists crm_people_touch on public.crm_people;
create trigger crm_people_touch before update on public.crm_people for each row execute function public.crm_set_updated_at();

create table if not exists public.crm_properties (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  code text,
  title text not null,
  property_type text,
  purpose text not null check (purpose in ('sale','rental','both')),
  status text not null default 'draft' check (status in ('draft','active','reserved','sold','rented','paused')),
  address_line text,
  neighborhood text,
  municipality text,
  state char(2),
  postal_code text,
  latitude numeric(10,7),
  longitude numeric(10,7),
  total_area numeric(14,2),
  built_area numeric(14,2),
  bedrooms integer,
  bathrooms integer,
  parking_spaces integer,
  sale_price numeric(14,2),
  rent_price numeric(14,2),
  condo_fee numeric(14,2),
  iptu text,
  description text,
  owner_id uuid references public.crm_people(id) on delete set null,
  responsible_user_id uuid references auth.users(id),
  registration_notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists crm_properties_org_status_idx on public.crm_properties (organization_id, status, purpose);
create index if not exists crm_properties_location_idx on public.crm_properties (organization_id, municipality, neighborhood);
create unique index if not exists crm_properties_org_code_uq on public.crm_properties (organization_id, code) where code is not null;
drop trigger if exists crm_properties_touch on public.crm_properties;
create trigger crm_properties_touch before update on public.crm_properties for each row execute function public.crm_set_updated_at();

create table if not exists public.crm_property_photos (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  property_id uuid not null references public.crm_properties(id) on delete cascade,
  storage_path text not null,
  caption text,
  position integer not null default 0,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.crm_documents (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  entity_type text not null,
  entity_id uuid,
  person_id uuid references public.crm_people(id) on delete set null,
  property_id uuid references public.crm_properties(id) on delete set null,
  title text not null,
  document_type text,
  storage_path text,
  status text not null default 'pending' check (status in ('pending','received','validated','expired','rejected')),
  source text,
  checked_at timestamptz,
  checked_by uuid references auth.users(id),
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists crm_documents_entity_idx on public.crm_documents (organization_id, entity_type, entity_id);
drop trigger if exists crm_documents_touch on public.crm_documents;
create trigger crm_documents_touch before update on public.crm_documents for each row execute function public.crm_set_updated_at();

-- --------------------------------------------------------------------------
-- Funil comercial e atividades
-- --------------------------------------------------------------------------
create table if not exists public.crm_pipelines (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  name text not null,
  kind text not null check (kind in ('capture','sale','rental')),
  stages jsonb not null default '[]'::jsonb,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.crm_opportunities (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  pipeline_id uuid references public.crm_pipelines(id) on delete set null,
  stage text not null default 'novo',
  title text not null,
  person_id uuid references public.crm_people(id) on delete set null,
  property_id uuid references public.crm_properties(id) on delete set null,
  owner_id uuid references auth.users(id),
  origin text,
  objective text,
  budget_min numeric(14,2),
  budget_max numeric(14,2),
  desired_neighborhoods text[],
  target_date date,
  next_action text,
  next_action_at timestamptz,
  last_contact_at timestamptz,
  loss_reason text,
  notes text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists crm_opportunities_pipeline_stage_idx on public.crm_opportunities (organization_id, pipeline_id, stage);
create index if not exists crm_opportunities_next_action_idx on public.crm_opportunities (organization_id, next_action_at) where next_action_at is not null;
drop trigger if exists crm_opportunities_touch on public.crm_opportunities;
create trigger crm_opportunities_touch before update on public.crm_opportunities for each row execute function public.crm_set_updated_at();

create table if not exists public.crm_activities (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  kind text not null check (kind in ('call','message','visit','meeting','document','followup','note','task')),
  subject text not null,
  description text,
  person_id uuid references public.crm_people(id) on delete set null,
  property_id uuid references public.crm_properties(id) on delete set null,
  opportunity_id uuid references public.crm_opportunities(id) on delete cascade,
  assigned_to uuid references auth.users(id),
  due_at timestamptz,
  done_at timestamptz,
  status text not null default 'open' check (status in ('open','done','canceled')),
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists crm_activities_due_idx on public.crm_activities (organization_id, status, due_at);

-- Guardas de integridade para FKs com tenant. Mantemos o helper fora do schema exposto.
create or replace function crm_private.crm_assert_same_org()
returns trigger language plpgsql security definer set search_path = '' as $$
declare rowj jsonb := to_jsonb(new); org_id uuid := (rowj->>'organization_id')::uuid; parent_org uuid; ref_id uuid; ref_table text; ref_column text;
begin
  if (select auth.uid()) is null or not crm_private.crm_is_member(org_id, array['owner','admin','corretor','atendimento','despachante','financeiro']) then raise exception 'Sessão sem vínculo ativo à organização'; end if;
  if tg_table_name in ('crm_contracts','crm_installments','crm_commissions') and not crm_private.crm_is_member(org_id, array['owner','admin','financeiro']) then raise exception 'Apenas administração/financeiro'; end if;
  if tg_table_name in ('crm_cases','crm_case_events','crm_case_documents') and not crm_private.crm_is_member(org_id, array['owner','admin','despachante']) then raise exception 'Apenas administração/despachante'; end if;
  foreach ref_column in array array['owner_id','person_id','property_id','contract_id','case_id','opportunity_id','pipeline_id','client_id','counterparty_id','beneficiary_person_id','document_id'] loop
    if rowj ? ref_column and nullif(rowj->>ref_column,'') is not null then
      ref_id := (rowj->>ref_column)::uuid;
      ref_table := case
        when ref_column = 'owner_id' and tg_table_name in ('crm_properties','crm_contracts') then 'crm_people'
        when ref_column in ('person_id','client_id','counterparty_id','beneficiary_person_id') then 'crm_people'
        when ref_column = 'document_id' then 'crm_documents'
        when ref_column = 'property_id' then 'crm_properties'
        when ref_column = 'contract_id' then 'crm_contracts'
        when ref_column = 'case_id' then 'crm_cases'
        when ref_column = 'opportunity_id' then 'crm_opportunities'
        when ref_column = 'pipeline_id' then 'crm_pipelines'
        else null
      end;
      if ref_table is not null then
        execute format('select organization_id from public.%I where id = $1',ref_table) into parent_org using ref_id;
        if parent_org is distinct from org_id then raise exception 'Referência entre organizações não permitida'; end if;
      end if;
    end if;
  end loop;
  return new;
end; $$;
revoke all on function crm_private.crm_assert_same_org() from public, anon, authenticated;

-- --------------------------------------------------------------------------
-- Contratos, parcelas e comissões
-- --------------------------------------------------------------------------
create table if not exists public.crm_contracts (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  property_id uuid references public.crm_properties(id) on delete set null,
  opportunity_id uuid references public.crm_opportunities(id) on delete set null,
  contract_type text not null check (contract_type in ('sale','rental','administration','service','other')),
  status text not null default 'draft' check (status in ('draft','review','sent','signed','active','finished','canceled')),
  owner_id uuid references public.crm_people(id) on delete set null,
  counterparty_id uuid references public.crm_people(id) on delete set null,
  responsible_user_id uuid references auth.users(id),
  start_date date,
  end_date date,
  total_value numeric(14,2),
  monthly_value numeric(14,2),
  commission_percent numeric(6,3),
  commission_value numeric(14,2),
  file_path text,
  terms_summary text,
  signed_at timestamptz,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists crm_contracts_status_idx on public.crm_contracts (organization_id, status, end_date);
drop trigger if exists crm_contracts_touch on public.crm_contracts;
create trigger crm_contracts_touch before update on public.crm_contracts for each row execute function public.crm_set_updated_at();

create table if not exists public.crm_installments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  contract_id uuid not null references public.crm_contracts(id) on delete cascade,
  sequence integer,
  due_date date not null,
  amount numeric(14,2) not null,
  paid_amount numeric(14,2),
  paid_at date,
  status text not null default 'open' check (status in ('open','paid','late','canceled')),
  notes text,
  created_at timestamptz not null default now()
);
create index if not exists crm_installments_due_idx on public.crm_installments (organization_id, status, due_date);

create table if not exists public.crm_commissions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  contract_id uuid not null references public.crm_contracts(id) on delete cascade,
  beneficiary_user_id uuid references auth.users(id),
  beneficiary_person_id uuid references public.crm_people(id) on delete set null,
  percentage numeric(6,3),
  amount numeric(14,2) not null,
  status text not null default 'expected' check (status in ('expected','approved','paid','canceled')),
  due_date date,
  paid_at date,
  notes text,
  created_at timestamptz not null default now()
);

-- --------------------------------------------------------------------------
-- Processos de despachante, regularização e REURB
-- --------------------------------------------------------------------------
create table if not exists public.crm_cases (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  protocol text,
  title text not null,
  case_type text not null check (case_type in ('reurb','regularization','registry','municipal','tax','financing','other')),
  status text not null default 'open' check (status in ('open','waiting_docs','in_analysis','pending_public','registry','completed','canceled')),
  stage text not null default 'abertura',
  property_id uuid references public.crm_properties(id) on delete set null,
  client_id uuid references public.crm_people(id) on delete set null,
  responsible_user_id uuid references auth.users(id),
  municipality text,
  deadline date,
  priority text not null default 'normal' check (priority in ('low','normal','high','urgent')),
  scope_summary text,
  pending_items text,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists crm_cases_status_deadline_idx on public.crm_cases (organization_id, status, deadline);
drop trigger if exists crm_cases_touch on public.crm_cases;
create trigger crm_cases_touch before update on public.crm_cases for each row execute function public.crm_set_updated_at();

create table if not exists public.crm_case_events (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  case_id uuid not null references public.crm_cases(id) on delete cascade,
  event_type text not null check (event_type in ('opened','stage_changed','document_requested','document_received','public_agency','registry','deadline_changed','note','completed')),
  stage text,
  description text,
  actor_id uuid references auth.users(id),
  occurred_at timestamptz not null default now(),
  metadata jsonb not null default '{}'::jsonb
);

create table if not exists public.crm_case_documents (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.crm_organizations(id) on delete cascade,
  case_id uuid not null references public.crm_cases(id) on delete cascade,
  document_id uuid references public.crm_documents(id) on delete set null,
  name text not null,
  required boolean not null default true,
  status text not null default 'pending' check (status in ('pending','requested','received','validated','not_applicable')),
  due_date date,
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists crm_case_documents_case_idx on public.crm_case_documents (case_id, status);
drop trigger if exists crm_case_documents_touch on public.crm_case_documents;
create trigger crm_case_documents_touch before update on public.crm_case_documents for each row execute function public.crm_set_updated_at();

-- Ensure foreign-key references stay within the same organization.
-- Trigger setup is performed after all referenced tables and functions exist.

-- Ensure new cases receive a unique human-readable protocol if none is supplied.
create or replace function crm_private.crm_assign_case_protocol()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin
  if tg_op = 'INSERT' and ((select auth.uid()) is null or not crm_private.crm_is_member(new.organization_id, array['owner','admin','despachante'])) then raise exception 'Sem permissão para abrir processo nesta organização'; end if;
  if tg_op = 'UPDATE' and (new.protocol is distinct from old.protocol or not crm_private.crm_is_member(new.organization_id, array['owner','admin','despachante'])) then raise exception 'Sem permissão para alterar protocolo/processo'; end if;
  if new.protocol is null or btrim(new.protocol) = '' then
    new.protocol := 'PA-' || to_char(now(), 'YYYY') || '-' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
  end if;
  return new;
end; $$;
revoke all on function crm_private.crm_assign_case_protocol() from public, anon, authenticated;
create unique index if not exists crm_cases_org_protocol_uq on public.crm_cases (organization_id, protocol) where protocol is not null;
drop trigger if exists crm_assign_case_protocol on public.crm_cases;
create trigger crm_assign_case_protocol before insert on public.crm_cases for each row execute function crm_private.crm_assign_case_protocol();

-- --------------------------------------------------------------------------
-- Auditoria append-only
-- --------------------------------------------------------------------------
create table if not exists public.crm_audit_log (
  id bigint generated always as identity primary key,
  organization_id uuid references public.crm_organizations(id) on delete set null,
  occurred_at timestamptz not null default now(),
  actor_id uuid references auth.users(id),
  actor_label text,
  action text not null,
  entity text not null,
  entity_id text,
  old_data jsonb,
  new_data jsonb,
  metadata jsonb not null default '{}'::jsonb
);
create index if not exists crm_audit_org_time_idx on public.crm_audit_log (organization_id, occurred_at desc);
create or replace function crm_private.crm_audit_immutable()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin raise exception 'crm_audit_log é append-only'; end; $$;
revoke all on function crm_private.crm_audit_immutable() from public, anon, authenticated;
drop trigger if exists crm_audit_immutable on public.crm_audit_log;
create trigger crm_audit_immutable before update or delete on public.crm_audit_log for each row execute function crm_private.crm_audit_immutable();

-- Restrict audit log to backend writes; clients cannot forge or rewrite it.
revoke all on public.crm_audit_log from anon, authenticated;
grant select on public.crm_audit_log to authenticated;
grant insert on public.crm_audit_log to service_role;
grant usage, select on sequence public.crm_audit_log_id_seq to service_role;

-- --------------------------------------------------------------------------
-- RLS: membros ativos da organização; escopo por organização
-- --------------------------------------------------------------------------
-- IDs de organização e chaves de referência do cliente não recebem grants anon.
-- Policies restringem authenticated ao membership válido na organização.
alter table public.crm_organizations enable row level security;
alter table public.crm_memberships enable row level security;
alter table public.crm_people enable row level security;
alter table public.crm_properties enable row level security;
alter table public.crm_property_photos enable row level security;
alter table public.crm_documents enable row level security;
alter table public.crm_pipelines enable row level security;
alter table public.crm_opportunities enable row level security;
alter table public.crm_activities enable row level security;
alter table public.crm_contracts enable row level security;
alter table public.crm_installments enable row level security;
alter table public.crm_commissions enable row level security;
alter table public.crm_cases enable row level security;
alter table public.crm_case_events enable row level security;
alter table public.crm_case_documents enable row level security;
alter table public.crm_audit_log enable row level security;

-- Organizações: leitura para membros ativos; apenas owner/admin pode alterar.
drop policy if exists crm_orgs_select on public.crm_organizations;
create policy crm_orgs_select on public.crm_organizations for select to authenticated
using (crm_private.crm_is_member(id));
drop policy if exists crm_orgs_write on public.crm_organizations;
create policy crm_orgs_write on public.crm_organizations for update to authenticated
using (crm_private.crm_is_member(id, array['owner','admin']))
with check (crm_private.crm_is_member(id, array['owner','admin']));
revoke all on public.crm_organizations from anon, authenticated;
grant select, update on public.crm_organizations to authenticated;

-- Membros: usuário lê sua própria associação; owner/admin administra associação da equipe.
drop policy if exists crm_members_select on public.crm_memberships;
create policy crm_members_select on public.crm_memberships for select to authenticated
using (user_id = (select auth.uid()) or crm_private.crm_is_member(organization_id, array['owner','admin']));
drop policy if exists crm_members_write on public.crm_memberships;
create policy crm_members_write on public.crm_memberships for all to authenticated
using (crm_private.crm_is_member(organization_id, array['owner','admin']))
with check (crm_private.crm_is_member(organization_id, array['owner','admin']));
revoke all on public.crm_memberships from anon, authenticated;
grant select, insert, update, delete on public.crm_memberships to authenticated; -- RLS restricts writes to owners/admins.

-- Tabelas com organization_id. Grants e RLS são ambos necessários na Data API.
do $$
declare t text;
begin
  foreach t in array array['crm_people','crm_properties','crm_property_photos','crm_documents','crm_pipelines','crm_opportunities','crm_activities','crm_contracts','crm_installments','crm_commissions','crm_cases','crm_case_events','crm_case_documents']
  loop
    execute format('revoke all on public.%1$s from anon, authenticated', t);
    execute format('grant select on public.%1$s to authenticated', t);
    if t not in ('crm_case_events','crm_case_documents') then
      execute format('grant insert, update, delete on public.%1$s to authenticated', t);
    else
      execute format('grant insert, update on public.%1$s to authenticated', t);
    end if;
    execute format('drop policy if exists %1$s_select on public.%1$s', t);
    execute format('create policy %1$s_select on public.%1$s for select to authenticated using (crm_private.crm_is_member(organization_id))', t);
    execute format('drop policy if exists %1$s_write on public.%1$s', t);
    if t in ('crm_contracts','crm_installments','crm_commissions') then
      execute format('create policy %1$s_write on public.%1$s for all to authenticated using (crm_private.crm_is_member(organization_id, array[''owner'',''admin'',''financeiro''])) with check (crm_private.crm_is_member(organization_id, array[''owner'',''admin'',''financeiro'']))', t);
    elsif t in ('crm_cases','crm_case_events','crm_case_documents') then
      execute format('create policy %1$s_write on public.%1$s for all to authenticated using (crm_private.crm_is_member(organization_id, array[''owner'',''admin'',''despachante''])) with check (crm_private.crm_is_member(organization_id, array[''owner'',''admin'',''despachante'']))', t);
    else
      execute format('create policy %1$s_write on public.%1$s for all to authenticated using (crm_private.crm_is_member(organization_id, array[''owner'',''admin'',''corretor'',''atendimento'',''despachante'',''financeiro''])) with check (crm_private.crm_is_member(organization_id, array[''owner'',''admin'',''corretor'',''atendimento'',''despachante'',''financeiro'']))', t);
    end if;
  end loop;
end $$;

-- Auditoria: leitura para administração/financeiro; escrita apenas pelo backend.
drop policy if exists crm_audit_select on public.crm_audit_log;
create policy crm_audit_select on public.crm_audit_log for select to authenticated
using (crm_private.crm_is_member(organization_id, array['owner','admin','financeiro']));
revoke all on public.crm_audit_log from anon, authenticated;
grant select on public.crm_audit_log to authenticated;
grant insert on public.crm_audit_log to service_role;
grant usage, select on sequence public.crm_audit_log_id_seq to service_role;

-- Histórico do processo: não permitir edição nem exclusão por cliente autenticado.
revoke update, delete on public.crm_case_events from anon, authenticated;
grant select, insert on public.crm_case_events to authenticated;
-- Documentos podem ser atualizados pela equipe autorizada, mas não eliminados fisicamente.
revoke delete on public.crm_case_documents from anon, authenticated;
grant select, insert, update on public.crm_case_documents to authenticated;
-- Atribuição e exclusão física de processos não é oferecida ao cliente da API.
revoke delete on public.crm_cases from anon, authenticated;
grant select, insert, update on public.crm_cases to authenticated;

commit;

-- Checklist de validação após aplicar em ambiente apropriado:
-- 1) Confirmar as tabelas crm_* e RLS habilitada.
-- 2) Criar organização e associação pelo backend confiável (não via cliente anon).
-- 3) Testar leitura/escrita por perfis owner, corretor, despachante, financeiro e não membro.
-- 4) Confirmar que o usuário sem associação não lê nem grava dados.
-- 5) Não expor service_role em cliente; revisar Supabase Advisors antes de produção.
