-- iNOVA QSSMA · Empresa demo Grupo Metalúrgico Atlas (fictícia) · arquivo 03 de 05
-- Colar inteiro no Supabase > SQL Editor e clicar em Run. Pode rodar de novo sem duplicar dados.
-- Pré-requisito: arquivo 02 já executado.

-- 0010 · Grupo Metalúrgico Atlas (fictício) · parte 2: módulos QSSMA
-- Depende de 0009 (estrutura e pessoas). Idempotente. Datas relativas a current_date.

-- índice de pessoas por unidade/função/setor (temporário)
create or replace function app.atl_people() returns void language plpgsql security definer set search_path='' as $$
begin
  drop table if exists atl_p;
  create temp table atl_p as
  select id, data->>'unit' unit, split_part(data->>'unit','-',3) code, data->>'sector' sector, data->>'jobrole' jr, data->>'name' name, data->>'status' st,
         row_number() over (partition by data->>'unit', data->>'jobrole' order by id) rj,
         row_number() over (partition by data->>'sector' order by id) rs,
         row_number() over (order by id) ra
  from public.records where tenant_id=app.atl_t() and entity='employees' and deleted_at is null;
  create index on atl_p(unit,jr,rj); create index on atl_p(sector,rs); create index on atl_p(id);
  drop table if exists atl_s;
  create temp table atl_s as select id, data->>'name' name, data->>'unit' unit, split_part(data->>'unit','-',3) code, data->>'department' dep,
         data->>'manager' mgr, row_number() over (partition by data->>'unit' order by id) rn
  from public.records where tenant_id=app.atl_t() and entity='sectors';
end $$;
-- pessoa n de uma função numa unidade (cíclico)
create or replace function app.atl_pick(pu text, pj int, pn int) returns text language plpgsql stable set search_path='' as $$
declare k text := 'atl-jr-'||lpad(pj::text,2,'0'); m int;
begin
  select count(*) into m from atl_p where unit='atl-un-'||pu and jr=k;
  return (select id from atl_p where unit='atl-un-'||pu and jr=k order by rj offset (greatest(pn,1)-1) % greatest(m,1) limit 1);
end $$;
create or replace function app.atl_sec(pu text, pnm text) returns text language plpgsql stable set search_path='' as $$ begin return (select id from atl_s where unit='atl-un-'||pu and name=pnm limit 1); end $$;
-- assinatura demonstrativa (imagem mínima) para registros fictícios
create or replace function app.atl_sig(nm text, role text, d text) returns jsonb language sql immutable as $$
  select jsonb_build_object('role',role,'name',nm||' (assinatura demonstrativa)','at',d||'T10:00:00.000Z','local',d||' 07:00','tz','America/Sao_Paulo',
    'img','data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=') $$;

