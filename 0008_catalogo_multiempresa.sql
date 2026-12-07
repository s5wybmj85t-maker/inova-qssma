-- 0008 · Catálogo ampliado para demonstrações multiempresa (Atlas e Vértice)
-- Somente inclusões: nada é apagado ou alterado nos clientes existentes.

-- Módulos novos
insert into public.modules(id,label,tier,sort) values
 ('env','Meio Ambiente','X',28),
 ('ctt','Contratos e regionais','X',29)
on conflict (id) do nothing;

-- Entidades novas
insert into public.entity_modules(entity,module_id,label) values
 ('workplaces','org','Locais de trabalho'),
 ('workstations','org','Postos de trabalho'),
 ('checklists','ops','Modelos de checklist'),
 ('ergo','eng','Avaliações ergonômicas (AEP/AET)'),
 ('sipat','cipa','SIPAT'),
 ('sipatevents','cipa','Programação da SIPAT'),
 ('ctrdocs','ctr','Documentos de terceiros'),
 ('gatelog','sec','Entradas e saídas'),
 ('envaspects','env','Aspectos e impactos'),
 ('envlicenses','env','Licenças e condicionantes'),
 ('envwaste','env','Resíduos'),
 ('envmonitor','env','Monitoramentos ambientais'),
 ('envocc','env','Ocorrências ambientais'),
 ('regions','ctt','Regionais'),
 ('clients','ctt','Clientes atendidos'),
 ('contracts','ctt','Contratos'),
 ('transfers','ctt','Transferências')
on conflict (entity) do nothing;

-- Permissões dos módulos novos (espelham os perfis do app)
insert into public.role_permissions(role_id,module_id,can_read,can_write) values
 ('admcli','env',true,true),('diretor','env',true,false),('gerente','env',true,true),('coord','env',true,true),
 ('eng','env',true,true),('tec','env',true,true),('gestor','env',true,false),('audit','env',true,false),('jur','env',true,false),('prod','env',true,false),
 ('admcli','ctt',true,true),('diretor','ctt',true,false),('gerente','ctt',true,true),('coord','ctt',true,false),
 ('rh','ctt',true,true),('compras','ctt',true,false),('fin','ctt',true,false),('gestor','ctt',true,false),('jur','ctt',true,false)
on conflict (role_id,module_id) do nothing;

-- Central de notificações (geradas pelo motor de alertas; e-mail desativado em demonstração)
create table if not exists public.notifications(
  id text primary key default gen_random_uuid()::text,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  key text not null,
  kind text not null,
  subject text not null,
  body text,
  priority text not null default 'Média' check (priority in ('Baixa','Média','Alta','Crítica')),
  status text not null default 'Nova' check (status in ('Nova','Lida','Resolvida')),
  recipient_employee text,
  recipient_label text,
  unit_id text,
  entity text,
  record_id text,
  due date,
  channel text not null default 'Aplicativo',
  created_at timestamptz not null default now(),
  read_at timestamptz,
  unique (tenant_id, key)
);
create index if not exists notifications_tenant_idx on public.notifications(tenant_id, status, created_at desc);
alter table public.notifications enable row level security;
drop policy if exists "ver notificações" on public.notifications;
create policy "ver notificações" on public.notifications for select to authenticated using (
  app.is_platform_admin() or (app.is_member(tenant_id) and (entity is null or app.can(tenant_id, entity, 'r')) and app.unit_ok(tenant_id, unit_id)));
drop policy if exists "marcar notificações" on public.notifications;
create policy "marcar notificações" on public.notifications for update to authenticated using (
  app.is_platform_admin() or (app.is_member(tenant_id) and (entity is null or app.can(tenant_id, entity, 'r'))))
  with check (app.is_platform_admin() or app.is_member(tenant_id));
revoke update on public.notifications from authenticated;
grant select on public.notifications to authenticated;
grant update (status, read_at) on public.notifications to authenticated;

-- Registro de troca de contexto (cliente, unidade, perfil) na trilha de auditoria
create or replace function public.log_context(t uuid, info text) returns void language plpgsql security definer set search_path='' as $$
begin
  if auth.uid() is null or not (app.is_platform_admin() or app.is_member(t)) then return; end if;
  insert into public.audit_log(tenant_id, action, info) values (t, 'troca de contexto', left(info, 300));
end $$;
revoke all on function public.log_context(uuid, text) from public, anon;
grant execute on function public.log_context(uuid, text) to authenticated;
