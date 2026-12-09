-- 0013 · E-mails automáticos aos participantes
-- Quando alguém é incluído numa PT/APR, inspeção, DDS, plano de ação, desvio, investigação ou convocação da CIPA,
-- ou quando a situação de uma PT, inspeção ou reunião muda, o sistema coloca um e-mail na fila (public.email_outbox).
-- A Edge Function "enviar-emails" lê a fila e envia pelo SMTP do Google Workspace, remetente "iNOVA QSSMA".
-- Em empresas de demonstração (tenants.demo) todos os avisos vão para suporte@inovaqssma.com.br, um por evento, listando quem receberia.
-- Só envia para clientes com a opção ligada em Configurações (tenant_settings.notify_email, desligada por padrão).
-- Cargas por SQL (sem usuário logado) não geram e-mail. Nenhum dado clínico entra nos e-mails.

-- 1) Opção por cliente
alter table public.tenant_settings add column if not exists notify_email boolean not null default false;

-- 2) Fila de e-mails
create table if not exists public.email_outbox(
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  entity text not null,
  record_id text not null,
  event text not null check (event in ('inclusao','situacao')),
  roles text,
  to_email text not null,
  to_name text,
  info jsonb not null default '{}',
  dedupe text not null,
  status text not null default 'Pendente' check (status in ('Pendente','Enviando','Enviado','Falhou')),
  attempts int not null default 0,
  last_error text,
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  unique (tenant_id, dedupe)
);
create index if not exists email_outbox_pend on public.email_outbox(created_at) where status in ('Pendente','Enviando');
create index if not exists email_outbox_rec on public.email_outbox(tenant_id, record_id);
alter table public.email_outbox enable row level security;
-- Leitura só para a gestão de SST do cliente (histórico de envios). Ninguém grava pelo app: só o gatilho e a Edge Function.
create policy "gestão vê e-mails enviados" on public.email_outbox for select to authenticated
  using (app.is_platform_admin() or app.has_role(tenant_id, array['admcli','gerente','coord','eng','tec']));

-- 3) Quem participa de cada registro: (tipo, id, papel). tipo 'emp' = colaborador, 'cw' = trabalhador terceiro.
create or replace function app.mail_people(t uuid, p_entity text, d jsonb) returns table(kind text, ref text, role text)
language sql stable security definer set search_path='' as $$
  select kind, ref, role from (
    -- PT / APR: equipe, requisitante e liberador
    select case when x ? 'cw' then 'cw' else 'emp' end, coalesce(x->>'emp', x->>'cw'), coalesce(nullif(x->>'role',''), 'Equipe')
      from jsonb_array_elements(case when p_entity='permits' and jsonb_typeof(d->'team')='array' then d->'team' else '[]'::jsonb end) x
      where jsonb_typeof(x)='object'
    union all select 'emp', d->>'requester', 'Requisitante' where p_entity='permits'
    union all select 'emp', d->>'approver', 'Liberador' where p_entity='permits'
    -- Inspeções: responsável, participantes e responsável pela correção
    union all select 'emp', d->>'inspector', 'Responsável pela inspeção' where p_entity='inspections'
    union all select 'emp', v, 'Participante' from jsonb_array_elements_text(case when p_entity='inspections' and jsonb_typeof(d->'participants')='array' then d->'participants' else '[]'::jsonb end) v
    union all select 'emp', d->>'owner', 'Responsável pela correção' where p_entity='inspections'
    -- DDS
    union all select 'emp', d->>'leader', 'Responsável pelo DDS' where p_entity='dds'
    union all select 'emp', v, 'Participante' from jsonb_array_elements_text(case when p_entity='dds' and jsonb_typeof(d->'participants')='array' then d->'participants' else '[]'::jsonb end) v
    -- Planos de ação, desvios e investigações
    union all select 'emp', d->>'owner', 'Responsável pela ação' where p_entity='actions'
    union all select 'emp', d->>'approver', 'Aprovador' where p_entity='actions'
    union all select 'emp', d->>'owner', 'Responsável pela tratativa' where p_entity='deviations'
    union all select 'emp', d->>'leader', 'Coordenador da investigação' where p_entity='investigations'
    -- Reuniões da CIPA: membros da comissão, só quando a reunião é convocada (ou cancelada depois)
    union all select 'emp', m.data->>'employee', coalesce(m.data->>'role', 'Membro da comissão')
      from public.records m
      where p_entity='cmeetings' and d->>'status' in ('Convocada','Cancelada')
        and m.tenant_id=t and m.entity='cmembers' and m.deleted_at is null and m.data->>'committee'=d->>'committee'
  ) p(kind, ref, role)
  where coalesce(ref,'')<>''
$$;

