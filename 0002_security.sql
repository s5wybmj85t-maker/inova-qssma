-- Funções de autorização (schema app não é exposto pela API)
create or replace function app.is_platform_admin() returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from public.platform_admins where user_id = auth.uid()) $$;
create or replace function app.my_profiles(t uuid) returns text[] language sql stable security definer set search_path='' as $$
  select coalesce((select m.profiles from public.memberships m where m.tenant_id=t and m.user_id=auth.uid() and m.active limit 1),'{}'::text[]) $$;
create or replace function app.my_units(t uuid) returns uuid[] language sql stable security definer set search_path='' as $$
  select coalesce((select m.units from public.memberships m where m.tenant_id=t and m.user_id=auth.uid() and m.active limit 1),'{}'::uuid[]) $$;
create or replace function app.is_member(t uuid) returns boolean language sql stable security definer set search_path='' as $$
  select app.is_platform_admin() or exists(select 1 from public.memberships m where m.tenant_id=t and m.user_id=auth.uid() and m.active) $$;
create or replace function app.tenant_modules(t uuid) returns text[] language sql stable security definer set search_path='' as $$
  select array(select distinct x from unnest(
    case when cardinality(tn.modules)>0 then tn.modules
         else array(select mo.id from public.modules mo join public.plans p on p.id=tn.plan where mo.tier = any(p.tiers)) end
    || array['org','adm']) x)
  from public.tenants tn where tn.id=t $$;
create or replace function app.has_role(t uuid, roles text[]) returns boolean language sql stable security definer set search_path='' as $$
  select app.my_profiles(t) && roles $$;
create or replace function app.can(t uuid, ent text, mode text) returns boolean language sql stable security definer set search_path='' as $$
  select case when app.is_platform_admin() then true else
    exists(
      select 1 from public.entity_modules em
      join public.tenants tn on tn.id=t
      join public.role_permissions rp on rp.module_id=em.module_id and rp.role_id = any(app.my_profiles(t))
      where em.entity=ent
        and em.module_id = any(app.tenant_modules(t))
        and (case when mode='w' then rp.can_write and tn.status not in ('Suspenso','Encerrado') else rp.can_read or rp.can_write end))
  end $$;
create or replace function app.unit_ok(t uuid, u uuid) returns boolean language sql stable security definer set search_path='' as $$
  select app.is_platform_admin() or cardinality(app.my_units(t))=0 or (u is not null and u = any(app.my_units(t))) $$;
create or replace function app.is_clinical(t uuid) returns boolean language sql stable security definer set search_path='' as $$
  select exists(select 1 from public.roles r where r.clinical and r.id = any(app.my_profiles(t))) $$;
create or replace function app.try_uuid(s text) returns uuid language plpgsql immutable set search_path='' as $$
  begin return s::uuid; exception when others then return null; end $$;
revoke all on all functions in schema app from public;
grant usage on schema app to authenticated;
grant execute on all functions in schema app to authenticated;

-- Gatilhos: carimbo de autoria, assinatura obrigatória, auditoria imutável
create or replace function app.records_guard() returns trigger language plpgsql security definer set search_path='' as $$
declare s public.signatures;
begin
  if tg_op='UPDATE' then
    new.created_at:=old.created_at; new.created_by:=old.created_by; new.tenant_id:=old.tenant_id; new.entity:=old.entity;
  else
    new.created_at:=now(); new.created_by:=auth.uid();
  end if;
  new.updated_at:=now(); new.updated_by:=auth.uid();
  if auth.uid() is not null then
    if new.last_signature_id is null or (tg_op='UPDATE' and new.last_signature_id is not distinct from old.last_signature_id) then
      raise exception 'Assinatura obrigatória para alterar registros' using errcode='42501';
    end if;
    select * into s from public.signatures where id=new.last_signature_id;
    if s.id is null or s.tenant_id<>new.tenant_id or s.user_id<>auth.uid() or s.signed_at < now()-interval '15 minutes' then
      raise exception 'Assinatura inválida ou expirada' using errcode='42501';
    end if;
  end if;
  return new;
end $$;
create trigger records_guard before insert or update on public.records for each row execute function app.records_guard();

create or replace function app.records_audit() returns trigger language plpgsql security definer set search_path='' as $$
declare ch text[];
begin
  if tg_op='INSERT' then
    insert into public.audit_log(tenant_id,entity,record_id,action,signature_id) values(new.tenant_id,new.entity,new.id,'inclusão',new.last_signature_id);
  elsif tg_op='UPDATE' then
    select array_agg(k) into ch from (select key k from jsonb_each(new.data) except all select key from jsonb_each(old.data)
      union select n.key from jsonb_each(new.data) n join jsonb_each(old.data) o using(key) where n.value is distinct from o.value
      union select key from jsonb_each(old.data) where not new.data ? key) z;
    insert into public.audit_log(tenant_id,entity,record_id,action,changed,signature_id)
      values(new.tenant_id,new.entity,new.id,case when new.deleted_at is not null and old.deleted_at is null then 'exclusão' else 'alteração' end,ch,new.last_signature_id);
  end if;
  return null;
end $$;
create trigger records_audit after insert or update on public.records for each row execute function app.records_audit();

