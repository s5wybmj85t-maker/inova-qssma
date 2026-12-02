-- iNOVA QSSMA + SST · núcleo multi-cliente
create extension if not exists pgcrypto with schema extensions;
create schema if not exists app;

-- Catálogos
create table public.plans(id text primary key, tiers text[] not null);
create table public.modules(id text primary key, label text not null, tier text not null check (tier in ('E','B','X')), sort int not null default 0);
create table public.entity_modules(entity text primary key, module_id text not null references public.modules(id), label text not null);
create table public.roles(id text primary key, label text not null, clinical boolean not null default false, dashboard text);
create table public.role_permissions(role_id text references public.roles(id) on delete cascade, module_id text references public.modules(id) on delete cascade, can_read boolean not null default true, can_write boolean not null default false, primary key(role_id,module_id));

-- Clientes (tenants)
create table public.tenants(
  id uuid primary key default gen_random_uuid(),
  name text not null,
  cnpj text,
  plan text not null default 'Business' references public.plans(id),
  status text not null default 'Implantação' check (status in ('Implantação','Ativo','Suspenso','Encerrado')),
  seats int not null default 1 check (seats >= 1),
  modules text[] not null default '{}',
  demo boolean not null default false,
  created_at timestamptz not null default now(),
  created_by uuid default auth.uid()
);
-- Comercial: só a plataforma iNOVA enxerga
create table public.tenant_billing(
  tenant_id uuid primary key references public.tenants(id) on delete cascade,
  base_fee numeric(12,2) not null default 699, extra_fee numeric(12,2) not null default 49.90,
  impl_fee numeric(12,2) not null default 4900, impl_paid boolean not null default false,
  impl_stage text, contract_start date, renewal date, billing_status text default 'Em dia',
  seats_initial int, end_date date, retention_until date, notes text,
  updated_at timestamptz not null default now()
);
-- Preferências que o administrador do cliente pode alterar
create table public.tenant_settings(
  tenant_id uuid primary key references public.tenants(id) on delete cascade,
  display_name text, brand_color text check (brand_color is null or brand_color ~ '^#[0-9a-fA-F]{6}$'),
  timezone text not null default 'America/Sao_Paulo', daily_digest boolean not null default false,
  updated_at timestamptz not null default now(), updated_by uuid default auth.uid()
);
create table public.platform_admins(user_id uuid primary key references auth.users(id) on delete cascade, created_at timestamptz not null default now());

create table public.memberships(
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  user_id uuid references auth.users(id) on delete set null,
  email text not null, name text not null,
  profiles text[] not null default '{}',
  units uuid[] not null default '{}',
  employee_id uuid,
  active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (tenant_id, email)
);
create index on public.memberships(user_id);

-- Registros de todos os módulos (estrutura flexível por entidade)
create table public.records(
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  entity text not null references public.entity_modules(entity),
  unit_id uuid,
  data jsonb not null default '{}',
  deleted_at timestamptz,
  last_signature_id uuid,
  created_at timestamptz not null default now(), created_by uuid default auth.uid(),
  updated_at timestamptz not null default now(), updated_by uuid default auth.uid()
);
create index on public.records(tenant_id, entity) where deleted_at is null;
create index on public.records(tenant_id, unit_id);
create index on public.records using gin (data jsonb_path_ops);

-- Dados clínicos separados (ASO, CID, anotações): só perfis de saúde
create table public.records_clinical(
  record_id uuid primary key references public.records(id) on delete cascade,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  data jsonb not null default '{}',
  updated_at timestamptz not null default now(), updated_by uuid default auth.uid()
);

-- Assinaturas eletrônicas (imutáveis) e trilha de auditoria (imutável)
create table public.signatures(
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  entity text, record_id uuid,
  action text not null, role text,
  signer_name text not null, signer_employee uuid,
  image_path text not null,
  device_time text, device_tz text,
  signed_at timestamptz not null default now(),
  user_id uuid not null default auth.uid()
);
create index on public.signatures(tenant_id, record_id);
create table public.audit_log(
  id bigint generated always as identity primary key,
  tenant_id uuid references public.tenants(id) on delete cascade,
  entity text, record_id uuid, action text not null, changed text[],
  signature_id uuid references public.signatures(id),
  actor uuid default auth.uid(), at timestamptz not null default now(), info text
);
create index on public.audit_log(tenant_id, at desc);
create index on public.audit_log(record_id);