-- 4) E-mail e nome de uma pessoa (colaborador: campo E-mail do cadastro ou e-mail de login vinculado; terceiro: campo E-mail)
create or replace function app.mail_addr(t uuid, p_kind text, p_ref text, out email text, out name text)
language plpgsql stable security definer set search_path='' as $$
declare r public.records; m_email text; m_name text;
begin
  select * into r from public.records where tenant_id=t and id=p_ref and entity=case when p_kind='cw' then 'cworkers' else 'employees' end and deleted_at is null;
  name := r.data->>'name';
  email := nullif(trim(r.data->>'email'), '');
  if email is null and p_kind='emp' then
    select m.email, m.name into m_email, m_name from public.memberships m where m.tenant_id=t and m.employee_id=p_ref and m.active limit 1;
    email := m_email; name := coalesce(name, m_name);
  end if;
  if email is not null and email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then email := null; end if;
end $$;

-- 5) Resumo do registro que vai no corpo do e-mail (sem dados clínicos)
create or replace function app.mail_info(t uuid, p_entity text, d jsonb, p_unit text) returns jsonb
language sql stable security definer set search_path='' as $$
  select jsonb_strip_nulls(jsonb_build_object(
    'tenant', coalesce((select nullif(display_name,'') from public.tenant_settings where tenant_id=t), (select name from public.tenants where id=t)),
    'unit', (select data->>'name' from public.records where tenant_id=t and id=coalesce(d->>'unit', p_unit) and entity='units'),
    'title', case p_entity
      when 'permits' then concat_ws(' · ', nullif(d->>'number',''), d->>'activity')
      when 'inspections' then d->>'title'
      when 'dds' then d->>'topic'
      when 'actions' then d->>'title'
      when 'deviations' then d->>'description'
      when 'investigations' then (select 'Investigação: '||(i.data->>'title') from public.records i where i.tenant_id=t and i.id=d->>'incident')
      when 'cmeetings' then (select c.data->>'name' from public.records c where c.tenant_id=t and c.id=d->>'committee')
    end,
    'kind', d->>'kind',
    'status', d->>'status',
    'date', coalesce(d->>'from', d->>'date'),
    'to', d->>'to',
    'time', d->>'time',
    'due', d->>'due',
    'place', coalesce(nullif(d->>'place',''), nullif(d->>'location',''), nullif(d->>'where','')),
    'agenda', case when p_entity='cmeetings' then d->>'agenda' end,
    'priority', coalesce(d->>'priority', d->>'severity', d->>'riskLevel'),
    'by', (select m.name from public.memberships m where m.tenant_id=t and m.user_id=auth.uid() limit 1)
  ))
$$;

-- 6) Gatilho: compara quem participa antes e depois e põe os e-mails na fila
create or replace function app.records_mail() returns trigger
language plpgsql security definer set search_path='' as $$
declare
  me_emp text; info jsonb; st_new text; st_old text; st_events text[]; r record; a record;
  demo boolean; demo_inc text[] := '{}'; demo_st text[] := '{}';
begin
  if auth.uid() is null or new.deleted_at is not null then return null; end if;
  if not coalesce((select notify_email from public.tenant_settings where tenant_id=new.tenant_id), false) then return null; end if;

  -- Ambiente de demonstração: as pessoas são fictícias, então todos os avisos vão para o suporte@ (um e-mail por evento).
  demo := coalesce((select t.demo from public.tenants t where t.id=new.tenant_id), false);
  select employee_id into me_emp from public.memberships where tenant_id=new.tenant_id and user_id=auth.uid() limit 1;
  info := app.mail_info(new.tenant_id, new.entity, new.data, new.unit_id);
  st_new := new.data->>'status';
  st_old := case when tg_op='UPDATE' then old.data->>'status' end;
  st_events := case new.entity
    when 'permits' then array['Aguardando liberação','Liberada','Suspensa','Encerrada','Cancelada']
    when 'inspections' then array['Concluída','Cancelada']
    when 'cmeetings' then array['Cancelada']
    else array[]::text[] end;

  for r in
    with novo as (select kind, ref, string_agg(distinct role, ', ') roles from app.mail_people(new.tenant_id, new.entity, new.data) group by kind, ref),
         antigo as (select kind, ref from app.mail_people(new.tenant_id, new.entity, case when tg_op='UPDATE' then old.data else '{}'::jsonb end) group by kind, ref)
    select n.kind, n.ref, n.roles, (o.ref is null) incluido from novo n left join antigo o on o.ref=n.ref and o.kind=n.kind
  loop
    if r.ref = me_emp and not demo then continue; end if; -- quem fez a alteração não recebe e-mail de si mesmo
    if r.incluido then
      -- inclusão (na criação ou quando a pessoa entra depois)
      null;
    elsif tg_op='UPDATE' and st_new is distinct from st_old and st_new = any(st_events) then
      -- mudança de situação: avisa quem já participava. "Aguardando liberação" só vai para o liberador.
      if st_new='Aguardando liberação' and r.roles not like '%Liberador%' then continue; end if;
    else
      continue;
    end if;
    select * into a from app.mail_addr(new.tenant_id, r.kind, r.ref);
    if demo then
      if r.incluido then demo_inc := demo_inc || (coalesce(a.name, r.ref)||' ('||r.roles||')');
      else demo_st := demo_st || (coalesce(a.name, r.ref)||' ('||r.roles||')'); end if;
      continue;
    end if;
    if a.email is null then continue; end if;
    insert into public.email_outbox(tenant_id, entity, record_id, event, roles, to_email, to_name, info, dedupe)
    values (new.tenant_id, new.entity, new.id, case when r.incluido then 'inclusao' else 'situacao' end, r.roles, lower(a.email), a.name, info,
            case when r.incluido then 'inc:' else 'st:'||coalesce(st_new,'')||':' end || new.id || ':' || r.kind || ':' || r.ref)
    on conflict (tenant_id, dedupe) do nothing;
  end loop;
  if demo then
    if cardinality(demo_inc) > 0 then
      insert into public.email_outbox(tenant_id, entity, record_id, event, roles, to_email, to_name, info, dedupe)
      values (new.tenant_id, new.entity, new.id, 'inclusao', null, 'suporte@inovaqssma.com.br', 'Suporte iNOVA',
              info || jsonb_build_object('demo', array_to_string(demo_inc, '; ')), 'inc:'||new.id||':'||md5(array_to_string(demo_inc, ';')))
      on conflict (tenant_id, dedupe) do nothing;
    end if;
    if cardinality(demo_st) > 0 then
      insert into public.email_outbox(tenant_id, entity, record_id, event, roles, to_email, to_name, info, dedupe)
      values (new.tenant_id, new.entity, new.id, 'situacao', null, 'suporte@inovaqssma.com.br', 'Suporte iNOVA',
              info || jsonb_build_object('demo', array_to_string(demo_st, '; ')), 'st:'||coalesce(st_new,'')||':'||new.id)
      on conflict (tenant_id, dedupe) do nothing;
    end if;
  end if;
  return null;
