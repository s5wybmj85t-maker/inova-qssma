-- Novos cadastros, perfis médicos e solicitações de acesso (somente inclusões, nada é apagado)
insert into public.entity_modules(entity,module_id,label) values
 ('riskinv','risk','Inventários de riscos'),('ddslib','ops','Biblioteca de DDS'),('vaccinations','health','Vacinações'),
 ('intslots','ctr','Agenda de integração'),('ctrainings','ctr','Treinamentos de terceiros'),('elections','cipa','Eleições da CIPA'),
 ('candidates','cipa','Candidaturas'),('ballots','cipa','Registro de votantes'),('votes','cipa','Votos'),('cipadocs','cipa','Documentos da CIPA')
on conflict (entity) do nothing;
insert into public.roles(id,label,clinical,dashboard) values ('medexam','Médico examinador',true,'med'),('medps','Médico do pronto-socorro',true,'med')
on conflict (id) do nothing;
update public.roles set label='Médico da empresa (PCMSO)' where id='med';
insert into public.role_permissions(role_id,module_id,can_read,can_write) values
 ('medexam','org',true,false),('medexam','health',true,true),('medps','org',true,false),('medps','health',true,true),('medps','acc',true,true),
 ('med','eng',true,true),('med','docs',true,true)
on conflict (role_id,module_id) do nothing;
alter table public.roles add column if not exists allowed_entities text[];
update public.roles set allowed_entities=array['appointments','exams','leaves'] where id='medexam';
update public.roles set allowed_entities=array['appointments','exams','leaves','incidents','investigations'] where id='medps';

create table if not exists public.access_requests(
  id uuid primary key default gen_random_uuid(),
  user_id uuid default auth.uid() references auth.users(id) on delete set null,
  name text not null, email text not null, phone text, company text not null, job text, profile text, message text,
  status text not null default 'Pendente' check (status in ('Pendente','Aprovado','Rejeitado')),
  tenant_id uuid references public.tenants(id) on delete set null, granted_profile text, reason text,
  decided_by uuid, decided_at timestamptz, created_at timestamptz not null default now());
alter table public.access_requests enable row level security;
create policy "solicitar acesso" on public.access_requests for insert to authenticated with check (user_id=auth.uid() and status='Pendente');
create policy "ver a própria solicitação" on public.access_requests for select to authenticated using (user_id=auth.uid() or app.is_platform_admin());
create policy "owner decide" on public.access_requests for update to authenticated using (app.is_platform_admin()) with check (app.is_platform_admin());
