-- Ajustes para o app: ids de registros em texto, imagem da assinatura no banco,
-- primeiro administrador, aptidão sem dado clínico e tempo real.
drop policy "ler registros" on public.records;
drop policy "incluir registros" on public.records;
drop policy "alterar registros" on public.records;
drop policy "clínico só saúde" on public.records_clinical;
drop policy "clínico só saúde (ins)" on public.records_clinical;
drop policy "clínico só saúde (upd)" on public.records_clinical;
alter table public.records_clinical drop constraint records_clinical_record_id_fkey;
alter table public.records alter column id drop default, alter column id type text using id::text, alter column id set default gen_random_uuid()::text;
alter table public.records alter column unit_id type text using unit_id::text;
alter table public.records_clinical alter column record_id type text using record_id::text;
alter table public.records_clinical add constraint records_clinical_record_id_fkey foreign key (record_id) references public.records(id) on delete cascade;
alter table public.signatures alter column record_id type text using record_id::text;
alter table public.signatures alter column image_path drop not null;
alter table public.signatures add column image_data text check (image_data is null or (length(image_data) < 160000 and image_data like 'data:image/png;base64,%'));
alter table public.signatures add constraint signatures_image_present check (image_path is not null or image_data is not null);
alter table public.audit_log alter column record_id type text using record_id::text;
drop policy "ver usuários" on public.memberships;
drop policy "gerir usuários" on public.memberships;
drop policy "gerir usuários (upd)" on public.memberships;
drop policy "gerir usuários (del)" on public.memberships;
drop function app.unit_ok(uuid,uuid);
drop function app.my_units(uuid);
alter table public.memberships alter column units drop default, alter column units type text[] using units::text[], alter column units set default '{}';
alter table public.memberships alter column employee_id type text using employee_id::text;
create function app.my_units(t uuid) returns text[] language sql stable security definer set search_path='' as $$
  select coalesce((select m.units from public.memberships m where m.tenant_id=t and m.user_id=auth.uid() and m.active limit 1),'{}'::text[]) $$;
create function app.unit_ok(t uuid, u text) returns boolean language sql stable security definer set search_path='' as $$
  select app.is_platform_admin() or cardinality(app.my_units(t))=0 or (u is not null and u = any(app.my_units(t))) $$;
revoke all on function app.my_units(uuid), app.unit_ok(uuid,text) from public;
grant execute on function app.my_units(uuid), app.unit_ok(uuid,text) to authenticated;
create policy "ver usuários" on public.memberships for select to authenticated using (user_id=auth.uid() or app.can(tenant_id,'users','r'));
create policy "gerir usuários" on public.memberships for insert to authenticated with check (app.can(tenant_id,'users','w'));
create policy "gerir usuários (upd)" on public.memberships for update to authenticated using (app.can(tenant_id,'users','w')) with check (app.can(tenant_id,'users','w'));
create policy "gerir usuários (del)" on public.memberships for delete to authenticated using (app.can(tenant_id,'users','w'));
create policy "ler registros" on public.records for select to authenticated using (
  (app.can(tenant_id,entity,'r') and app.unit_ok(tenant_id,unit_id)) or (created_by=auth.uid() and app.is_member(tenant_id)));
create policy "incluir registros" on public.records for insert to authenticated with check (
  (app.can(tenant_id,entity,'w') and app.unit_ok(tenant_id,unit_id))
  or (app.is_member(tenant_id) and ((entity='requests' and data->>'status'='Aberto') or (entity='permits' and data->>'status'='Solicitada'))));
create policy "alterar registros" on public.records for update to authenticated
  using (app.can(tenant_id,entity,'w') and app.unit_ok(tenant_id,unit_id))
  with check (app.can(tenant_id,entity,'w') and app.unit_ok(tenant_id,unit_id));
create policy "clínico só saúde" on public.records_clinical for select to authenticated using (app.is_clinical(tenant_id));
create policy "clínico só saúde (ins)" on public.records_clinical for insert to authenticated with check (app.has_role(tenant_id,array['med','enf']));
create policy "clínico só saúde (upd)" on public.records_clinical for update to authenticated using (app.has_role(tenant_id,array['med','enf'])) with check (app.has_role(tenant_id,array['med','enf']));
drop policy "assinar" on public.signatures;
create policy "assinar" on public.signatures for insert to authenticated with check (app.is_member(tenant_id) and user_id=auth.uid() and (image_path is null or image_path like tenant_id::text||'/%'));

create or replace function public.claim_platform_admin() returns boolean language plpgsql security definer set search_path='' as $$
begin
  if auth.uid() is null then return false; end if;
  if exists(select 1 from public.platform_admins) then return exists(select 1 from public.platform_admins where user_id=auth.uid()); end if;
  insert into public.platform_admins(user_id) values (auth.uid());
  return true;
end $$;
revoke all on function public.claim_platform_admin() from public, anon;
grant execute on function public.claim_platform_admin() to authenticated;

create or replace function public.unfit_employees(t uuid) returns setof text language sql stable security definer set search_path='' as $$
  select e.employee from (
    select distinct on (r.data->>'employee') r.data->>'employee' employee, c.data->>'fitness' fitness
    from public.records r left join public.records_clinical c on c.record_id=r.id
    where r.tenant_id=t and r.entity='exams' and r.deleted_at is null and r.data->>'status'='Realizado'
    order by r.data->>'employee', r.data->>'date' desc nulls last) e
  where e.fitness='Inapto' and app.is_member(t) $$;
revoke all on function public.unfit_employees(uuid) from public, anon;
grant execute on function public.unfit_employees(uuid) to authenticated;

alter publication supabase_realtime add table public.records, public.tenants, public.memberships, public.tenant_settings;