end $$;

drop trigger if exists records_mail on public.records;
create trigger records_mail after insert or update on public.records
  for each row when (new.entity in ('permits','inspections','dds','actions','deviations','investigations','cmeetings'))
  execute function app.records_mail();

-- 7) A Edge Function pega um lote da fila (só a service_role chama)
create or replace function public.email_claim(n int default 40) returns setof public.email_outbox
language sql security definer set search_path='' as $$
  update public.email_outbox o set status='Enviando', attempts=o.attempts+1
  where o.id in (
    select id from public.email_outbox
    where status='Pendente' or (status='Enviando' and created_at < now()-interval '10 minutes' and attempts < 5)
    order by created_at limit n for update skip locked)
  returning o.*
$$;
revoke all on function public.email_claim(int) from public, anon, authenticated;
grant execute on function public.email_claim(int) to service_role;

create or replace function public.email_cron_ok(k text) returns boolean
language sql stable security definer set search_path='' as $$
  select exists (select 1 from vault.decrypted_secrets where name='inova_mail_cron' and decrypted_secret=k)
$$;
revoke all on function public.email_cron_ok(text) from public, anon, authenticated;
grant execute on function public.email_cron_ok(text) to service_role;

revoke all on function app.mail_people(uuid,text,jsonb) from public, anon, authenticated;
revoke all on function app.mail_addr(uuid,text,text) from public, anon, authenticated;
revoke all on function app.mail_info(uuid,text,jsonb,text) from public, anon, authenticated;
revoke all on function app.records_mail() from public, anon, authenticated;

-- 8) Disparo: assim que entra e-mail na fila (pg_net) e, a cada 5 minutos, nova tentativa dos que falharam (pg_cron).
-- O segredo "inova_mail_cron" fica no Vault (criado à parte: select vault.create_secret(<aleatório>,'inova_mail_cron')).
create extension if not exists pg_net;
create extension if not exists pg_cron;

create or replace function app.email_kick() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  perform net.http_post(
    url := 'https://qxxvmeengxxltedwceko.supabase.co/functions/v1/enviar-emails',
    headers := jsonb_build_object('Content-Type','application/json',
      'x-inova-cron', (select decrypted_secret from vault.decrypted_secrets where name='inova_mail_cron')),
    body := '{}'::jsonb);
  return null;
end $$;
revoke all on function app.email_kick() from public, anon, authenticated;
drop trigger if exists email_outbox_kick on public.email_outbox;
create trigger email_outbox_kick after insert on public.email_outbox for each statement execute function app.email_kick();

select cron.schedule('inova-enviar-emails', '*/5 * * * *', $c$
  select net.http_post(
    url := 'https://qxxvmeengxxltedwceko.supabase.co/functions/v1/enviar-emails',
    headers := jsonb_build_object('Content-Type','application/json',
      'x-inova-cron', (select decrypted_secret from vault.decrypted_secrets where name='inova_mail_cron')),
    body := '{}'::jsonb)
  where exists (select 1 from public.email_outbox where status in ('Pendente','Enviando'))
$c$);
