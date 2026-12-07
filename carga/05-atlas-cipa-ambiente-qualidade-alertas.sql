-- iNOVA QSSMA · Empresa demo Grupo Metalúrgico Atlas (fictícia) · arquivo 05 de 05
-- Colar inteiro no Supabase > SQL Editor e clicar em Run. Pode rodar de novo sem duplicar dados.
-- Pré-requisito: arquivo 04 já executado.

-- 0012 · Grupo Metalúrgico Atlas (fictício) · parte 4: CIPA/SIPAT, químicos, meio ambiente, emergência, patrimonial,
-- qualidade, ergonomia, portal, usuários demonstrativos e motor de notificações.

create or replace function app.atl_seed_d() returns jsonb language plpgsql security definer set search_path='' as $$
declare vT uuid := app.atl_t(); vn int; tot jsonb := '{}';
begin
  perform app.atl_people_ok();
  -- CIPA: 3 comissões completas (Tubarão, Monlevade, Mineração Azul)
  select app.atl_load('committees', jsonb_agg(jsonb_build_object('id','atl-cm-'||u,'u','atl-un-'||u,'d',jsonb_build_object('name','CIPA '||nm||' · gestão '||extract(year from current_date-200)||'/'||extract(year from current_date+165),'unit','atl-un-'||u,'start',app.atl_d(-200),'end',app.atl_d(165))))) into vn
  from (values ('BR001','Atlas Tubarão'),('BR004','Atlas Monlevade'),('BR010','Atlas Mineração Azul')) v(u,nm);
  select app.atl_load('cmembers', jsonb_agg(jsonb_build_object('id','atl-cmm-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('committee','atl-cm-'||u,
     'employee',case when u='BR001' and g=3 then 'atl-k-tst1' else coalesce((select id from atl_p where unit='atl-un-'||u and id like 'atl-e-%' and ok order by ra offset g*37 limit 1),(select id from atl_p where unit='atl-un-'||u and id like 'atl-e-%' order by ra offset g*7 limit 1)) end,
     'role',case g when 1 then 'Presidente' when 2 then 'Vice-presidente' when 3 then 'Secretário' else 'Membro' end,
     'origin',case when g in (1,4,5,6,7) then 'Empregador (indicado)' else 'Empregados (eleito)' end,'tenure',case when g<=8 then 'Titular' else 'Suplente' end)))) into vn
  from unnest(array['BR001','BR004','BR010']) u cross join generate_series(1,12) g;
  update public.records set data=data||'{"origin":"Empregados (eleito)"}' where tenant_id=vT and entity='cmembers' and data->>'role'='Vice-presidente';
  tot:=tot||jsonb_build_object('cmembers',vn);
  select app.atl_load('elections', jsonb_agg(jsonb_build_object('id','atl-el-'||u,'u','atl-un-'||u,'d',jsonb_build_object('title','Eleição CIPA '||u||' · gestão atual','unit','atl-un-'||u,'committee','atl-cm-'||u,
     'editalDate',app.atl_d(-290),'regStart',app.atl_d(-270),'regEnd',app.atl_d(-255),'regPlace','RH da unidade e aplicativo iNOVA','electionDate',app.atl_d(-230),'possessionDate',app.atl_d(-200),'seats',4,'alternates',4,
     'responsibles','Comissão eleitoral (fictícia)','status','Concluída')))) into vn from unnest(array['BR001','BR004','BR010']) u;
  select app.atl_load('elections', jsonb_build_array(jsonb_build_object('id','atl-el-BR002','u','atl-un-BR002','d',jsonb_build_object('title','Eleição CIPA Atlas Pecém · próxima gestão','unit','atl-un-BR002',
     'editalDate',app.atl_d(-10),'regStart',app.atl_d(-5),'regEnd',app.atl_d(8),'regPlace','Aplicativo iNOVA','electionDate',app.atl_d(25),'possessionDate',app.atl_d(40),'seats',3,'alternates',3,'status','Inscrições')))) into vn;
  select app.atl_load('candidates', jsonb_agg(jsonb_build_object('id','atl-cd-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('election','atl-el-'||u,
     'employee',coalesce((select data->>'employee' from public.records where id='atl-cmm-'||u||'-'||case g when 1 then 2 when 2 then 3 else g+5 end),(select id from atl_p where unit='atl-un-'||u order by ra offset g*53 limit 1)),'status','Homologado')))) into vn
  from (select * from unnest(array['BR001','BR004','BR010']) u cross join generate_series(1,7) g) x;
  select app.atl_load('candidates', jsonb_agg(jsonb_build_object('id','atl-cd-BR002-'||g,'u','atl-un-BR002','d',jsonb_build_object('election','atl-el-BR002','employee',(select id from atl_p where unit='atl-un-BR002' order by ra offset g*41 limit 1),'status',case when g<=3 then 'Aprovado pelo SST' else 'Inscrito' end)))) into vn from generate_series(1,5) g;
  select app.atl_load('votes', jsonb_agg(jsonb_build_object('id','atl-vt-'||u||'-'||g||'-'||ch,'u','atl-un-'||u,'d',jsonb_build_object('election','atl-el-'||u,'candidate','atl-cd-'||u||'-'||g,'channel',ch,'count',case ch when 'Aplicativo' then 40+((g*37)%90) else 10+((g*13)%30) end)))) into vn
  from unnest(array['BR001','BR004','BR010']) u cross join generate_series(1,7) g cross join unnest(array['Aplicativo','Urna física']) ch;
  select app.atl_load('votes', jsonb_agg(jsonb_build_object('id','atl-vt-'||u||'-branco','u','atl-un-'||u,'d',jsonb_build_object('election','atl-el-'||u,'channel','Aplicativo','count',17,'blank',true)))) into vn from unnest(array['BR001','BR004','BR010']) u;
  select app.atl_load('ballots', jsonb_agg(jsonb_build_object('id','atl-bl-'||substr(p.id,5),'u',p.unit,'d',jsonb_build_object('election','atl-el-'||p.code,'employee',p.id,'channel',case when p.ra%4=0 then 'Urna física' else 'Aplicativo' end,'at',app.atl_dt(-230,8+p.ra%9))))) into vn
  from atl_p p where p.code in ('BR001','BR004','BR010') and p.ra%3=0 and p.ra%9<>0;
  tot:=tot||jsonb_build_object('ballots',vn);
  select app.atl_load('cmeetings', jsonb_agg(jsonb_build_object('id','atl-mt-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('committee','atl-cm-'||u,'date',app.atl_d(-190+g*30),'time','14:00','place','Sala de reuniões da unidade','kind',case when g=4 then 'Extraordinária' else 'Ordinária' end,
     'status',case when -190+g*30 < 0 then 'Realizada' else 'Convocada' end,
     'agenda',(array['Posse e plano de trabalho anual','Análise de acidentes do mês e inspeções da CIPA','Campanha de prevenção de mãos','Análise extraordinária: acidente com afastamento','Preparação da SIPAT','Resultados das inspeções e pendências do plano de trabalho','Mapa de riscos e conservação auditiva','Avaliação do mandato'])[g],
     'minutes',case when -190+g*30 < 0 then 'Ata '||g||'/'||extract(year from current_date)||': discutidos os itens da pauta; encaminhamentos registrados no plano de ação da CIPA. Presença de 10 membros. (Documento fictício.)' end,
     'attendees',case when -190+g*30 < 0 then 9+g%3 end,
     'presence',(select jsonb_object_agg(m.data->>'employee',case when (g+mm)%7=0 then 'Falta' else 'Presente' end) from (select data, row_number() over (order by id) mm from public.records where tenant_id=vT and entity='cmembers' and data->>'committee'='atl-cm-'||u and data ? 'employee') m))))) into vn
  from unnest(array['BR001','BR004','BR010']) u cross join generate_series(1,8) g;
  tot:=tot||jsonb_build_object('cmeetings',vn);
  select app.atl_load('cipadocs', jsonb_agg(jsonb_build_object('id','atl-cdoc-'||u||'-'||k,'u','atl-un-'||u,'d',jsonb_build_object('title',t||' · CIPA '||u,'kind',t,'election','atl-el-'||u,'committee','atl-cm-'||u,'status','Assinado','content','Documento fictício gerado para demonstração.')))) into vn
  from unnest(array['BR001','BR004','BR010']) u cross join (values (1,'Edital de convocação'),(2,'Ata de eleição'),(3,'Ata de posse'),(4,'Calendário anual')) d(k,t);
  select app.atl_load('actions', jsonb_agg(jsonb_build_object('id','atl-ac-cipa-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',(array['Inspeção da CIPA nas rotas de fuga','Campanha de proteção das mãos','Revisar mapa de riscos do setor','Divulgar resultados da SIPAT','Instalar bebedouros na Aciaria'])[g],'origin','CIPA','kind','Melhoria','unit','atl-un-'||u,
     'owner',(select data->>'employee' from public.records where id='atl-cmm-'||u||'-'||(g+1)),'due',app.atl_d(-30+g*15),'priority','Média','status',case when g<=2 then 'Concluída' when g=3 then 'Em andamento' else 'Aberta' end,'srcEnt','cmeetings','srcId','atl-mt-'||u||'-'||g)))) into vn
  from unnest(array['BR001','BR004','BR010']) u cross join generate_series(1,5) g;
  -- SIPAT: 3 completas
  select app.atl_load('sipat', jsonb_agg(jsonb_build_object('id','atl-sp-'||u,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'theme',th,'unit','atl-un-'||u,'committee','atl-cm-'||u,'start',app.atl_d(s),'end',app.atl_d(s+4),
     'organizers','Comissão organizadora: CIPA, SESMT e RH da unidade (fictícios)','target',(select (data->>'headcount')::int from public.records where id='atl-un-'||u),'participants',pc,'evaluation',ev,
     'status',case when s+4<0 then 'Concluída' else 'Planejada' end,'notes','Fotos ilustrativas; não são registros reais do evento.')))) into vn
  from (values ('BR001','SIPAT Atlas Tubarão','Segurança em atividades críticas',-60,1460,4.6),('BR004','SIPAT Atlas Monlevade','Saúde, ergonomia e prevenção',-25,790,4.4),('BR010','SIPAT Atlas Mineração Azul','Segurança operacional e percepção de riscos',20,0,null)) v(u,t,th,s,pc,ev);
  select app.atl_load('sipatevents', jsonb_agg(jsonb_build_object('id','atl-se-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('sipat','atl-sp-'||u,'title',(array['Abertura: liderança e segurança','Palestra: bloqueio de energias perigosas','Oficina prática de resgate em altura','Palestra: saúde mental no trabalho em turnos','Teatro: percepção de riscos','Treinamento: uso de extintores','Campanha: conservação auditiva','Encerramento e premiação'])[g],
     'kind',(array['Palestra','Palestra','Atividade prática','Palestra','Campanha','Treinamento','Campanha','Palestra'])[g],'when',app.atl_dt(s+(g-1)/2, 8+(g%2)*6),'speaker',(array['Gerente da unidade','Engenharia de Segurança','Brigada de emergência','Psicóloga convidada (fictícia)','Grupo de teatro (fictício)','FireControl (fictícia)','Fonoaudióloga (fictícia)','Diretoria'])[g],
     'place','Auditório e área externa','group','Turmas A, B, C e D','registered',case when s<0 then 180+g*20 else 120+g*10 end,'present',case when s<0 then 150+g*18 end,'rating',case when s<0 then 4.2+(g%4)/10.0 end,'materials','Apresentação e lista de presença (demonstrativas)')))) into vn
  from (values ('BR001',-60),('BR004',-25),('BR010',20)) v(u,s) cross join generate_series(1,8) g;
  tot:=tot||jsonb_build_object('sipatevents',vn);

  -- Produtos químicos (32) com FDS demonstrativa e armazenamento
  select app.atl_load('storages', jsonb_agg(jsonb_build_object('id','atl-sg-'||u||'-'||k,'u','atl-un-'||u,'d',jsonb_build_object('name',nm||' · '||u,'unit','atl-un-'||u,'ventilated',k<>3,'containment',k<>4,'capacity',cap)))) into vn
  from unnest(array['BR001','BR002','BR003','BR004','BR010']) u cross join (values (1,'Almoxarifado de químicos','40 m³'),(2,'Depósito de óleos e graxas','25 m³'),(3,'Laboratório químico','2 m³'),(4,'Casa de química da ETE','15 m³'),(5,'Central de gases','30 cilindros')) v(k,nm,cap);
  drop table if exists atl_q;
  create temp table atl_q(c int, nm text, cas text, hz text, h text, sg int, comp text, pic text[], ppe int[], incomp text, uom text, qty int);
  insert into atl_q values
   (1,'Solvente desengraxante industrial','64742-47-8','Inflamável','H226, H304, H336',1,'Hidrocarbonetos alifáticos',array['GHS02','GHS07','GHS08'],'{19,3,14}','Oxidantes fortes','L',800),
   (2,'Desengraxante alcalino','1310-73-2','Base corrosiva','H290, H314',1,'Hidróxido de sódio < 10%',array['GHS05'],'{19,4,32}','Ácidos','L',600),
   (3,'Óleo hidráulico ISO VG 68','64742-54-7','Perigoso ao ambiente','H304, H412',2,'Óleo mineral parafínico',array['GHS08'],'{19}','Oxidantes fortes','L',5000),
   (4,'Óleo de engrenagem ISO VG 320','64742-65-0','Perigoso ao ambiente','H412',2,'Óleo mineral e aditivos',array['GHS09'],'{19}','Oxidantes fortes','L',3000),
   (5,'Graxa de lítio EP2','Mistura','Irritante','H317',2,'Sabão de lítio e óleo mineral',array['GHS07'],'{19}','Oxidantes','kg',900),
   (6,'Ácido clorídrico 33%','7647-01-0','Ácido corrosivo','H290, H314, H335',4,'Cloreto de hidrogênio em água',array['GHS05','GHS07'],'{4,19,32,13}','Bases, metais, hipoclorito','L',4000),
   (7,'Ácido sulfúrico 98%','7664-93-9','Ácido corrosivo','H314',4,'Ácido sulfúrico',array['GHS05'],'{4,19,32}','Bases, água em excesso, metais','L',2000),
   (8,'Hipoclorito de sódio 12%','7681-52-9','Oxidante','H290, H314, H400',4,'Hipoclorito de sódio',array['GHS05','GHS09'],'{4,19}','Ácidos e amônia','L',1500),
   (9,'Policloreto de alumínio (coagulante)','1327-41-9','Irritante','H290, H318',4,'PAC em solução',array['GHS05'],'{4,19}','Bases fortes','L',3000),
   (10,'Polímero floculante aniônico','Mistura','Irritante','H319',4,'Poliacrilamida',array['GHS07'],'{3,19}','Oxidantes','kg',500),
   (11,'Inibidor de corrosão para torres','Mistura','Tóxico','H302, H314',4,'Fosfonatos e zinco',array['GHS05','GHS06'],'{4,19,32}','Ácidos fortes','L',800),
   (12,'Biocida isotiazolinona','55965-84-9','Tóxico','H301, H314, H410',4,'Isotiazolinonas',array['GHS05','GHS06','GHS09'],'{4,19,13}','Oxidantes e aminas','L',300),
   (13,'Tinta epóxi industrial','Mistura','Inflamável','H226, H317, H412',1,'Resina epóxi e solventes',array['GHS02','GHS07'],'{12,19,3}','Oxidantes','L',400),
   (14,'Diluente para tintas (thinner)','Mistura','Inflamável','H225, H336',1,'Tolueno e xileno',array['GHS02','GHS07','GHS08'],'{14,19,3}','Oxidantes','L',350),
   (15,'Oxigênio industrial','7782-44-7','Oxidante','H270, H280',5,'Oxigênio',array['GHS03','GHS04'],'{3}','Inflamáveis, óleos e graxas','un',60),
   (16,'Acetileno','74-86-2','Gás sob pressão','H220, H280',5,'Acetileno dissolvido',array['GHS02','GHS04'],'{3}','Oxidantes, cobre','un',40),
   (17,'GLP industrial','68476-85-7','Gás sob pressão','H220, H280',5,'Propano e butano',array['GHS02','GHS04'],'{3}','Oxidantes','un',30),
   (18,'Nitrogênio','7727-37-9','Gás sob pressão','H280',5,'Nitrogênio',array['GHS04'],'{3}','Nenhuma relevante','un',80),
   (19,'Argônio','7440-37-1','Gás sob pressão','H280',5,'Argônio',array['GHS04'],'{3}','Nenhuma relevante','un',70),
   (20,'Ácido nítrico 65% (laboratório)','7697-37-2','Oxidante','H272, H290, H314',3,'Ácido nítrico',array['GHS03','GHS05'],'{4,19,32}','Inflamáveis, bases','L',20),
   (21,'Hidróxido de sódio 50%','1310-73-2','Base corrosiva','H290, H314',4,'Hidróxido de sódio',array['GHS05'],'{4,19,32}','Ácidos','L',2500),
   (22,'Reagente: ácido fluorídrico 40%','7664-39-3','Tóxico','H300, H310, H330, H314',3,'Fluoreto de hidrogênio',array['GHS05','GHS06'],'{4,19,32,15}','Vidro, bases, metais','L',5),
   (23,'Reagente: dicromato de potássio','7778-50-9','Tóxico','H272, H301, H340, H350',3,'Dicromato de potássio',array['GHS03','GHS06','GHS08','GHS09'],'{3,19,13}','Inflamáveis','kg',2),
   (24,'Detergente industrial neutro','Mistura','Irritante','H319',1,'Tensoativos',array['GHS07'],'{3,19}','Nenhuma relevante','L',1200),
   (25,'Fluido de corte semissintético','Mistura','Irritante','H315, H319, H412',2,'Óleo mineral emulsionável',array['GHS07'],'{19,3}','Oxidantes','L',900),
   (26,'Óleo diesel S10','68334-30-5','Inflamável','H226, H304, H315, H332, H351, H411',2,'Hidrocarbonetos',array['GHS02','GHS07','GHS08','GHS09'],'{19,3}','Oxidantes','L',30000),
   (27,'Zinco em lingotes (galvanização)','7440-66-6','Perigoso ao ambiente','H410',2,'Zinco metálico',array['GHS09'],'{22,6}','Ácidos (gera hidrogênio)','kg',50000),
   (28,'Ácido para decapagem (HCl regenerado)','7647-01-0','Ácido corrosivo','H290, H314, H335',4,'Ácido clorídrico',array['GHS05','GHS07'],'{4,19,32,13}','Bases e oxidantes','L',20000),
   (29,'Cal virgem','1305-78-8','Irritante','H315, H318, H335',1,'Óxido de cálcio',array['GHS05','GHS07'],'{4,11}','Ácidos e água','kg',80000),
   (30,'Reagente flotação (amina)','Mistura','Tóxico','H302, H314, H410',4,'Eteraminas',array['GHS05','GHS07','GHS09'],'{4,19,32}','Ácidos e oxidantes','L',6000),
   (31,'Querosene de limpeza','8008-20-6','Inflamável','H226, H304, H336',1,'Querosene',array['GHS02','GHS08'],'{19,3}','Oxidantes','L',300),
   (32,'Peróxido de hidrogênio 50%','7722-84-1','Oxidante','H271, H302, H314',1,'Peróxido de hidrogênio',array['GHS03','GHS05','GHS07'],'{4,19,32}','Inflamáveis, metais, matéria orgânica','L',200);
  select app.atl_load('chemicals', jsonb_agg(jsonb_build_object('id','atl-qm-'||q.c||'-'||u,'u','atl-un-'||u,'d',jsonb_build_object('name',q.nm,'cas',q.cas,'hazard',q.hz,'hStatements',q.h,'storage','atl-sg-'||u||'-'||q.sg,
     'qty',q.qty,'uom',q.uom,'sdsDate',app.atl_d(case when q.c in (12,23) then -1300 else -200-q.c*10 end),'manufacturer',(array['Química Atlântica (fictícia)','Petrolub (fictícia)','GasNorte (fictícia)'])[1+q.c%3],
     'composition',q.comp,'pictograms',to_jsonb(q.pic),'pStatements','P280, P305+P351+P338, P310','storageRule','Manter em local ventilado, sobre contenção e longe de incompatíveis.','incompatible',q.incomp,
     'ppeRequired',(select jsonb_agg('atl-ppe-'||lpad(i::text,2,'0')) from unnest(q.ppe) i),'handling','Manusear com ventilação e EPI indicado; não comer ou beber no local.','emergency','Em contato com a pele, lavar com água por 15 min; acionar a brigada em caso de vazamento.',
     'disposal','Destinar como resíduo Classe I via EcoAmbiental (fictícia).','responsible',case when u='BR001' then 'atl-k-amb1' else (select id from atl_p where unit='atl-un-'||u and jr='atl-jr-30' limit 1) end,'revision','Rev. '||(1+q.c%4),
     'sdsNote','FDS demonstrativa elaborada para treinamento: não é documento oficial do fabricante.','sectors',(select jsonb_agg(id) from (select id from atl_s where unit='atl-un-'||u order by rn offset q.c%10 limit 2) z),
     'history','Entrada inicial de estoque e consumo mensal registrados (fictícios).')))) into vn
  from atl_q q cross join unnest(array['BR001','BR003','BR010']) u where (u='BR001') or (u='BR003' and q.c in (1,2,6,7,13,14,15,16,24,27,28,32)) or (u='BR010' and q.c in (3,4,5,9,10,26,29,30,6,21));
  tot:=tot||jsonb_build_object('chemicals',vn);
  -- cenário de incompatibilidade: peróxido (oxidante) junto de solventes em Vega
  update public.records set data=jsonb_set(data,'{storage}','"atl-sg-BR003-1"') where id='atl-qm-32-BR003';

  -- Meio ambiente
  select app.atl_load('envlicenses', jsonb_agg(jsonb_build_object('id','atl-lc-'||split_part(id,'-',3),'u',id,'d',jsonb_build_object('title','Licença de Operação · '||(data->>'name'),'kind','Licença de operação','unit',id,'number','LO-FICT-'||split_part(id,'-',3),
     'agency','Órgão ambiental estadual (fictício)','issued',app.atl_d(-700),'valid',case when split_part(id,'-',3)='BR006' then app.atl_d(70) when split_part(id,'-',3)='BR009' then app.atl_d(-15) else app.atl_d(400+length(id)*10) end,
     'owner',case when split_part(id,'-',3)='BR001' then 'atl-k-amb1' else 'atl-k-amb2' end,'status',case when split_part(id,'-',3)='BR009' then 'Em renovação' when split_part(id,'-',3)='BR006' then 'Em renovação' else 'Vigente' end)))) into vn
  from public.records where tenant_id=vT and entity='units';
  select app.atl_load('envlicenses', jsonb_agg(jsonb_build_object('id','atl-lcc-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'kind','Condicionante','unit','atl-un-'||u,'parent','atl-lc-'||u,'requirement',t,'valid',app.atl_d(d),'owner',case when u='BR001' then 'atl-k-amb1' else 'atl-k-amb2' end,
     'status',case when d<0 then 'Pendente' when g=1 then 'Atendida' else 'Vigente' end)))) into vn
  from (values ('BR001',1,'Relatório semestral de automonitoramento de emissões',30),('BR001',2,'Monitoramento trimestral de efluentes da ETE',-5),('BR001',3,'Programa de controle de material particulado no pátio',120),
     ('BR002',1,'Relatório anual de resíduos sólidos',60),('BR004',1,'Monitoramento de ruído ambiental no entorno',15),('BR010',1,'Relatório de estabilidade da barragem (fictício)',45),('BR010',2,'Monitoramento de águas subterrâneas',-10),('BR003',1,'Plano de gerenciamento de resíduos',90)) v(u,g,t,d);
  select app.atl_load('envaspects', jsonb_agg(jsonb_build_object('id','atl-ea-'||g,'u','atl-un-'||u,'d',jsonb_build_object('aspect',a,'impact',i,'unit','atl-un-'||u,'sector',app.atl_sec(u,s),'activity',s,'condition','Normal','significance',sg,'control',c,'legal','Condicionantes da LO (fictícias)','status','Ativo')))) into vn
  from (values (1,'BR001','Aciaria','Emissão de material particulado','Alteração da qualidade do ar','Alta','Despoeiramento secundário e monitoramento contínuo'),(2,'BR001','Coqueria','Emissão de gases de coqueria','Alteração da qualidade do ar','Alta','Queima em flare e monitoramento'),
     (3,'BR001','ETE','Geração de efluente industrial','Contaminação de corpo hídrico','Alta','Tratamento na ETE e monitoramento'),(4,'BR001','Pátio de carvão','Arraste eólico de poeira','Incômodo à comunidade','Média','Aspersão e barreira de vento'),
     (5,'BR003','Galvanização','Geração de borra de zinco','Contaminação do solo','Média','Armazenamento coberto e destinação licenciada'),(6,'BR003','Decapagem','Geração de ácido exausto','Contaminação do solo e água','Alta','Regeneração de ácido'),
     (7,'BR010','Barragem de rejeitos','Disposição de rejeitos','Risco de rompimento e contaminação','Alta','Monitoramento geotécnico e inspeções'),(8,'BR010','Lavra','Supressão de vegetação','Perda de habitat','Média','Programa de recuperação de áreas degradadas'),
     (9,'BR004','Aciaria','Consumo de energia elétrica','Esgotamento de recursos','Média','Gestão de energia e metas'),(10,'BR002','Porto','Derramamento de óleo no píer','Contaminação marinha','Alta','Kit de emergência e barreiras de contenção'),
     (11,'BR001','Laminação a quente','Consumo de água de resfriamento','Esgotamento de recursos hídricos','Média','Recirculação em torres'),(12,'BR010','Correias transportadoras','Ruído no entorno','Incômodo à comunidade','Baixa','Enclausuramento parcial')) v(g,u,s,a,i,sg,c);
  select app.atl_load('envwaste', jsonb_agg(jsonb_build_object('id','atl-rs-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('description',d,'class',c,'unit','atl-un-'||u,'qty',q*(1+g%3),'uom','t','destination',dst,'carrier','atl-ct-10','mtr','MTR-FICT-'||u||'-'||lpad((g*37)::text,4,'0'),
     'date',app.atl_d(-g*9),'status',case when g=1 then 'Armazenado' when g=2 then 'Em transporte' else 'Destinado' end)))) into vn
  from unnest(array['BR001','BR002','BR003','BR004','BR010']) u cross join (values (1,'Escória de aciaria','Classe IIA · não inerte',800,'Coprocessamento e pavimentação (fictício)'),(2,'Óleo lubrificante usado','Classe I · perigoso',4,'Rerrefino licenciado (fictício)'),
     (3,'Borra oleosa','Classe I · perigoso',6,'Aterro Classe I (fictício)'),(4,'Sucata metálica','Classe IIB · inerte',120,'Reciclagem interna'),(5,'Lodo da ETE','Classe IIA · não inerte',30,'Aterro licenciado (fictício)'),(6,'Resíduo de EPI contaminado','Classe I · perigoso',1,'Incineração (fictício)')) v(g,d,c,q,dst);
  select app.atl_load('envmonitor', jsonb_agg(jsonb_build_object('id','atl-mo-'||u||'-'||k||'-'||m,'u','atl-un-'||u,'d',jsonb_build_object('kind',kd,'parameter',par,'unit','atl-un-'||u,'point',pt,'month',to_char(current_date-make_interval(months=>m),'YYYY-MM'),
     'value',round((base*(0.85+((abs(hashtext(u||k||m))%30)/100.0)))::numeric,2),'limit',lim,'uom',uom,
     'result',case when lim is not null and base*(0.85+((abs(hashtext(u||k||m))%30)/100.0))>lim then 'Não conforme' when lim is not null and base*(0.85+((abs(hashtext(u||k||m))%30)/100.0))>lim*0.9 then 'Atenção' else 'Conforme' end,'lab','Laboratório acreditado (fictício)')))) into vn
  from unnest(array['BR001','BR004','BR010']) u cross join generate_series(0,5) m
  cross join (values (1,'Efluentes','DQO','Saída da ETE',95,150,'mg/L'),(2,'Emissões atmosféricas','Material particulado','Chaminé do despoeiramento',38,50,'mg/Nm³'),(3,'Água (consumo)','Captação de água nova','Hidrômetro geral',380000,null,'m³'),(4,'Energia (consumo)','Energia elétrica','Medição da concessionária',62000,null,'MWh')) v(k,kd,par,pt,base,lim,uom);
  tot:=tot||jsonb_build_object('envmonitor',vn);
  select app.atl_load('envocc', jsonb_agg(jsonb_build_object('id','atl-eo-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'kind',k,'unit','atl-un-'||u,'date',app.atl_d(d),'severity',sv,'description','Ocorrência ambiental fictícia para demonstração.','containment','Contenção com kit de emergência e comunicação ao órgão ambiental quando aplicável.',
     'status',case when d>-10 then 'Em tratamento' else 'Encerrada' end)))) into vn
  from (values (1,'BR001','Vazamento de óleo hidráulico na Laminação','Vazamento',-4,'Média'),(2,'BR001','Emissão visível fora do padrão na Aciaria','Emissão fora do padrão',-20,'Alta'),(3,'BR010','Turbidez elevada na drenagem da mina','Outro',-8,'Média'),
     (4,'BR002','Reclamação de poeira da comunidade','Reclamação de comunidade',-35,'Baixa'),(5,'BR003','Derramamento de ácido na Decapagem (contido)','Derramamento',-50,'Alta'),(6,'BR004','Disposição irregular de resíduo em caçamba','Disposição irregular',-12,'Baixa')) v(g,u,t,k,d,sv);
  select app.atl_load('actions', jsonb_agg(jsonb_build_object('id','atl-ac-env-'||substr(id,8),'u',unit_id,'d',jsonb_build_object('title','Ação corretiva ambiental: '||(data->>'title'),'origin','Não conformidade','kind','Corretiva','unit',unit_id,'owner',case when unit_id='atl-un-BR001' then 'atl-k-amb1' else 'atl-k-amb2' end,
     'due',app.atl_d(20),'priority','Alta','status',case when data->>'status'='Encerrada' then 'Concluída' else 'Em andamento' end,'srcEnt','envocc','srcId',id)))) into vn
  from public.records where tenant_id=vT and entity='envocc';

  -- Brigada e emergência
  select app.atl_load('brigadists', jsonb_agg(jsonb_build_object('id','atl-bg-'||substr(p.id,5),'u',p.unit,'d',jsonb_build_object('employee',p.id,'unit',p.unit,'leader',p.id='atl-k-brig1','certValid',app.atl_d(case when p.ra%17=0 then 20 else 120+p.ra%200 end),'shift',(array['A','B','C','Administrativo'])[1+p.ra%4])))) into vn
  from atl_p p where p.jr='atl-jr-33' or (p.ra%61=0 and p.jr in ('atl-jr-02','atl-jr-03','atl-jr-12','atl-jr-13'));
  tot:=tot||jsonb_build_object('brigadists',vn);
  select app.atl_load('fireeq', jsonb_agg(jsonb_build_object('id','atl-fe-'||split_part(u.id,'-',3)||'-'||g,'u',u.id,'d',jsonb_build_object('code',(array['EXT','EXT','EXT','HID','ALM','ILU','SIN'])[1+g%7]||'-'||split_part(u.id,'-',3)||'-'||lpad(g::text,3,'0'),
     'kind',(array['Extintor','Extintor','Extintor','Hidrante','Alarme','Iluminação de emergência','Sinalização'])[1+g%7],'unit',u.id,'location',(select name from atl_s where unit=u.id order by rn offset g%20 limit 1),
     'nextInspection',app.atl_d(case when g%23=0 then -3 else 5+(g*11)%170 end),'nextMaintenance',app.atl_d(60+(g*13)%300),'status',case when g%29=0 then 'Não conforme' else 'Conforme' end)))) into vn
  from public.records u cross join generate_series(1,24) g where u.tenant_id=vT and u.entity='units';
  select app.atl_load('emplans', jsonb_agg(jsonb_build_object('id','atl-pe-'||split_part(id,'-',3),'u',id,'d',jsonb_build_object('title','Plano de atendimento a emergências · '||(data->>'name'),'unit',id,'meetingPoint','Ponto de encontro principal: estacionamento da portaria 1','revision',app.atl_d(-150),'nextRevision',app.atl_d(case when split_part(id,'-',3)='BR008' then 10 else 215 end))))) into vn
  from public.records where tenant_id=vT and entity='units';
  select app.atl_load('drills', jsonb_agg(jsonb_build_object('id','atl-sm-'||g,'u','atl-un-'||u,'d',jsonb_build_object('unit','atl-un-'||u,'date',app.atl_d(d),'scenario',sc,'evacTime',ev,'participants',pa,
     'evaluation',av,'observations','Observadores posicionados nos pontos críticos; cronometragem por setor.','improvement',pm)))) into vn
  from (values (1,'BR001',-45,'Vazamento de gás de coqueria com evacuação da área',11,420,'Bom. Evacuação dentro da meta (12 min). Rádio do turno C falhou.','Trocar baterias dos rádios; reforçar ponto de encontro 3.'),
     (2,'BR004',-80,'Incêndio em painel elétrico da Laminação',8,260,'Satisfatório. Brigada chegou em 4 min.','Sinalizar melhor o acesso ao hidrante H-12.'),
     (3,'BR010',-30,'Resgate em espaço confinado (silo) e atendimento de vítima',15,120,'Bom. Resgate concluído em 15 min com tripé.','Treinar mais 2 equipes de resgate por turno.'),
     (4,'BR002',-120,'Abandono de área por incêndio no porto',9,300,'Satisfatório.','Revisar rota de fuga do píer.')) v(g,u,d,sc,ev,pa,av,pm);
  select app.atl_load('epc', jsonb_agg(jsonb_build_object('id','atl-epc-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('name',(array['Lava-olhos e chuveiro de emergência','Sistema de exaustão localizada','Guarda-corpo móvel','Cortina de proteção de solda'])[g],'unit','atl-un-'||u,'location',(select name from atl_s where unit='atl-un-'||u order by rn offset g*3 limit 1),'nextInspection',app.atl_d(10+g*30),'status',case when g=3 and u='BR002' then 'Em manutenção' else 'Operante' end)))) into vn
  from unnest(array['BR001','BR002','BR003','BR004','BR010']) u cross join generate_series(1,4) g;

  -- Segurança patrimonial
  select app.atl_load('posts', jsonb_agg(jsonb_build_object('id','atl-po-'||split_part(id,'-',3)||'-'||g,'u',id,'d',jsonb_build_object('name',(array['Portaria 1 (principal)','Portaria 2 (cargas)','Central de monitoramento'])[g],'unit',id,'shift','24 h (4 turmas)','staff',case g when 3 then 2 else 3 end)))) into vn
  from public.records cross join generate_series(1,3) g where tenant_id=vT and entity='units';
  select app.atl_load('rounds', jsonb_agg(jsonb_build_object('id','atl-ro-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('post','atl-po-'||u||'-3','when',app.atl_dt(-(g/4), (g*6)%24),'guard','Vigilante do turno (Prime Facilities, fictício)','checkpoints',12,'anomalies',case when g%9=0 then 'Portão da área de sucata encontrado aberto; fechado e comunicado.' end)))) into vn
  from unnest(array['BR001','BR002','BR004','BR010']) u cross join generate_series(0,27) g;
  select app.atl_load('secocc', jsonb_agg(jsonb_build_object('id','atl-so-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'kind',k,'unit','atl-un-'||u,'when',app.atl_dt(d,3+g),'status',case when d>-7 then 'Em apuração' else 'Encerrada' end,'description','Ocorrência patrimonial fictícia.')))) into vn
  from (values (1,'BR001','Tentativa de furto de cabos de cobre','Furto',-3),(2,'BR001','Acesso indevido à subestação','Acesso indevido',-15),(3,'BR002','Alarme de cerca no pátio','Alarme',-1),(4,'BR004','Dano a cancela da portaria 2','Dano ao patrimônio',-40),(5,'BR010','Invasão de área da barragem','Invasão',-25),(6,'BR003','Crachá de terceiro usado por outra pessoa','Acesso indevido',-9)) v(g,u,t,k,d);
  select app.atl_load('visitors', jsonb_agg(jsonb_build_object('id','atl-vi-'||g,'u','atl-un-'||u,'d',jsonb_build_object('name',(array['Visitante comercial','Auditor externo','Fornecedor de peças','Consultor ambiental','Técnico de fabricante'])[1+g%5]||' '||g||' (fictício)','document','VIS-FICT-'||lpad(g::text,4,'0'),'unit','atl-un-'||u,
     'host',case when u='BR001' then 'atl-k-gm-BR001' else 'atl-k-gm-'||u end,'in',app.atl_dt(-(g/5),8+g%6),'out',case when g<4 then null else app.atl_dt(-(g/5),12+g%6) end,'vehicle',case when g%3=0 then 'FIC-'||lpad(g::text,4,'0') end)))) into vn
  from (select g,(array['BR001','BR001','BR002','BR004','BR010'])[1+g%5] u from generate_series(1,40) g) x;
  select app.atl_load('gatelog', jsonb_agg(x)) into vn from (
    select jsonb_build_object('id','atl-gl-cw-'||substr(w.id,8)||'-'||k,'u',w.unit_id,'d',jsonb_build_object('person',w.data->>'name','kind','Terceiro','cworker',w.id,'unit',w.unit_id,'gate',replace(w.unit_id,'atl-un-','atl-po-')||'-1','dir',case k when 1 then 'Entrada' else 'Saída' end,
      'at',app.atl_dt(-(abs(hashtext(w.id))%3), case k when 1 then 7 else 17 end),'badge','CR-'||substr(w.id,8),'result',case when w.data->>'status'='Liberado' then 'Liberado' else 'Bloqueado' end,
      'reason',case when w.data->>'status'<>'Liberado' then 'Acesso negado: '||case when w.data->>'integration' is null then 'sem integração de segurança' when (w.data->>'asoValid')::date<current_date then 'ASO vencido' else 'empresa bloqueada' end end)) x
    from public.records w cross join generate_series(1,2) k where w.tenant_id=vT and w.entity='cworkers' and w.unit_id='atl-un-BR001' and (k=1 or w.data->>'status'='Liberado') and abs(hashtext(w.id))%3=0
    union all
    select jsonb_build_object('id','atl-gl-e-'||substr(p.id,5),'u',p.unit,'d',jsonb_build_object('person',p.name,'kind','Colaborador','employee',p.id,'unit',p.unit,'gate',replace(p.unit,'atl-un-','atl-po-')||'-1','dir','Entrada','at',app.atl_dt(0,6+p.ra%3),'badge','CR-'||substr(p.id,7),'result','Liberado'))
    from atl_p p where p.code='BR001' and p.ra%25=0) z;
  tot:=tot||jsonb_build_object('gatelog',vn);

  -- Qualidade, auditorias, NCs (Qualidade, Segurança, Meio Ambiente) e documentos
  select app.atl_load('audits', jsonb_agg(jsonb_build_object('id','atl-au-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'kind',k,'unit','atl-un-'||u,'auditor',a,'date',app.atl_d(d),'scope',t,'status',case when d>0 then 'Planejada' when d>-5 then 'Em execução' else 'Concluída' end,'score',case when d<=-5 then sc end)))) into vn
  from (values (1,'BR001','Auditoria interna ISO 45001 (referência)','Interna','Auditoria corporativa QSSMA',-40,86),(2,'BR001','Auditoria de certificação ISO 9001 (referência)','Certificação','Organismo certificador (fictício)',-90,92),
     (3,'BR004','Auditoria legal NR-12','Legal','Engenharia corporativa',-25,74),(4,'BR010','Auditoria de barragem e geotecnia','Externa','Consultoria (fictícia)',-60,81),(5,'BR002','Auditoria interna ISO 14001 (referência)','Interna','Auditoria corporativa QSSMA',-15,88),
     (6,'BR003','Auditoria de produto (galvanização)','Interna','Qualidade corporativa',-8,90),(7,'BR005','Auditoria interna de SST','Interna','Auditoria corporativa QSSMA',10,null),(8,'AR001','Auditoria corporativa LATAM','Interna','Auditoria corporativa QSSMA',25,null)) v(g,u,t,k,a,d,sc);
  select app.atl_load('ncs', jsonb_agg(jsonb_build_object('id','atl-nc-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'audit','atl-au-'||au,'unit','atl-un-'||u,'criticality',cr,'requirement',rq,'cause','Causa analisada pela área (fictícia).','status',st,'date',app.atl_d(-g*4),'domain',dm,
     'owner',(select mgr from atl_s where unit='atl-un-'||u order by rn offset g limit 1),'due',app.atl_d(30-g*5))))) into vn
  from (values (1,'BR001',1,'Matriz de treinamentos desatualizada na Aciaria','Média','ISO 45001 7.2','Em tratamento','Segurança'),(2,'BR001',1,'Plano de emergência sem revisão após mudança de layout','Alta','ISO 45001 8.2','Aberta','Segurança'),
     (3,'BR001',2,'Calibração de micrômetro vencida na inspeção final','Média','ISO 9001 7.1.5','Encerrada','Qualidade'),(4,'BR001',2,'Rastreabilidade de bobina incompleta','Alta','ISO 9001 8.5.2','Em tratamento','Qualidade'),
     (5,'BR004',3,'Laminador sem proteção fixa na transmissão','Crítica','NR-12 item 12.5','Aberta','Segurança'),(6,'BR004',3,'Prensa sem relé de segurança monitorado','Alta','NR-12 item 12.4','Em tratamento','Segurança'),
     (7,'BR010',4,'Piezômetro sem leitura no prazo','Alta','Plano de monitoramento','Em tratamento','Meio Ambiente'),(8,'BR002',5,'Resíduo Classe I armazenado sem cobertura','Média','ISO 14001 8.1','Encerrada','Meio Ambiente'),
     (9,'BR002',5,'Ausência de kit de derrame no porto','Média','ISO 14001 8.2','Aberta','Meio Ambiente'),(10,'BR003',6,'Espessura de zinco abaixo da especificação em lote','Alta','Especificação do cliente','Em tratamento','Qualidade'),
     (11,'BR003',6,'Instrução de trabalho do pote de zinco desatualizada','Baixa','ISO 9001 7.5','Encerrada','Qualidade'),(12,'BR001',1,'Inspeções de andaimes sem registro','Média','NR-18','Reaberta','Segurança')) v(g,u,au,t,cr,rq,st,dm);
  select app.atl_load('actions', jsonb_agg(jsonb_build_object('id','atl-ac-nc-'||substr(id,8),'u',unit_id,'d',jsonb_build_object('title','Tratar NC: '||(data->>'title'),'origin',case when data->>'audit' is not null then 'Auditoria' else 'Não conformidade' end,'kind','Corretiva','unit',unit_id,'owner',data->>'owner',
     'due',data->>'due','priority',case data->>'criticality' when 'Crítica' then 'Crítica' when 'Alta' then 'Alta' else 'Média' end,'status',case data->>'status' when 'Encerrada' then 'Eficácia validada' when 'Aberta' then 'Aberta' else 'Em andamento' end,'srcEnt','ncs','srcId',id)))) into vn
  from public.records where tenant_id=vT and entity='ncs';
  select app.atl_load('documents', jsonb_agg(jsonb_build_object('id','atl-dc-'||g,'u',case when u is null then null else 'atl-un-'||u end,'d',jsonb_build_object('title',t,'kind',k,'code',c,'version','Rev. '||(1+g%4),'unit',case when u is null then null else 'atl-un-'||u end,'owner',o,'approval',ap,'valid',app.atl_d(v),'link','Documento demonstrativo (sem validade legal)')))) into vn
  from (values (1,null,'Política corporativa de QSSMA do Grupo Atlas','Política','POL-QSSMA-001','atl-k-dirq','Aprovado',300),(2,null,'Padrão corporativo de Permissão de Trabalho','Procedimento','PAD-SEG-010','atl-k-dirq','Aprovado',200),
     (3,null,'Padrão corporativo de bloqueio de energias (LOTO)','Procedimento','PAD-SEG-011','atl-k-dirq','Aprovado',25),(4,'BR001','Procedimento de trabalho em altura · Tubarão','Procedimento','PRO-BR001-035','atl-k-eng1','Aprovado',180),
     (5,'BR001','Instrução de trabalho: troca de cilindros da laminação','Instrução de trabalho','IT-BR001-LAM-07','atl-k-prod1','Em revisão',90),(6,'BR001','Plano de resposta a emergências · Tubarão','Procedimento','PRE-BR001','atl-k-brig1','Aprovado',15),
     (7,'BR004','Procedimento de espaço confinado · Monlevade','Procedimento','PRO-BR004-033','atl-k-eng3','Aprovado',220),(8,'BR010','Plano de ação de emergência da barragem (fictício)','Procedimento','PAE-BR010','atl-k-eng4','Aprovado',120),
     (9,null,'Formulário de inspeção de área','Formulário','FOR-SEG-001','atl-k-assist','Aprovado',400),(10,'BR003','Procedimento de manuseio de ácidos · Vega','Procedimento','PRO-BR003-QUI','atl-k-eng5','Rascunho',300)) v(g,u,t,k,c,o,ap,v);

  -- Ergonomia (AEP/AET) ligada a postos
  select app.atl_load('ergo', jsonb_agg(jsonb_build_object('id','atl-eg-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',kd||' · '||t,'kind',kd,'unit','atl-un-'||u,'sector',app.atl_sec(u,s),
     'workstation',(select id from public.records where tenant_id=vT and entity='workstations' and data->>'sector'=app.atl_sec(u,s) limit 1),'jobrole','atl-jr-'||lpad(jr::text,2,'0'),'date',app.atl_d(-g*20),'evaluator','atl-k-eng1',
     'method',case kd when 'AET' then 'Análise ergonômica do trabalho com entrevistas e observação' else 'Avaliação preliminar (checklist e RULA)' end,'findings',f,'risk',r,'recommendations',rc,
     'status',case when g<=4 then 'Concluída' else 'Plano em andamento' end,'nextReview',app.atl_d(300-g*20))))) into vn
  from (values (1,'BR001','Pátio de bobinas','Operador de ponte rolante',10,'AET','Postura sentada prolongada na cabine e rotação de pescoço','Moderado','Cadeira com ajuste lombar e espelhos de visão'),
     (2,'BR002','Alto-forno','Operador de alto-forno',6,'AEP','Exposição a calor com esforço físico em corridas','Alto','Rodízio de tarefas e pausas climatizadas'),
     (3,'BR001','Laboratório químico','Trabalhador de laboratório',40,'AEP','Bancadas com altura fixa e pipetagem repetitiva','Moderado','Bancadas reguláveis e pipetas eletrônicas'),
     (4,'BR003','Movimentação interna','Operador de empilhadeira',11,'AEP','Vibração de corpo inteiro e torção do tronco','Moderado','Manutenção do assento e espelhos'),
     (5,'BR001','Oficina mecânica','Técnico de manutenção',12,'AET','Levantamento manual de peças acima de 20 kg','Alto','Talhas e dispositivos de içamento auxiliares'),
     (6,'BR001','Recursos Humanos','Trabalhador administrativo',34,'AEP','Uso prolongado de computador','Baixo','Suporte de monitor e pausas'),
     (7,'BR004','Expedição de produtos','Operador de expedição',20,'AEP','Movimentos repetitivos na amarração de feixes','Moderado','Ferramenta de amarração pneumática')) v(g,u,s,t,jr,kd,f,r,rc);
  update public.records set unit_id='atl-un-BR001', data=jsonb_set(data,'{sector}',to_jsonb(coalesce(app.atl_sec('BR001','Qualidade'),''))) where id='atl-eg-3' and data->>'sector' is null;

  -- Gestão: mudanças, metas, requisitos legais
  select app.atl_load('changes', jsonb_agg(jsonb_build_object('id','atl-mu-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'unit','atl-un-'||u,'date',app.atl_d(d),'riskReviewed',g<>3,'description',t||'. Avaliação de riscos e atualização do PGR vinculadas.','status',st)))) into vn
  from (values (1,'BR001','Novo forno panela na Aciaria',-60,'Implementada'),(2,'BR001','Troca do sistema de automação da Laminação',-10,'Aprovada'),(3,'BR003','Nova linha de corte transversal',5,'Proposta'),(4,'BR010','Alteamento da barragem (projeto fictício)',-120,'Implementada'),(5,'BR004','Mudança de turno para 4 turmas',-30,'Implementada'),(6,'BR002','Novo píer de carregamento',20,'Proposta')) v(g,u,t,d,st);
  select app.atl_load('goals', jsonb_agg(jsonb_build_object('id','atl-mt-g'||g,'d',jsonb_build_object('title',t,'indicator',i,'target',tg,'current',cu,'year',extract(year from current_date)::int,'owner','atl-k-dirq','status',st)))) into vn
  from (values (1,'Reduzir taxa de frequência (TF) corporativa','TF com afastamento',0.8,0.39,'No prazo'),(2,'Zero acidente fatal','Fatalidades',0,0,'No prazo'),(3,'Inspeções planejadas realizadas','% realizadas',95,91,'Em risco'),(4,'Matriz de treinamentos atendida','% matriz',95,93,'Em risco'),(5,'Terceiros com documentação em dia','% conformidade',98,88,'Em risco')) v(g,t,i,tg,cu,st);
  select app.atl_load('requirements', jsonb_agg(jsonb_build_object('id','atl-rq-'||split_part(u.id,'-',3)||'-'||n.c,'u',u.id,'d',jsonb_build_object('nr','atl-nr'||n.c,'item','Requisitos gerais da NR-'||n.c,'unit',u.id,'applicability','Aplicável',
     'status',case when abs(hashtext(u.id||n.c))%10<7 then 'Conforme' when abs(hashtext(u.id||n.c))%10<9 then 'Parcial' else 'Não conforme' end,'evidence','Evidências registradas nos módulos do iNOVA (demonstração).','owner','atl-k-gm-'||split_part(u.id,'-',3),'due',app.atl_d(60))))) into vn
  from public.records u cross join (values ('01'),('05'),('06'),('07'),('10'),('11'),('12'),('13'),('17'),('20'),('23'),('26'),('33'),('35')) n(c) where u.tenant_id=vT and u.entity='units';
  tot:=tot||jsonb_build_object('requirements',vn);

  -- Portal: solicitações com SLA, protocolo e histórico
  select app.atl_load('slarules', jsonb_agg(jsonb_build_object('id','atl-sla-'||g,'d',jsonb_build_object('type',t,'priority',p,'hours',h)))) into vn
  from (values (1,'Solicitação de EPI','Média',24),(2,'Agendamento de exame','Média',72),(3,'Abertura de PT','Alta',8),(4,'Comunicação de risco','Alta',24),(5,'Solicitação de treinamento','Baixa',240),(6,'Cadastro de terceiro','Média',72)) v(g,t,p,h);
  select app.atl_load('requests', jsonb_agg(jsonb_build_object('id','atl-rq-'||g,'u','atl-un-'||u,'d',jsonb_build_object('title',t,'type',tp,'priority',pr,'unit','atl-un-'||u,'employee',(select id from atl_p where unit='atl-un-'||u order by ra offset g*29 limit 1),
     'requester',(array['atl-us-colab','atl-us-prod','atl-us-rh','atl-us-terc','atl-us-comp'])[1+g%5],'assignee',case when tp in ('Agendamento de exame') then 'atl-us-enf' when tp='Solicitação de EPI' then 'atl-us-assist' else 'atl-us-tst' end,
     'due',app.atl_dt(case when g%6=0 then -2 else 3+g%5 end,17),'status',st,'protocol','ATL-'||extract(year from current_date)||'-'||lpad((1000+g)::text,5,'0'),
     'details','Solicitação aberta pelo portal (fictícia).','history',jsonb_build_array(jsonb_build_object('at',app.atl_d(-3)||'T09:00','to','Aberto','by','Solicitante'),jsonb_build_object('at',app.atl_d(-2)||'T10:00','to',st,'by','Responsável'))))) ) into vn
  from (values (1,'BR001','Solicito protetor auricular tipo concha','Solicitação de EPI','Média','Concluído'),(2,'BR001','Agendar exame periódico','Agendamento de exame','Média','Em andamento'),(3,'BR001','PT para troca de telhas da oficina','Abertura de PT','Alta','Aguardando aprovação'),
     (4,'BR001','Condição insegura: guarda-corpo solto na Laminação','Comunicação de risco','Alta','Em análise'),(5,'BR004','Inscrição em NR-35','Solicitação de treinamento','Baixa','Aguardando aprovação'),(6,'BR001','Integração de 12 terceiros da MontaSteel','Cadastro de terceiro','Média','Aguardando informação'),
     (7,'BR002','Luvas anticorte para equipe de acabamento','Solicitação de EPI','Média','Aberto'),(8,'BR010','Análise de risco para nova atividade na correia','Análise de risco','Alta','Em andamento'),(9,'BR001','Inspeção na área de armazenagem de químicos','Solicitação de inspeção','Média','Concluído'),
     (10,'BR001','Retorno ao trabalho após afastamento','Agendamento de exame','Alta','Aberto'),(11,'BR003','Compra de detectores de gás','Compra de equipamento','Média','Em validação'),(12,'BR001','Vazamento de óleo próximo à ponte rolante','Comunicação de risco','Crítica','Em andamento'),
     (13,'BR004','Botina com numeração especial','Solicitação de EPI','Baixa','Concluído'),(14,'BR001','Manutenção do lava-olhos da ETE','Solicitação de manutenção','Alta','Aberto'),(15,'BR002','Exame admissional de novo eletricista','Agendamento de exame','Média','Concluído'),
     (16,'BR001','Treinamento NR-10 SEP para equipe','Solicitação de treinamento','Média','Reprovado'),(17,'BR010','PT para limpeza de silo','Abertura de PT','Crítica','Aguardando aprovação'),(18,'BR001','Comunicar quase acidente com empilhadeira','Comunicação de acidente','Alta','Concluído')) v(g,u,t,tp,pr,st);
  tot:=tot||jsonb_build_object('requests',vn);

  -- Usuários demonstrativos (sem conta de acesso e sem senha; servem ao "Ver como")
  -- Gestão financeira de QSSMA: centro de custo por unidade, orçamento do ano e despesas
  select app.atl_load('costcenters', jsonb_agg(jsonb_build_object('id','atl-cc-'||code,'u','atl-un-'||code,'d',jsonb_build_object('code','QSSMA-'||code,'name','QSSMA · '||code,'unit','atl-un-'||code)))) into vn
  from (select split_part(id,'-',3) code from public.records where tenant_id=vT and entity='units') u;
  select app.atl_load('budgets', jsonb_agg(jsonb_build_object('id','atl-bg-'||u.code||'-'||b.n,'u','atl-un-'||u.code,'d',jsonb_build_object('title',b.t,'year',extract(year from current_date)::int,'unit','atl-un-'||u.code,'costcenter','atl-cc-'||u.code,
     'category',b.c,'group',b.g,'amount',round(b.v*u.f))))) into vn
  from (select split_part(id,'-',3) code, greatest(0.25,coalesce((data->>'headcount')::numeric,500)/1850) f from public.records where tenant_id=vT and entity='units') u
  cross join (values (1,'Aquisição de EPI','OPEX','EPI',1450000),(2,'Treinamentos normativos','OPEX','Treinamentos',620000),(3,'Exames ocupacionais','OPEX','Saúde',540000),(4,'Adequações NR-12 e proteções','CAPEX','Equipamentos',2300000),(5,'Laudos e avaliações ambientais','OPEX','Engenharia',380000),(6,'Brigada e equipamentos de emergência','OPEX','Serviços',410000)) b(n,t,c,g,v);
  select app.atl_load('expenses', jsonb_agg(jsonb_build_object('id','atl-xp-'||u.code||'-'||b.n||'-'||m,'u','atl-un-'||u.code,'d',jsonb_build_object('description',(array['Compra de EPI','Turma de treinamento','Exames periódicos','Projeto de proteção','Laudo técnico','Recarga de extintores'])[b.n]||' · '||to_char(current_date-make_interval(months=>m),'MM/YYYY'),
     'budget','atl-bg-'||u.code||'-'||b.n,'supplier','Fornecedor fictício '||(1+(b.n+m)%7),'date',(date_trunc('month',current_date)-make_interval(months=>m)+interval '9 days')::date::text,
     'amount',round(b.v*u.f/14*(0.7+((b.n*7+m*3)%6)/10.0)),'status',case when m=0 then 'Comprometido' else 'Realizado' end)))) into vn
  from (select split_part(id,'-',3) code, greatest(0.25,coalesce((data->>'headcount')::numeric,500)/1850) f from public.records where tenant_id=vT and entity='units') u
  cross join (values (1,1450000),(2,620000),(3,540000),(4,2300000),(5,380000),(6,410000)) b(n,v) cross join generate_series(0,(extract(month from current_date)::int)-1) m;
  tot:=tot||jsonb_build_object('despesas',vn);
  insert into public.memberships(id,tenant_id,email,name,profiles,units,employee_id,active)
  select ('a71a5000-0000-4000-8000-'||lpad(g::text,12,'0'))::uuid, vT, e, n, p, u, emp, true
  from (values (101,'ceo@atlas-demo.invalid','Ricardo Almeida Prado (CEO)','{diretor}'::text[],'{}'::text[],'atl-k-ceo'),
     (102,'diretoria.qssma@atlas-demo.invalid','Helena Duarte Campos (Diretora QSSMA)','{gerente}','{}','atl-k-dirq'),
     (103,'latam@atlas-demo.invalid','Martín Ríos (Gerente LATAM)','{gestor}','{atl-un-AR001,atl-un-MX001}','atl-k-latam'),
     (104,'gerente.tubarao@atlas-demo.invalid','Eduardo Vasconcelos (Gerente Tubarão)','{gestor}','{atl-un-BR001}','atl-k-gm-BR001'),
     (105,'engenharia@atlas-demo.invalid','Carlos Henrique Batista (Eng. Segurança)','{eng}','{atl-un-BR001,atl-un-BR002}','atl-k-eng1'),
     (106,'tst.tubarao@atlas-demo.invalid','Maria Oliveira (TST)','{tec,cipa}','{atl-un-BR001}','atl-k-tst1'),
     (107,'medico@atlas-demo.invalid','Fernanda Lopes Ribeiro (Médica do Trabalho)','{med}','{atl-un-BR001}','atl-k-med1'),
     (108,'enfermagem@atlas-demo.invalid','Juliana Prates Moreira (Enfermagem)','{enf}','{atl-un-BR001}','atl-k-enf1'),
     (109,'assistente@atlas-demo.invalid','Camila Ferraz (Assistente QSSMA)','{assist}','{atl-un-BR001}','atl-k-assist'),
     (110,'producao@atlas-demo.invalid','Anderson Silva Rocha (Gestor de produção)','{prod}','{atl-un-BR001}','atl-k-prod1'),
     (111,'rh@atlas-demo.invalid','Luciana Barros (RH)','{rh}','{atl-un-BR001}','atl-k-rh1'),
     (112,'compras@atlas-demo.invalid','Rodrigo Menezes (Compras)','{compras}','{}','atl-k-comp1'),
     (113,'terceiro@atlas-demo.invalid','Mecânica Forte (empresa terceira)','{terc}','{atl-un-BR001}',null),
     (114,'colaborador@atlas-demo.invalid','José Antônio Pereira (Colaborador)','{colab}','{atl-un-BR001}','atl-k-pr1'),
     (115,'manutencao@atlas-demo.invalid','Ronaldo Peixoto (Manutenção)','{manut}','{atl-un-BR001}','atl-k-man1')) v(g,e,n,p,u,emp)
  on conflict (tenant_id,email) do update set name=excluded.name, profiles=excluded.profiles, units=excluded.units, employee_id=excluded.employee_id;
  -- ids das solicitações apontam para os usuários
  update public.records r set data=data||jsonb_build_object('requester',(select id::text from public.memberships m where m.tenant_id=vT and m.email=case r.data->>'requester' when 'atl-us-colab' then 'colaborador@atlas-demo.invalid' when 'atl-us-prod' then 'producao@atlas-demo.invalid' when 'atl-us-rh' then 'rh@atlas-demo.invalid' when 'atl-us-terc' then 'terceiro@atlas-demo.invalid' else 'compras@atlas-demo.invalid' end),
      'assignee',(select id::text from public.memberships m where m.tenant_id=vT and m.email=case r.data->>'assignee' when 'atl-us-enf' then 'enfermagem@atlas-demo.invalid' when 'atl-us-assist' then 'assistente@atlas-demo.invalid' else 'tst.tubarao@atlas-demo.invalid' end))
   where r.tenant_id=vT and r.entity='requests' and r.data->>'requester' like 'atl-us-%';
  select count(*) into vn from public.memberships where tenant_id=vT; tot:=tot||jsonb_build_object('usuarios_demo',vn);
  return tot;
end $$;
revoke all on function app.atl_seed_d() from public, anon, authenticated;

-- ================= Motor de notificações (vencimentos, prazos e alertas) =================
create or replace function public.generate_notifications(t uuid) returns int language plpgsql security definer set search_path='' as $$
declare n int;
begin
  if auth.uid() is not null and not (app.is_platform_admin() or app.has_role(t, array['admcli','gerente','coord','eng','tec','assist'])) then
    raise exception 'Sem permissão para gerar notificações' using errcode='42501';
  end if;
  with src as (
    -- exames vencidos ou a vencer (último exame de cada colaborador)
    select 'exam:'||x.id||':'||(x.data->>'due') k, 'Exame' kind, case when (x.data->>'due')::date<current_date then 'Exame ocupacional vencido' else 'Exame ocupacional a vencer' end subj,
      coalesce(e.data->>'name','Colaborador')||' · vencimento '||to_char((x.data->>'due')::date,'DD/MM/YYYY') body, case when (x.data->>'due')::date<current_date then 'Alta' else 'Média' end pri,
      null::text emp, 'Enfermagem do Trabalho' lbl, x.unit_id u, 'exams' ent, x.id rid, (x.data->>'due')::date due
    from public.records x left join public.records e on e.id=x.data->>'employee'
    where x.tenant_id=t and x.entity='exams' and x.deleted_at is null and x.data->>'status' in ('Realizado','Pendente') and (x.data->>'due')::date <= current_date+30
      and not exists (select 1 from public.records y where y.tenant_id=t and y.entity='exams' and y.deleted_at is null and y.data->>'employee'=x.data->>'employee' and coalesce(y.data->>'date','')>coalesce(x.data->>'date','') and y.id<>x.id)
    union all -- planos de ação vencidos
    select 'action:'||id||':'||(data->>'due'), 'Plano de ação', 'Plano de ação vencido', (data->>'title'), case data->>'priority' when 'Crítica' then 'Crítica' when 'Alta' then 'Alta' else 'Média' end,
      data->>'owner', 'Responsável pela ação', unit_id, 'actions', id, (data->>'due')::date
    from public.records where tenant_id=t and entity='actions' and deleted_at is null and data->>'status' not in ('Concluída','Eficácia validada','Cancelada') and (data->>'due')::date<current_date
    union all -- documentos de terceiros vencidos ou a vencer
    select 'ctrdoc:'||id||':'||(data->>'valid'), 'Terceiros', case when (data->>'valid')::date<current_date then 'Documento de terceiro vencido' else 'Documento de terceiro a vencer' end, (data->>'title'),
      case when (data->>'critical')::boolean then 'Alta' else 'Média' end, null, 'Gestor fiscal do contrato', unit_id, 'ctrdocs', id, (data->>'valid')::date
    from public.records where tenant_id=t and entity='ctrdocs' and deleted_at is null and data->>'status'<>'Reprovado' and (data->>'valid')::date<=current_date+30
    union all -- contratos de terceiros a vencer
    select 'contract:'||id||':'||(data->>'contractEnd'), 'Terceiros', 'Contrato de terceiro a vencer', (data->>'name')||' · '||coalesce(data->>'contractNo',''), 'Média', data->>'fiscal', 'Gestor fiscal', null, 'contractors', id, (data->>'contractEnd')::date
    from public.records where tenant_id=t and entity='contractors' and deleted_at is null and data->>'status'<>'Encerrada' and (data->>'contractEnd')::date<=current_date+60
    union all -- revisão de PGR (riscos e laudos)
    select 'pgr:'||id||':'||(data->>'valid'), 'PGR', 'Revisão de '||(data->>'kind')||' a vencer', (data->>'title'), 'Alta', null, 'Engenharia de Segurança', unit_id, 'reports', id, (data->>'valid')::date
    from public.records where tenant_id=t and entity='reports' and deleted_at is null and (data->>'valid')::date<=current_date+60
    union all -- inspeções programadas (próximos 3 dias) ou vencidas
    select 'insp:'||id||':'||(data->>'date'), 'Inspeção', case when (data->>'date')::date<current_date then 'Inspeção programada vencida' else 'Inspeção programada' end, (data->>'title'),
      case when (data->>'date')::date<current_date then 'Alta' else 'Baixa' end, data->>'inspector', 'Inspetor', unit_id, 'inspections', id, (data->>'date')::date
    from public.records where tenant_id=t and entity='inspections' and deleted_at is null and data->>'status'='Programada' and (data->>'date')::date<=current_date+3
    union all -- PTs liberadas próximas do vencimento ou vencidas
    select 'pt:'||id||':'||(data->>'to'), 'Permissão de trabalho', case when (data->>'to')::timestamp<now() then 'PT liberada com prazo vencido' else 'PT próxima do vencimento' end, coalesce(data->>'number','')||' · '||(data->>'activity'),
      'Alta', data->>'approver', 'Liberador da PT', unit_id, 'permits', id, ((data->>'to')::timestamp)::date
    from public.records where tenant_id=t and entity='permits' and deleted_at is null and data->>'status'='Liberada' and (data->>'to')::timestamp<=now()+interval '4 hours'
    union all -- FDS de produtos químicos com revisão antiga
    select 'sds:'||id||':'||(data->>'sdsDate'), 'Produto químico', 'FDS com revisão acima de 3 anos', (data->>'name'), 'Média', data->>'responsible', 'Meio Ambiente / SESMT', unit_id, 'chemicals', id, (data->>'sdsDate')::date
    from public.records where tenant_id=t and entity='chemicals' and deleted_at is null and (data->>'sdsDate')::date<current_date-1095
    union all -- equipamentos com inspeção a vencer
    select 'eq:'||id||':'||coalesce(data->>'nextInspection',data->>'extNext'), 'Equipamento', 'Inspeção de equipamento a vencer', coalesce(data->>'tag','')||' · '||coalesce(data->>'name',''), case when coalesce(data->>'nextInspection',data->>'extNext')::date<current_date then 'Alta' else 'Média' end,
      null, 'Manutenção', unit_id, entity, id, coalesce(data->>'nextInspection',data->>'extNext')::date
    from public.records where tenant_id=t and entity in ('liftequip','pressure','machines') and deleted_at is null and coalesce(data->>'nextInspection',data->>'extNext')::date<=current_date+30
    union all -- certificados (treinamentos) vencidos ou a vencer
    select 'trn:'||e.id||':'||c.v, 'Treinamento', case when c.v<current_date then 'Treinamento obrigatório vencido' else 'Treinamento obrigatório a vencer' end,
      coalesce(p.data->>'name','')||' · '||(cs.data->>'name'), case when c.v<current_date then 'Alta' else 'Média' end, e.data->>'employee', 'Colaborador e gestor', p.unit_id, 'enrollments', e.id, c.v
    from public.records e join public.records s on s.id=e.data->>'session' join public.records cs on cs.id=s.data->>'course' join public.records p on p.id=e.data->>'employee'
    cross join lateral (select ((s.data->>'date')::date + make_interval(months=>(cs.data->>'validityMonths')::int))::date v) c
    where e.tenant_id=t and e.entity='enrollments' and e.deleted_at is null and e.data->>'presence'='Presente' and cs.data->>'validityMonths' is not null and c.v<=current_date+30
      and not exists (select 1 from public.records e2 join public.records s2 on s2.id=e2.data->>'session' where e2.tenant_id=t and e2.entity='enrollments' and e2.data->>'employee'=e.data->>'employee' and s2.data->>'course'=cs.id and (s2.data->>'date')>(s.data->>'date'))
  )
  insert into public.notifications(tenant_id,key,kind,subject,body,priority,recipient_employee,recipient_label,unit_id,entity,record_id,due,channel)
  select t,k,kind,subj,body,pri,emp,lbl,u,ent,rid,due,'Aplicativo (e-mail desativado em demonstração)' from src
  on conflict (tenant_id,key) do nothing;
  get diagnostics n = row_count;
  -- encerra notificações cuja condição deixou de existir
  update public.notifications nt set status='Resolvida' where nt.tenant_id=t and nt.status<>'Resolvida' and (
    (nt.entity='actions' and exists (select 1 from public.records r where r.id=nt.record_id and r.data->>'status' in ('Concluída','Eficácia validada','Cancelada'))) or
    (nt.entity='inspections' and exists (select 1 from public.records r where r.id=nt.record_id and r.data->>'status'<>'Programada')) or
    (nt.entity='permits' and exists (select 1 from public.records r where r.id=nt.record_id and r.data->>'status'<>'Liberada')));
  return n;
end $$;
revoke all on function public.generate_notifications(uuid) from public, anon;
grant execute on function public.generate_notifications(uuid) to authenticated;

select app.atl_seed_d();
select public.generate_notifications('a71a5000-0000-4000-8000-000000000001');