-- Limite de usuários contratados
create or replace function app.seat_guard() returns trigger language plpgsql security definer set search_path='' as $$
declare n int; lim int;
begin
  new.email:=lower(trim(new.email));
  if new.active then
    select seats into lim from public.tenants where id=new.tenant_id;
    select count(*) into n from public.memberships where tenant_id=new.tenant_id and active and id<>new.id;
    if n>=lim then raise exception 'Limite de % usuários contratados atingido', lim using errcode='P0001'; end if;
  end if;
  if new.user_id is null then select id into new.user_id from auth.users where lower(email)=new.email limit 1; end if;
  return new;
end $$;
create trigger memberships_seat before insert or update on public.memberships for each row execute function app.seat_guard();

-- Vincula a conta quando a pessoa se cadastra
create or replace function app.link_new_user() returns trigger language plpgsql security definer set search_path='' as $$
begin update public.memberships set user_id=new.id where user_id is null and email=lower(new.email); return new; end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function app.link_new_user();

-- RLS
alter table public.plans enable row level security;
alter table public.modules enable row level security;
alter table public.entity_modules enable row level security;
alter table public.roles enable row level security;
alter table public.role_permissions enable row level security;
alter table public.tenants enable row level security;
alter table public.tenant_billing enable row level security;
alter table public.tenant_settings enable row level security;
alter table public.platform_admins enable row level security;
alter table public.memberships enable row level security;
alter table public.records enable row level security;
alter table public.records_clinical enable row level security;
alter table public.signatures enable row level security;
alter table public.audit_log enable row level security;

create policy "catálogo leitura" on public.plans for select to authenticated using (true);
create policy "catálogo leitura" on public.modules for select to authenticated using (true);
create policy "catálogo leitura" on public.entity_modules for select to authenticated using (true);
create policy "catálogo leitura" on public.roles for select to authenticated using (true);
create policy "catálogo leitura" on public.role_permissions for select to authenticated using (true);

create policy "membros veem o cliente" on public.tenants for select to authenticated using (app.is_member(id));
create policy "plataforma gerencia clientes" on public.tenants for all to authenticated using (app.is_platform_admin()) with check (app.is_platform_admin());
create policy "só plataforma vê comercial" on public.tenant_billing for all to authenticated using (app.is_platform_admin()) with check (app.is_platform_admin());
create policy "membros veem preferências" on public.tenant_settings for select to authenticated using (app.is_member(tenant_id));
create policy "administração altera preferências" on public.tenant_settings for insert to authenticated with check (app.can(tenant_id,'users','w'));
create policy "administração altera preferências (upd)" on public.tenant_settings for update to authenticated using (app.can(tenant_id,'users','w')) with check (app.can(tenant_id,'users','w'));
create policy "próprio registro" on public.platform_admins for select to authenticated using (user_id=auth.uid());

create policy "ver usuários" on public.memberships for select to authenticated using (user_id=auth.uid() or app.can(tenant_id,'users','r'));
create policy "gerir usuários" on public.memberships for insert to authenticated with check (app.can(tenant_id,'users','w'));
create policy "gerir usuários (upd)" on public.memberships for update to authenticated using (app.can(tenant_id,'users','w')) with check (app.can(tenant_id,'users','w'));
create policy "gerir usuários (del)" on public.memberships for delete to authenticated using (app.can(tenant_id,'users','w'));

create policy "ler registros" on public.records for select to authenticated using (
  (app.can(tenant_id,entity,'r') and app.unit_ok(tenant_id,unit_id))
  or (created_by=auth.uid() and app.is_member(tenant_id)));
create policy "incluir registros" on public.records for insert to authenticated with check (
  (app.can(tenant_id,entity,'w') and app.unit_ok(tenant_id,unit_id))
  or (app.is_member(tenant_id) and ((entity='requests' and data->>'status'='Aberto') or (entity='permits' and data->>'status'='Solicitada'))));
create policy "alterar registros" on public.records for update to authenticated
  using (app.can(tenant_id,entity,'w') and app.unit_ok(tenant_id,unit_id))
  with check (app.can(tenant_id,entity,'w') and app.unit_ok(tenant_id,unit_id));
-- sem DELETE físico pela API: exclusão é lógica (deleted_at) e assinada

create policy "clínico só saúde" on public.records_clinical for select to authenticated using (app.is_clinical(tenant_id));
create policy "clínico só saúde (ins)" on public.records_clinical for insert to authenticated with check (app.has_role(tenant_id,array['med','enf']));
create policy "clínico só saúde (upd)" on public.records_clinical for update to authenticated using (app.has_role(tenant_id,array['med','enf'])) with check (app.has_role(tenant_id,array['med','enf']));

create policy "ver assinaturas" on public.signatures for select to authenticated using (app.is_member(tenant_id));
create policy "assinar" on public.signatures for insert to authenticated with check (app.is_member(tenant_id) and user_id=auth.uid() and image_path like tenant_id::text||'/%');
create policy "auditoria" on public.audit_log for select to authenticated using (app.is_platform_admin() or app.has_role(tenant_id,array['admcli','gerente','audit','diretor']));