-- ================= PARTE A: catálogos, treinamentos, saúde, EPI =================
create or replace function app.atl_seed_a() returns jsonb language plpgsql security definer set search_path='' as $$
declare vT uuid := app.atl_t(); vn int; tot jsonb := '{}';
begin
  perform app.atl_people();
  -- NRs e biblioteca de DDS (cópia do catálogo padrão do sistema, com ids próprios do Atlas)
  select app.atl_load('nrs', jsonb_agg(jsonb_build_object('id','atl-'||id,'d',data-'demo'))) into vn from public.records where id ~ '^nr[0-9]{2}$' and entity='nrs';
  tot:=tot||jsonb_build_object('nrs',vn);
  select app.atl_load('ddslib', jsonb_agg(jsonb_build_object('id','atl-'||id,'d',(data-'demo')||'{"segment":"Indústria"}'))) into vn from public.records where id like 'dds-%' and entity='ddslib';
  tot:=tot||jsonb_build_object('ddslib',vn);

  -- Cursos e matriz de obrigatoriedade por função
  drop table if exists atl_cs;
  create temp table atl_cs(c int, name text, nr text, h int, v int, jrs int[], provider text);
  insert into atl_cs values
   (1,'NR-10 Básico: segurança em instalações e serviços em eletricidade','10',40,24,'{3,13,14,15,22}','Centro de Treinamento Atlas (fictício)'),
   (2,'NR-10 SEP: sistema elétrico de potência','10',40,24,'{22}','Centro de Treinamento Atlas (fictício)'),
   (3,'NR-33 Trabalhador autorizado e vigia','33',16,12,'{16,19,50}','Centro de Treinamento Atlas (fictício)'),
   (4,'NR-33 Supervisor de entrada','33',40,12,'{3}','Centro de Treinamento Atlas (fictício)'),
   (5,'NR-35 Trabalho em altura','35',8,24,'{3,12,13,16,17,52}','Centro de Treinamento Atlas (fictício)'),
   (6,'NR-11 Operador de ponte rolante','11',24,24,'{10}','Centro de Treinamento Atlas (fictício)'),
   (7,'NR-11 Operador de empilhadeira','11',16,24,'{11}','Centro de Treinamento Atlas (fictício)'),
   (8,'NR-12 Operação segura de máquinas e equipamentos','12',8,24,'{9,42,43,44,38,39,37}','Centro de Treinamento Atlas (fictício)'),
   (9,'NR-20 Inflamáveis e combustíveis · intermediário','20',16,24,'{4,22}','Centro de Treinamento Atlas (fictício)'),
   (10,'NR-13 Operação de unidades de processo e vasos de pressão','13',40,null,'{21}','Centro de Treinamento Atlas (fictício)'),
   (11,'NR-23 Brigada de incêndio','23',24,12,'{33}','FireControl Emergências (fictícia)'),
   (12,'NR-05 Treinamento dos membros da CIPA','05',20,12,'{}','Centro de Treinamento Atlas (fictício)'),
   (13,'NR-06 Uso, guarda e conservação de EPI','06',2,null,'{}','Interno'),
   (14,'NR-01 Integração de segurança (próprios e terceiros)','01',8,12,'{}','Interno'),
   (15,'NR-17 Ergonomia aplicada ao posto de trabalho','17',4,null,'{}','Interno'),
   (16,'NR-26 Sinalização e rotulagem GHS de produtos químicos','26',4,null,'{40,42,43}','Interno'),
   (17,'NR-18 Segurança em montagens e paradas programadas','18',6,24,'{52}','Interno');
  select app.atl_load('courses', jsonb_agg(jsonb_build_object('id','atl-cs-'||lpad(c::text,2,'0'),'d',jsonb_build_object('name',name,'nr','atl-nr'||nr,'hours',h,'validityMonths',v,
     'jobroles',(select coalesce(jsonb_agg('atl-jr-'||lpad(j::text,2,'0')),'[]') from unnest(jrs) j),'provider',provider,'cost',case when h>=24 then 680 else 240 end,
     'content','Conteúdo programático conforme a NR-'||nr||'. Curso fictício de demonstração.')))) into vn from atl_cs;
  tot:=tot||jsonb_build_object('courses',vn);

  -- pares obrigatórios (pessoa x curso) e situação planejada
  drop table if exists atl_pair;
  create temp table atl_pair as
  select p.id emp, p.unit, p.code, c.c, c.v, (p.ra*31 + c.c*17) % 100 h
  from atl_p p join atl_cs c on p.jr = any(select 'atl-jr-'||lpad(j::text,2,'0') from unnest(c.jrs) j) where p.st<>'Desligado';
  alter table atl_pair add column sd date;
  update atl_pair set sd = case
     when h<3 then null
     when h<7 then (current_date - make_interval(months=>coalesce(v,24)::int) - interval '20 days')::date
     when h<12 then (current_date - make_interval(months=>coalesce(v,24)::int) + interval '18 days')::date
     else (date_trunc('month', current_date - make_interval(months=> (1 + (h*7) % greatest(coalesce(v,24)-3,2))::int)) + interval '9 days')::date end;
  -- cenários: Diego (NR-10 vencida); Marcos (válida)
  update atl_pair set sd=(current_date - interval '25 months')::date where emp='atl-k-ele2' and c=1;
  update atl_pair set sd=(current_date - interval '4 months')::date where emp='atl-k-ele1';
  update atl_pair set sd=(date_trunc('month',sd)+interval '9 days')::date where sd is not null;
  select app.atl_load('tsessions', jsonb_agg(jsonb_build_object('id',id,'u',unit,'d',jsonb_build_object('course','atl-cs-'||lpad(c::text,2,'0'),'date',sd::text,'unit',unit,
     'instructor',(array['Instrutor A (fictício)','Instrutor B (fictício)','Instrutor C (fictício)'])[1+c%3],'seats',40,'status','Realizada')))) into vn
  from (select distinct 'atl-ts-'||code||'-'||lpad(c::text,2,'0')||'-'||to_char(sd,'YYYYMM') id, unit, c, sd from atl_pair where sd is not null) x;
  tot:=tot||jsonb_build_object('tsessions_realizadas',vn);
  select app.atl_load('enrollments', jsonb_agg(jsonb_build_object('id','atl-en-'||substr(emp,5)||'-'||c,'d',jsonb_build_object('session','atl-ts-'||code||'-'||lpad(c::text,2,'0')||'-'||to_char(sd,'YYYYMM'),
     'employee',emp,'presence','Presente','grade',7+(h%4),'approved',true)))) into vn from atl_pair where sd is not null;
  tot:=tot||jsonb_build_object('enrollments',vn);
  -- 30 turmas programadas (próximos 45 dias) com inscritos: quem está pendente ou a vencer
  select app.atl_load('tsessions', jsonb_agg(jsonb_build_object('id','atl-tp-'||lpad(g::text,2,'0'),'u','atl-un-'||u,'d',jsonb_build_object('course','atl-cs-'||lpad(c::text,2,'0'),
     'date',app.atl_d(3+g*1),'unit','atl-un-'||u,'instructor','Instrutor do Centro de Treinamento (fictício)','seats',25,'status','Programada')))) into vn
  from (select g, (array['BR001','BR002','BR004','BR010','BR003','BR005'])[1+g%6] u, (array[1,5,6,7,8,3,11,9,2,4])[1+g%10] c from generate_series(1,30) g) x;
  tot:=tot||jsonb_build_object('tsessions_programadas',vn);
  select app.atl_load('enrollments', jsonb_agg(jsonb_build_object('id','atl-ei-'||substr(a.emp,5)||'-'||a.c,'d',jsonb_build_object('session',t.id,'employee',a.emp,'presence','Inscrito')))) into vn
  from atl_pair a join (select r.id, r.data->>'unit' unit, r.data->>'course' course from public.records r where r.tenant_id=vT and r.id like 'atl-tp-%') t
    on t.unit=a.unit and t.course='atl-cs-'||lpad(a.c::text,2,'0')
  where a.h<12 and a.h>=3 and not exists (select 1 from public.records r2 where r2.id like 'atl-tp-%' and r2.tenant_id=vT and r2.data->>'unit'=a.unit and r2.data->>'course'=t.course and r2.id<t.id);
  tot:=tot||jsonb_build_object('inscricoes',vn);

  -- Autorizações NR-10 e operadores NR-11 (derivadas dos certificados)
  select app.atl_load('elecauth', jsonb_agg(jsonb_build_object('id','atl-ea-'||substr(a.emp,5),'u',a.unit,'d',jsonb_build_object('employee',a.emp,
     'level',case when p.jr='atl-jr-13' then 'Autorizado' else 'Capacitado' end,'scope',case when p.jr='atl-jr-22' then 'SEP' else 'Baixa tensão' end,
     'basicValid',(a.sd + interval '24 months')::date::text,'authorized',true,
     'status',case when a.sd + interval '24 months' < current_date then 'Vencido' else 'Autorizado' end)))) into vn
  from atl_pair a join atl_p p on p.id=a.emp where a.c=1 and a.sd is not null;
  tot:=tot||jsonb_build_object('elecauth',vn);
  select app.atl_load('operators', jsonb_agg(jsonb_build_object('id','atl-op-'||substr(a.emp,5),'u',a.unit,'d',jsonb_build_object('employee',a.emp,
     'equipment',case when a.c=6 then '["Ponte rolante"]'::jsonb else '["Empilhadeira"]'::jsonb end,'courseValid',(a.sd + interval '24 months')::date::text,
     'asoValid',app.atl_d(40+(a.h*3)),'badge',true,'status',case when a.sd + interval '24 months' < current_date then 'Vencido' else 'Autorizado' end)))) into vn
  from atl_pair a where a.c in (6,7) and a.sd is not null;
  tot:=tot||jsonb_build_object('operators',vn);

  -- Profissionais de QSSMA (equipe SST) a partir dos colaboradores das áreas de QSSMA
  select app.atl_load('professionals', jsonb_agg(jsonb_build_object('id','atl-pf-'||substr(p.id,5),'u',p.unit,'d',jsonb_build_object('name',p.name,
     'role',case p.jr when 'atl-jr-26' then 'Engenheiro de Segurança' when 'atl-jr-25' then 'Técnico de Segurança' when 'atl-jr-27' then 'Médico do Trabalho'
                     when 'atl-jr-28' then 'Enfermeiro do Trabalho' when 'atl-jr-29' then 'Técnico de Enfermagem' else 'Assistente' end,
     'council','REG-FICT-'||lpad((p.ra%9000+1000)::text,4,'0'),'councilValid',app.atl_d(120+p.ra%400),
     'units',case when p.id='atl-k-eng1' then '["atl-un-BR001","atl-un-BR002"]'::jsonb else jsonb_build_array(p.unit) end,
     'shift','Administrativo','weeklyHours',44,'contractType','CLT')))) into vn
  from atl_p p where p.jr in ('atl-jr-25','atl-jr-26','atl-jr-27','atl-jr-28','atl-jr-29','atl-jr-30','atl-jr-31','atl-jr-54','atl-jr-48','atl-jr-46');
  tot:=tot||jsonb_build_object('professionals',vn);

  -- Saúde: ASO de todos (dados clínicos em records_clinical), sem vencimento em 30 dias exceto cenários
  select app.atl_load('exams', jsonb_agg(jsonb_build_object('id','atl-ex-'||substr(p.id,5),'u',p.unit,'d',jsonb_build_object('employee',p.id,
     'type','Periódico',
     'date',app.atl_d(-(35+(p.ra*13)%325)),'due',app.atl_d(365-(35+(p.ra*13)%325)),'clinic','Clínica Ocupacional Atlas (fictícia)','status','Realizado')))) into vn from atl_p p;
  tot:=tot||jsonb_build_object('exams',vn);
  -- 15 vencidos ou a vencer, 20 pendentes (convocados), 10 admissionais recentes, 10 retornos
  update public.records r set data=r.data||jsonb_build_object('due',app.atl_d(-10+x.g*2),'date',app.atl_d(-375+x.g*2))
   from (select id, row_number() over (order by id) g from public.records where tenant_id=vT and entity='exams' and unit_id='atl-un-BR001' and id like 'atl-ex-e-%' limit 15) x where r.id=x.id;
  select app.atl_load('exams', jsonb_agg(jsonb_build_object('id','atl-exp-'||g,'u',p.unit,'d',jsonb_build_object('employee',p.id,'type','Periódico','due',app.atl_d(5+g),'clinic','Clínica Ocupacional Atlas (fictícia)','status','Pendente')))) into vn
  from (select p.*, row_number() over (order by ra desc) g from atl_p p where p.code in ('BR001','BR004','BR010') and p.id like 'atl-e-%') p where g<=20;
  select app.atl_load('exams', jsonb_agg(jsonb_build_object('id','atl-exa-'||g,'u',p.unit,'d',jsonb_build_object('employee',p.id,'type','Admissional','date',app.atl_d(-g*3),'due',app.atl_d(365-g*3),'clinic','Clínica Ocupacional Atlas (fictícia)','status','Realizado')))) into vn
  from (select p.*, row_number() over (order by ra) g from atl_p p where p.code in ('BR001','BR002') and p.id like 'atl-e-%' and p.ra%7=3) p where g<=10;
  -- afastamentos e retornos
  select app.atl_load('leaves', jsonb_agg(jsonb_build_object('id','atl-lv-'||g,'u',p.unit,'d',jsonb_build_object('employee',p.id,'start',app.atl_d(-90+g*5),'end',app.atl_d(-20+g*6),
     'reason',(array['Doença','Acidente de trabalho','Doença','Outros'])[1+g%4],'returnExam',g<=7)))) into vn
  from (select p.*, row_number() over (order by ra) g from atl_p p where p.st='Afastado' or p.ra%503=0) p where g<=12;
  tot:=tot||jsonb_build_object('leaves',vn);
  select app.atl_load('exams', jsonb_agg(jsonb_build_object('id','atl-exr-'||g,'u',l.unit_id,'d',jsonb_build_object('employee',l.data->>'employee','type','Retorno ao trabalho','date',l.data->>'end','due',(((l.data->>'end')::date)+365)::text,'clinic','Ambulatório da unidade (fictício)','status','Realizado')))) into vn
  from (select r.*, row_number() over (order by id) g from public.records r where r.tenant_id=vT and r.entity='leaves' and (r.data->>'returnExam')::boolean) l where g<=10;
  insert into public.records_clinical(record_id,tenant_id,data)
  select r.id, vT, jsonb_build_object('fitness',case when r.id='atl-ex-e-BR001-N00777' then 'Apto com restrição' when r.data->>'type'='Retorno ao trabalho' and r.id like '%-3' then 'Apto com restrição' else 'Apto' end,
         'clinicalNotes','Registro clínico fictício para demonstração. Sem dados reais.')
  from public.records r where r.tenant_id=vT and r.entity='exams' and r.data->>'status'='Realizado'
  on conflict (record_id) do update set data=excluded.data;
  insert into public.records_clinical(record_id,tenant_id,data)
  select r.id, vT, jsonb_build_object('cid','Z00.0 (fictício)') from public.records r where r.tenant_id=vT and r.entity='leaves'
  on conflict (record_id) do update set data=excluded.data;

  -- Agenda de saúde: 80 agendadas (próximos 20 dias), 30 realizadas, algumas faltas
  select app.atl_load('appointments', jsonb_agg(jsonb_build_object('id','atl-ap-'||g,'u',p.unit,'d',jsonb_build_object('employee',p.id,
     'professional',case when g%3=0 then 'atl-pf-k-med1' when g%3=1 then 'atl-pf-k-enf1' else 'atl-pf-k-tenf1' end,
     'when',app.atl_dt(case when g<=80 then (g-1)/6 else -((g-80))/2-1 end, 7+(g%9)),
     'kind',(array['Exame','Consulta médica','Consulta de enfermagem','Retorno','Exame','Vacinação'])[1+g%6],
     'status',case when g>80 and g%9=0 then 'Faltou' when g>80 then 'Realizado' when g%5=0 then 'Confirmado' else 'Agendado' end)))) into vn
  from (select p.*, row_number() over (order by ra*7%8450) g from atl_p p where p.code='BR001' and p.id like 'atl-e-%') p where g<=115;
  tot:=tot||jsonb_build_object('appointments',vn);
  insert into public.records_clinical(record_id,tenant_id,data)
  select id, vT, jsonb_build_object('notes','Atendimento realizado. Registro fictício de demonstração.') from public.records where tenant_id=vT and entity='appointments' and data->>'status'='Realizado'
  on conflict (record_id) do update set data=excluded.data;
  select app.atl_load('campaigns', jsonb_agg(jsonb_build_object('id','atl-cp-'||g,'u','atl-un-'||u,'d',jsonb_build_object('name',nm,'kind',k,'vaccine',vc,'start',app.atl_d(s),'end',app.atl_d(s+45),'unit','atl-un-'||u,'target','Todos os colaboradores da unidade','responsible','atl-pf-k-enf1','doses',800,'reached',r)))) into vn
  from (values (1,'Vacinação contra influenza 2026','Vacinação','Influenza','BR001',-20,0),(2,'Campanha de conservação auditiva','Saúde','','BR004',-10,0),(3,'Ginástica laboral e ergonomia','Ergonomia','','BR010',-30,0)) v(g,nm,k,vc,u,s,r);
  select app.atl_load('vaccinations', jsonb_agg(jsonb_build_object('id','atl-vc-'||substr(p.id,5),'u',p.unit,'d',jsonb_build_object('campaign','atl-cp-1','employee',p.id,'vaccine','Influenza','date',app.atl_d(-15+p.ra%14),'dose','Dose única','applier','Enfermagem da unidade','lot','LOTE-FICT-26')))) into vn
  from atl_p p where p.code='BR001' and p.ra%10<3;
  tot:=tot||jsonb_build_object('vaccinations',vn);
  select app.atl_load('reports', jsonb_agg(jsonb_build_object('id','atl-rp-'||k||'-'||code,'u','atl-un-'||code,'d',jsonb_build_object('title',k||' '||name||' · versão '||case when det then '2026.2' else '2026.1' end||' (demonstrativo, sem validade legal)',
     'kind',k,'unit','atl-un-'||code,'author',case when k='PCMSO' then case when code='BR004' then 'atl-pf-k-med2' else 'atl-pf-k-med1' end else 'atl-pf-k-eng1' end,'issued',app.atl_d(-200+ord*9),'valid',case when code='BR007' and k='PGR' then app.atl_d(20) else app.atl_d(165+ord*9) end,
     'recommendations',case k when 'PGR' then 'Priorizar controles de engenharia para calor, ruído e fumos metálicos; revisar inventário a cada mudança de processo.' else 'Manter periodicidade de exames por GHE; reforçar audiometria e espirometria nos setores com exposição.' end)))) into vn
  from (select u.*, k from (select split_part(id,'-',3) code, data->>'name' name, (data->>'headcount')::int hc, split_part(id,'-',3) in ('BR001','BR002','BR003','BR004','BR010') det,
        row_number() over (order by id) ord from public.records where tenant_id=vT and entity='units') u cross join (values ('PGR'),('PCMSO'),('AET'),('LTCAT')) kk(k)) x where k in ('PGR','PCMSO') or det;
  tot:=tot||jsonb_build_object('reports',vn);

  -- EPI: 50 itens com CA demonstrativo
  drop table if exists atl_ppe;
  create temp table atl_ppe(c int, name text, cat text, lifed int, cost numeric);
  insert into atl_ppe values (1,'Capacete de segurança classe B com jugular','Cabeça',730,38),(2,'Capacete aluminizado para alta temperatura','Cabeça',365,290),(3,'Óculos de segurança incolor antiembaçante','Olhos e face',120,14),
   (4,'Óculos ampla visão para produtos químicos','Olhos e face',180,32),(5,'Protetor facial em policarbonato','Olhos e face',365,58),(6,'Protetor facial aluminizado (forno)','Olhos e face',365,240),
   (7,'Máscara de solda com escurecimento automático','Olhos e face',730,420),(8,'Protetor auricular de inserção (espuma)','Auditiva',15,1.2),(9,'Protetor auricular tipo plug silicone','Auditiva',90,6),
   (10,'Protetor auricular tipo concha','Auditiva',365,62),(11,'Respirador PFF2','Respiratória',7,4.5),(12,'Respirador PFF2 com válvula','Respiratória',7,7),(13,'Respirador semifacial com filtro P3','Respiratória',365,96),
   (14,'Filtro químico vapores orgânicos','Respiratória',60,48),(15,'Respirador facial inteiro','Respiratória',730,690),(16,'Máscara autônoma (resgate)','Respiratória',1825,6800),
   (17,'Luva de vaqueta','Mãos',30,18),(18,'Luva de raspa cano longo (solda)','Mãos',30,24),(19,'Luva nitrílica para produtos químicos','Mãos',15,11),(20,'Luva anticorte nível 5','Mãos',45,39),
   (21,'Luva isolante classe 2 (eletricista)','Mãos',180,520),(22,'Luva de proteção térmica (aluminizada)','Mãos',90,160),(23,'Luva antivibração','Mãos',60,85),(24,'Creme de proteção para pele','Mãos',30,22),
   (25,'Botina de segurança com biqueira composite','Pés',365,145),(26,'Botina de segurança para alta temperatura','Pés',365,310),(27,'Bota de PVC cano longo','Pés',180,55),(28,'Calçado isolante para eletricista','Pés',365,260),
   (29,'Perneira de raspa','Pernas',180,46),(30,'Perneira aluminizada','Pernas',365,210),(31,'Avental de raspa','Tronco',180,52),(32,'Avental de PVC para químicos','Tronco',120,40),
   (33,'Vestimenta aluminizada (capa e calça)','Corpo inteiro',730,1450),(34,'Vestimenta antichama ATPV 8 cal/cm²','Corpo inteiro',365,380),(35,'Vestimenta antichama ATPV 40 cal/cm² (arco)','Corpo inteiro',1095,2900),
   (36,'Macacão de proteção química tipo 4','Corpo inteiro',1,68),(37,'Jaqueta térmica para câmara fria','Corpo inteiro',730,320),(38,'Capa de chuva refletiva','Corpo inteiro',365,49),(39,'Colete refletivo','Corpo inteiro',365,22),
   (40,'Cinturão paraquedista com 5 pontos','Altura',1825,520),(41,'Talabarte duplo em Y com absorvedor','Altura',1825,380),(42,'Trava-quedas retrátil 6 m','Altura',1825,1350),(43,'Trava-quedas deslizante para corda','Altura',1825,410),
   (44,'Mosquetão de aço com trava automática','Altura',1825,58),(45,'Balaclava antichama','Cabeça',180,64),(46,'Touca árabe','Cabeça',180,19),(47,'Manga de raspa','Membros superiores',180,36),
   (48,'Detector pessoal de gás 4 gases','Respiratória',730,3200),(49,'Lanterna de capacete (atmosfera explosiva)','Cabeça',730,420),(50,'Protetor solar FPS 50','Pele',30,28);
  select app.atl_load('ppe', jsonb_agg(jsonb_build_object('id','atl-ppe-'||lpad(c::text,2,'0'),'d',jsonb_build_object('name',name,'ca','CA-DEMO-'||lpad((40000+c*137)::text,5,'0'),
     'caValid',case when c in (12,19) then app.atl_d(25) when c=31 then app.atl_d(-8) else app.atl_d(200+c*11) end,'manufacturer',(array['Protegaz Equipamentos (fictício)','SafeWork Indústria (fictício)','Escudo EPI (fictício)'])[1+c%3],
     'supplier','Distribuidora Atlas de EPI (fictícia)','stock',case when c in (11,20) then 40 else 300+(c*53)%900 end,'minStock',case when c in (11,20) then 120 else 80 end,'unitCost',cost,'lifeDays',lifed,'category',cat)))) into vn from atl_ppe;
  tot:=tot||jsonb_build_object('ppe',vn);
  -- fichas de entrega (amostra de 1 a cada 10 colaboradores, 2 itens) com confirmação de recebimento
  select app.atl_load('deliveries', jsonb_agg(jsonb_build_object('id','atl-dv-'||substr(p.id,5)||'-'||i,'u',p.unit,'d',jsonb_build_object('ppe','atl-ppe-'||lpad((case i when 1 then 25 else (array[1,3,8,17,11,20,34])[1+p.ra%7] end)::text,2,'0'),
     'employee',p.id,'qty',1+(i%2),'date',app.atl_d(-(p.ra%200)-i),'reason',case when p.ra%13=0 then 'Substituição' else 'Primeira entrega' end,'confirmed',true,'confirmation','Recebimento confirmado com assinatura eletrônica demonstrativa')))) into vn
  from atl_p p cross join generate_series(1,2) i where p.ra%20=0;
  tot:=tot||jsonb_build_object('deliveries',vn);
  return tot;
end $$;
revoke all on function app.atl_seed_a(), app.atl_people() from public, anon, authenticated;

select app.atl_seed_a();
