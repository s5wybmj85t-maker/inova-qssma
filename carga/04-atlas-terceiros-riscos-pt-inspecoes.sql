-- iNOVA QSSMA · Empresa demo Grupo Metalúrgico Atlas (fictícia) · arquivo 04 de 05
-- Colar inteiro no Supabase > SQL Editor e clicar em Run. Pode rodar de novo sem duplicar dados.
-- Pré-requisito: arquivo 03 já executado.

-- 0011 · Grupo Metalúrgico Atlas (fictício) · parte 3: riscos, ativos, terceiros, PT/APR, inspeções, ocorrências
create or replace function app.atl_ptchk() returns jsonb language sql immutable as $$ select '{"chk": {"PET": ["Espaço identificado, sinalizado e com acesso controlado", "Linhas e energias isoladas e bloqueadas (LOTO, raquetes)", "Purga, lavagem ou inertização realizadas quando necessário", "Ventilação adequada instalada e funcionando", "Avaliação atmosférica inicial dentro dos limites", "Monitoramento contínuo da atmosfera durante a atividade", "Vigia posicionado na entrada, sem outras tarefas", "Comunicação permanente entre vigia e entrantes", "Equipamentos e equipe de resgate disponíveis", "Iluminação e equipamentos elétricos adequados à atmosfera", "Procedimento de resgate do espaço revisado com a equipe", "Trabalhadores com capacitação NR-33 válida e ASO apto"], "PTA": ["Análise de risco realizada para a atividade", "Trabalhadores com capacitação NR-35 válida e ASO apto para altura", "Sistema de proteção contra quedas definido", "Ancoragens inspecionadas e compatíveis", "Cinturão, talabarte e trava-quedas inspecionados antes do uso", "Área abaixo isolada e sinalizada", "Condições meteorológicas adequadas (vento, chuva, raios)", "Plano de resgate definido e recursos disponíveis", "Acesso seguro ao ponto de trabalho", "Ferramentas presas contra queda"], "APR": ["Etapas da atividade descritas", "Perigos e riscos identificados em cada etapa", "Medidas de controle definidas e disponíveis", "APR discutida com toda a equipe"], "PTQ": ["Combustíveis removidos ou protegidos num raio de 11 m", "Medição de inflamáveis (LIE) realizada quando aplicável", "Extintor adequado no local", "Vigia de fogo durante a atividade e por 30 min após", "Aberturas, ralos e frestas protegidos contra fagulhas", "Equipamentos de solda e corte inspecionados (mangueiras, válvulas corta-chama)", "Detectores e sprinklers da área avaliados", "EPI específico disponível (máscara, avental, luvas de raspa)"], "PTE": ["Trabalhadores autorizados NR-10 para o escopo", "Desenergização: seccionamento e impedimento de reenergização", "Constatação de ausência de tensão", "Aterramento temporário instalado", "Elementos energizados próximos protegidos", "Sinalização de impedimento de reenergização instalada", "Ferramentas isoladas e vestimenta compatível com a energia incidente", "Diagrama unifilar e procedimento disponíveis"], "LOTO": ["Equipamento e todas as fontes de energia identificadas", "Afetados comunicados", "Equipamento desligado pelo procedimento normal", "Dispositivos de isolamento acionados", "Cadeado e etiqueta individuais aplicados por cada executante", "Energias residuais dissipadas ou contidas", "Verificação de energia zero (teste de partida) realizada"], "PTI": ["Plano de içamento elaborado (obrigatório se crítico)", "Equipamento liberado, com inspeção e laudo válidos", "Acessórios inspecionados e compatíveis com a carga", "Operador e rigger/sinaleiro autorizados", "Área isolada e ninguém sob a carga", "Solo, vento e interferências avaliados", "Comunicação definida (rádio ou sinais)"], "PTM": ["Máquina identificada e apreciação de risco disponível", "Energias isoladas e bloqueadas antes da intervenção (LOTO)", "Proteções e dispositivos de segurança verificados após a intervenção", "Parada de emergência testada", "Executantes capacitados para a máquina (NR-12)", "Área isolada durante a manutenção"], "PTV": ["Equipamento despressurizado e drenado", "Válvulas de bloqueio fechadas, bloqueadas e etiquetadas", "Temperatura segura para intervenção", "Prontuário e registro de segurança consultados", "Operador capacitado (NR-13) presente", "Válvula de segurança e instrumentos verificados ao final"], "PTF": ["Análise de riscos da instalação (NR-20) consultada", "Fontes de ignição controladas na área", "Medição de inflamáveis (LIE) realizada", "Aterramento e equipotencialização verificados", "Extintores e recursos de combate disponíveis", "Plano de resposta a emergências conhecido pela equipe", "Trabalhadores com capacitação NR-20 válida"], "PTX": ["Interferências subterrâneas mapeadas (elétrica, gás, água)", "Escoramento ou talude compatível com a profundidade", "Escadas ou rampas de acesso e saída disponíveis", "Material escavado afastado da borda", "Área sinalizada e isolada", "Avaliação atmosférica quando houver risco"], "PT": ["Análise de risco discutida com a equipe", "Área isolada e sinalizada", "EPI definidos e disponíveis", "Ferramentas e equipamentos inspecionados", "Equipe capacitada para a atividade"]}, "close": ["Atividade concluída ou interrompida com segurança", "Todos os trabalhadores fora da área", "Ferramentas, materiais e resíduos recolhidos", "Bloqueios removidos e área devolvida à operação", "Área limpa e sem pendências"]}'::jsonb $$;

-- aptidão (sem dado clínico): pessoa com todos os cursos obrigatórios válidos e ASO em dia
create or replace function app.atl_people_ok() returns void language plpgsql security definer set search_path='' as $$
begin
  perform app.atl_people();
  alter table atl_p add column ok boolean default true;
  update atl_p set ok=false where id in (
    select p.id from atl_p p join public.records c on c.tenant_id=app.atl_t() and c.entity='courses' and c.data->'jobroles' ? p.jr
    where not exists (select 1 from public.records e join public.records s on s.id=e.data->>'session'
        where e.tenant_id=app.atl_t() and e.entity='enrollments' and e.data->>'employee'=p.id and e.data->>'presence'='Presente' and s.data->>'course'=c.id
          and (c.data->>'validityMonths' is null or ((s.data->>'date')::date + make_interval(months=>(c.data->>'validityMonths')::int)) > current_date + 30)));
  update atl_p set ok=false where id in (select data->>'employee' from public.records where tenant_id=app.atl_t() and entity='exams' and (data->>'due')::date < current_date + 30);
  update atl_p set ok=false where st<>'Ativo';
end $$;
create or replace function app.atl_okp(pu text, pj int, pn int) returns text language plpgsql stable set search_path='' as $$
declare k text := 'atl-jr-'||lpad(pj::text,2,'0'); m int;
begin
  select count(*) into m from atl_p where unit='atl-un-'||pu and jr=k and ok;
  return (select id from atl_p where unit='atl-un-'||pu and jr=k and ok order by rj offset (greatest(pn,1)-1) % greatest(m,1) limit 1);
end $$;

create or replace function app.atl_seed_b() returns jsonb language plpgsql security definer set search_path='' as $$
declare vT uuid := app.atl_t(); vn int; tot jsonb := '{}'; rr record; chk jsonb := app.atl_ptchk();
begin
  perform app.atl_people_ok();

  -- Treinamentos e documentos de terceiros
  select app.atl_load('ctrainings', jsonb_agg(jsonb_build_object('id','atl-ctt-'||substr(w.id,8)||'-'||c,'u',w.unit_id,'d',jsonb_build_object('cworker',w.id,'course','atl-cs-'||lpad(c::text,2,'0'),
     'date',app.atl_d(-200),'valid',case when c=14 then (((w.data->>'integration')::date)+365)::text else w.data->>'trainingValid' end,'provider',case when c=14 then 'Integração Atlas (fictícia)' else 'Centro de formação da contratada (fictício)' end)))) into vn
  from public.records w cross join lateral (select unnest(array[14] || coalesce((select array_agg(substr(x.id,8)::int) from public.records x where x.tenant_id=vT and x.entity='courses' and x.data->'jobroles' ? (w.data->>'jobrole')),'{}'::int[])) c) cc
  where w.tenant_id=vT and w.entity='cworkers' and (c<>14 or w.data->>'integration' is not null);
  tot:=tot||jsonb_build_object('ctrainings',vn);
  select app.atl_load('ctrdocs', jsonb_agg(jsonb_build_object('id','atl-cd-'||substr(c.id,8)||'-'||k.n,'d',jsonb_build_object('title',k.t||' · '||split_part(c.data->>'name',' Ltda',1),'contractor',c.id,'kind',k.t,'critical',k.cr,
     'issued',app.atl_d(-300+k.n*10),'valid',case when (c.id='atl-ct-07' and k.n in (3,5)) or (c.id='atl-ct-04' and k.n=3) then app.atl_d(-12) when c.id='atl-ct-12' and k.n=2 then app.atl_d(10) when k.v then app.atl_d(60+k.n*25) else null end,
     'status',case when (c.id='atl-ct-07' and k.n in (3,5)) or (c.id='atl-ct-04' and k.n=3) then 'Vencido' when c.id='atl-ct-12' and k.n in (6,7) then 'Enviado' when c.id='atl-ct-12' and k.n=8 then 'Reprovado' else 'Aprovado' end,
     'sentBy','Portal do terceiro · '||split_part(c.data->>'name',' Ltda',1),'reviewer','atl-k-assist','notes',case when c.id='atl-ct-12' and k.n=8 then 'Procedimento sem assinatura do responsável técnico. Reenviar.' else null end)))) into vn
  from public.records c cross join (values (1,'Contrato social','false'::boolean,false),(2,'Certidão negativa de débitos',false,true),(3,'PGR da contratada',true,true),(4,'PCMSO da contratada',true,true),
     (5,'Apólice de seguro',true,true),(6,'ART',false,true),(7,'Ordem de serviço SST',true,false),(8,'Procedimento específico',true,false)) k(n,t,cr,v)
  where c.tenant_id=vT and c.entity='contractors';
  tot:=tot||jsonb_build_object('ctrdocs_empresa',vn);
  select app.atl_load('ctrdocs', jsonb_agg(jsonb_build_object('id','atl-cdw-'||substr(w.id,8)||'-'||k.n,'u',w.unit_id,'d',jsonb_build_object('title',k.t||' · '||(w.data->>'name'),'contractor',w.data->>'contractor','cworker',w.id,'kind',k.t,'critical',true,
     'issued',app.atl_d(-180),'valid',case when k.n=1 then w.data->>'asoValid' else null end,
     'status',case when k.n=1 and (w.data->>'asoValid')::date<current_date then 'Vencido' when k.n=3 and w.data->>'integration' is null then 'Enviado' else 'Aprovado' end,'sentBy','Portal do terceiro')))) into vn
  from public.records w cross join (values (1,'ASO'),(2,'Ficha de EPI'),(3,'Integração de segurança')) k(n,t)
  where w.tenant_id=vT and w.entity='cworkers' and w.data->>'contractor' in ('atl-ct-02','atl-ct-04','atl-ct-07');
  tot:=tot||jsonb_build_object('ctrdocs_trabalhadores',vn);
  -- João Santos: NR-35 vencida (bloqueia trabalho em altura)
  update public.records set data=data||jsonb_build_object('valid',app.atl_d(-3)) where tenant_id=vT and entity='ctrainings' and data->>'cworker'=(select id from public.records where tenant_id=vT and entity='cworkers' and data->>'name'='João Santos') and data->>'course'='atl-cs-05';
  select app.atl_load('intslots', jsonb_agg(jsonb_build_object('id','atl-is-'||g,'u','atl-un-'||u,'d',jsonb_build_object('date',app.atl_d(g*2-6),'time','08:00','unit','atl-un-'||u,'seats',30,'instructor','Maria Oliveira','status',case when g<=3 then 'Realizada' else 'Aberta' end)))) into vn
  from (select g,(array['BR001','BR002','BR004','BR010'])[1+g%4] u from generate_series(1,10) g) x;

  -- Ativos e locais críticos (modelos aplicados por setor)
  drop table if exists atl_eq;
  create temp table atl_eq(ent text, n int, pat text, nm text, x jsonb);
  insert into atl_eq values
   ('liftequip',1,'^(Aciaria|Aciaria elétrica|Convertedores|Lingotamento contínuo|Laminação.*|Pátio de placas|Pátio de bobinas|Acabamento.*|Galvanização|Recebimento de bobinas|Armazenagem.*|Corte.*)$','Ponte rolante','{"kind":"Ponte rolante","capacity":40,"manufacturer":"Guindastes Fortaleza (fictício)"}'),
   ('liftequip',2,'^(Movimentação interna|Expedição.*|Armazenagem|Almoxarifado)$','Empilhadeira','{"kind":"Empilhadeira","capacity":7,"manufacturer":"Empilha Brasil (fictício)"}'),
   ('liftequip',3,'^(Oficina central|Manutenção de equipamentos móveis)$','Caminhão munck','{"kind":"Caminhão munck","capacity":12,"manufacturer":"Munck Sul (fictício)"}'),
   ('machines',1,'^(Correias transportadoras|Pátio de matérias-primas|Pátio de carvão|Pátio de estocagem|Sinterização)$','Correia transportadora','{"kind":"Esteira/transportador","nr":"NR-12"}'),
   ('machines',2,'^(Lavra|Perfuração e desmonte)$','Escavadeira hidráulica','{"kind":"Escavadeira","nr":"NR-12 / NR-22"}'),
   ('machines',3,'^(Lavra|Transporte de minério)$','Caminhão fora de estrada','{"kind":"Caminhão fora de estrada","nr":"NR-12 / NR-22"}'),
   ('machines',4,'^(Pátio de estocagem|Pátio de sucata)$','Pá carregadeira','{"kind":"Pá carregadeira","nr":"NR-12"}'),
   ('machines',5,'^(Britagem primária|Britagem secundária)$','Britador','{"kind":"Outra","nr":"NR-12 / NR-22"}'),
   ('machines',6,'^(Corte.*|Acabamento.*)$','Máquina de corte','{"kind":"Máquina de corte","nr":"NR-12"}'),
   ('machines',7,'^(Soldagem|Caldeiraria.*|Oficina central)$','Equipamento de soldagem','{"kind":"Equipamento de soldagem","nr":"NR-12 / NR-18"}'),
   ('machines',8,'^(Alto-forno|Aciaria elétrica|Recozimento|Forno panela|Coqueria)$','Forno industrial','{"kind":"Forno industrial","nr":"NR-12 / NR-14"}'),
   ('machines',9,'^(Compressores)$','Compressor de ar','{"kind":"Compressor","nr":"NR-12 / NR-13"}'),
   ('machines',10,'^(Laminação.*|Laminação a frio)$','Cadeira de laminação','{"kind":"Outra","nr":"NR-12"}'),
   ('pressure',1,'^(Compressores)$','Vaso de pressão (pulmão de ar comprimido)','{"kind":"Vaso de pressão","category":"Vaso III","fluid":"Ar comprimido","pmta":1100}'),
   ('pressure',2,'^(Torres de resfriamento|Casa de bombas)$','Caldeira de vapor de processo','{"kind":"Caldeira","category":"Caldeira A","fluid":"Vapor","pmta":2100}'),
   ('pressure',3,'^(Alto-forno|Coqueria)$','Vaso separador de gás','{"kind":"Vaso de pressão","category":"Vaso II","fluid":"Gás de processo","pmta":600}'),
   ('elecinst',1,'^(Subestações|Subestação)$','Subestação principal 138 kV','{"kind":"Subestação","voltage":"Alta tensão (acima de 1 kV)"}'),
   ('elecinst',2,'^(Sala elétrica|Subestação|Subestações)$','Quadro geral de baixa tensão','{"kind":"Quadro geral (QGBT)","voltage":"Baixa tensão (até 1 kV)"}'),
   ('elecinst',3,'^(Aciaria|Aciaria elétrica|Laminação.*|Lingotamento contínuo|Galvanização|Britagem primária|Moagem|Decapagem)$','CCM da área','{"kind":"CCM","voltage":"Baixa tensão (até 1 kV)"}'),
   ('lotopts',1,'^(Aciaria|Lingotamento contínuo|Laminação.*|Correias transportadoras|Britagem primária|Moagem|Galvanização|Decapagem|Sinterização)$','Bloqueio de acionamento principal','{"energies":["Elétrica","Mecânica (gravidade/mola)","Hidráulica"]}'),
   ('confined',1,'^(ETE|ETA)$','Tanque de equalização','{"kind":"Tanque","hazards":["Deficiência de oxigênio","Gases tóxicos (H2S/CO)","Agentes biológicos"],"volume":180}'),
   ('confined',2,'^(Coqueria)$','Galeria de gás de coqueria','{"kind":"Galeria/duto","hazards":["Gases tóxicos (H2S/CO)","Inflamáveis/explosivos","Temperatura extrema"],"volume":95}'),
   ('confined',3,'^(Moagem|Filtragem)$','Silo de minério','{"kind":"Silo","hazards":["Engolfamento","Deficiência de oxigênio","Energias perigosas"],"volume":300}'),
   ('confined',4,'^(Casa de bombas)$','Poço de sucção','{"kind":"Poço/caixa subterrânea","hazards":["Deficiência de oxigênio","Engolfamento"],"volume":60}'),
   ('heightpts',1,'^(Alto-forno|Aciaria|Aciaria elétrica|Convertedores)$','Plataforma do topo','{"kind":"Plataforma elevada","height":38,"system":"Guarda-corpo"}'),
   ('heightpts',2,'^(Laminação.*|Pátio de bobinas|Pátio de placas|Armazenagem.*)$','Caminho de rolamento da ponte rolante','{"kind":"Estrutura metálica","height":18,"system":"Linha de vida horizontal"}'),
   ('heightpts',3,'^(Correias transportadoras)$','Galeria elevada da correia','{"kind":"Estrutura metálica","height":24,"system":"Guarda-corpo"}'),
   ('heightpts',4,'^(Oficina central|Oficina mecânica)$','Telhado do galpão','{"kind":"Telhado/cobertura","height":12,"system":"Linha de vida horizontal"}'),
   ('hotareas',1,'^(Soldagem|Caldeiraria.*|Oficina central)$','Bancada de solda e corte','{"rule":"Liberada permanentemente","zone":"Não classificada"}'),
   ('hotareas',2,'^(Aciaria|Lingotamento contínuo|Laminação.*|Coqueria|Galvanização)$','Área de produção (trabalho a quente)','{"rule":"Exige PT a quente","zone":"Não classificada"}'),
   ('flaminst',1,'^(Coqueria)$','Gasômetro e rede de gás de coqueria','{"activity":["Produção","Armazenamento","Transferência"],"product":"Gás de coqueria","volume":80000,"class":"Classe III"}'),
   ('flaminst',2,'^(Transporte de minério|Oficina central|Manutenção de equipamentos móveis)$','Posto de abastecimento de diesel','{"activity":["Armazenamento","Transferência"],"product":"Óleo diesel","volume":60,"class":"Classe I"}'),
   ('flaminst',3,'^(Restaurante)$','Central de GLP','{"activity":["Armazenamento"],"product":"GLP","volume":8,"class":"Classe I"}');
  for rr in
    select e.ent, jsonb_agg(jsonb_build_object('id','atl-'||e.ent||'-'||substr(s.id,8)||'-'||e.n,'u',s.unit,'d',
      e.x || jsonb_build_object('unit',s.unit,'sector',s.id,
        case when e.ent in ('heightpts') then 'location' else 'name' end, e.nm||' · '||s.name,
        case when e.ent in ('confined','heightpts') then 'code' else 'tag' end, upper(substr(e.ent,1,3))||'-'||s.code||'-'||substr(s.id,14)||e.n)
      || case e.ent
        when 'liftequip' then jsonb_build_object('year',2008+h%15,'lastInspection',app.atl_d(-(h*3)),'nextInspection',app.atl_d(case when h<5 then -5 else 365-h*3 end),'reportValid',app.atl_d(90+h*3),'checklist',true,'status',case when h<4 then 'Restrito' else 'Liberado' end)
        when 'machines' then jsonb_build_object('manufacturer','Fabricante industrial (fictício)','year',2005+h%18,'appraisal',h>=8,'appraisalDate',app.atl_d(-h*9),'category','3','guards',case when h<12 then 'Parciais' else 'Adequadas' end,'emergency',true,'manual',h>=4,'adequacy',case when h<5 then 'Não adequada' when h<14 then 'Em adequação' else 'Adequada' end,'nextInspection',app.atl_d(h*4-15))
        when 'pressure' then jsonb_build_object('logbook',true,'extNext',app.atl_d(20+h*4),'intNext',app.atl_d(200+h*5),'valveNext',app.atl_d(15+h*6),'operator',true,'status','Em operação')
        when 'elecinst' then jsonb_build_object('prontuario',h>=8,'diagram',h>=5,'signage',true,'arcStudy',h>=20,'thermoNext',app.atl_d(10+h*3),'spdaValid',app.atl_d(60+h*4),'status',case when h<8 then 'Com pendências' else 'Conforme' end)
        when 'lotopts' then jsonb_build_object('equipment',e.nm||' · '||s.name,'points',2+h%4,'device','Cadeado individual, garra multiplicadora e etiqueta','procedure','PRO-LOTO-'||s.code||'-'||lpad((h%90)::text,2,'0'),'zeroCheck',h>=6,'lastAudit',app.atl_d(-h*2),'nextAudit',app.atl_d(h*4-20),'status',case when h<6 then 'Com pendências' else 'Conforme' end)
        when 'confined' then jsonb_build_object('access','1 boca de visita de 600 mm','ventilation','Mecânica por insuflação','signed',true,'rescuePlan',h>=5,'responsible','atl-pf-k-eng1','lastEval',app.atl_d(-h*3),'nextEval',app.atl_d(300-h*3),'status','Ativo')
        when 'heightpts' then jsonb_build_object('anchorCert',app.atl_d(40+h*5),'lifeline',app.atl_d(20+h*4),'rescue',h>=4,'access',true,'status',case when h<4 then 'Restrito' else 'Liberado' end)
        when 'hotareas' then jsonb_build_object('fireWatch',true,'extinguisher',h>=6,'gasTest',true,'status','Ativo')
        when 'flaminst' then jsonb_build_object('riskAnalysis',true,'analysisDate',app.atl_d(-200),'responsePlan',true,'nextReview',app.atl_d(120+h*2),'status','Conforme')
        else '{}'::jsonb end)) arr
    from atl_eq e join (select s.*, abs(hashtext(s.id))%100 h from atl_s s) s on s.name ~ e.pat
    group by e.ent
  loop vn := app.atl_load(rr.ent, rr.arr); tot:=tot||jsonb_build_object(rr.ent,vn); end loop;
  select app.atl_load('gasdet', jsonb_agg(jsonb_build_object('id','atl-gd-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('tag','DG-'||u||'-0'||g,'model','Detector 4 gases (fictício)','gases','["O2","LEL/LIE","H2S","CO"]'::jsonb,'unit','atl-un-'||u,'bumpTest',app.atl_d(-1),'calibrationDue',app.atl_d(case when g=3 then 12 else 90+g*20 end),'status','Operante'))))
    into vn from unnest(array['BR001','BR002','BR003','BR004','BR010']) u cross join generate_series(1,3) g;
  select app.atl_load('heighteq', jsonb_agg(jsonb_build_object('id','atl-he-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('tag','EQA-'||u||'-'||lpad(g::text,2,'0'),'kind',(array['Cinturão paraquedista','Talabarte duplo','Trava-quedas retrátil','Kit de resgate'])[1+g%4],'ca','CA-DEMO-4'||lpad(g::text,4,'0'),'unit','atl-un-'||u,'lastInspection',app.atl_d(-30),'nextInspection',app.atl_d(case when g=7 then -2 else 60+g*10 end),'status',case when g=7 then 'Reprovado' else 'Aprovado' end))))
    into vn from unnest(array['BR001','BR002','BR003','BR004','BR010']) u cross join generate_series(1,8) g;
  select app.atl_load('liftacc', jsonb_agg(jsonb_build_object('id','atl-la-'||u||'-'||g,'u','atl-un-'||u,'d',jsonb_build_object('tag','ACI-'||u||'-'||lpad(g::text,2,'0'),'kind',(array['Cinta de poliéster','Corrente grau 80','Cabo de aço','Manilha','Balancim'])[1+g%5],'wll',(array[5,10,20,8,40])[1+g%5],'unit','atl-un-'||u,'color','Azul (trimestre atual)','nextInspection',app.atl_d(case when g=5 then -4 else 30+g*5 end),'status','Aprovado'))))
    into vn from unnest(array['BR001','BR002','BR003','BR004','BR010']) u cross join generate_series(1,6) g;

  -- Riscos (inventário do PGR): por setor e agente
  drop table if exists atl_ag;
  create temp table atl_ag(ag text, rt text, hz text, dano text, p int, s int, ex text, ctl text, ppe int[], src text);
  insert into atl_ag values
   ('Calor','Físico','Calor radiante de fornos, metal líquido e escória','Sobrecarga térmica, exaustão e desidratação',2,4,'Habitual e permanente','Barreiras refletivas, pausas em local climatizado, hidratação','{2,6,22,33}','Proximidade de fornos, panelas e canais de corrida'),
   ('Ruído','Físico','Ruído contínuo de equipamentos de processo','Perda auditiva induzida por ruído (PAIR)',3,3,'Habitual e permanente','Enclausuramento de fontes, sinalização e PCA','{8,10}','Ventiladores, laminadores, britadores e compressores'),
   ('Fumos metálicos','Químico','Fumos metálicos (óxidos de ferro e manganês) no vazamento e na solda','Doenças respiratórias e siderose',3,4,'Habitual e permanente','Exaustão localizada, captação secundária de fumos','{12,13}','Vazamento de gusa e aço, refino e soldagem'),
   ('Poeiras minerais','Químico','Poeira mineral com sílica cristalina','Pneumoconioses e irritação respiratória',2,4,'Habitual e permanente','Aspersão de água, enclausuramento de transferências','{11,13,3}','Transferências de correias, britagem e pátios'),
   ('Radiação não ionizante','Físico','Radiação infravermelha de metal incandescente','Lesões oculares e queimaduras',2,3,'Intermitente','Visores com filtro e distanciamento','{6,5}','Observação de fornos e corridas'),
   ('Agentes químicos','Químico','Vapores e névoas químicas (ácidos, alcalinos, solventes)','Queimaduras químicas e intoxicação',2,4,'Intermitente','Ventilação, contenção e procedimento de manuseio','{4,19,32,14}','Tanques de processo, dosagem e laboratório'),
   ('Vibração','Físico','Vibração de corpo inteiro e mãos-braços','Distúrbios osteomusculares e circulatórios',2,3,'Habitual e permanente','Manutenção de assentos e amortecimento, rodízio','{23}','Equipamentos móveis e ferramentas rotativas'),
   ('Movimentação de cargas','Acidente','Queda ou balanço de carga suspensa','Esmagamento e politraumatismo',1,5,'Intermitente','Plano de içamento, isolamento de área, rigger','{1,25}','Içamento com pontes rolantes'),
   ('Máquinas e equipamentos','Acidente','Partes móveis e pontos de agarramento','Amputação e esmagamento',1,5,'Intermitente','Proteções fixas e intertravadas, LOTO','{20,17}','Correias, rolos e acionamentos'),
   ('Eletricidade','Acidente','Contato com partes energizadas e arco elétrico','Choque elétrico e queimaduras',1,5,'Intermitente','Desenergização, LOTO, vestimenta antichama','{21,28,35}','Painéis, subestações e CCM'),
   ('Trabalho em altura','Acidente','Queda de diferença de nível','Fraturas e óbito',1,5,'Intermitente','Linha de vida, guarda-corpo, PTA','{40,41}','Plataformas, telhados e estruturas'),
   ('Trânsito industrial','Acidente','Atropelamento e colisão de veículos internos','Politraumatismo',2,5,'Habitual e permanente','Segregação de vias, limite de velocidade, sinalização','{39}','Vias internas e pátios'),
   ('Riscos ergonômicos','Ergonômico','Postura prolongada e trabalho em tela','Dores osteomusculares e fadiga',3,2,'Habitual e permanente','Mobiliário ajustável, pausas e ginástica laboral','{}','Postos administrativos e salas de controle'),
   ('Espaços confinados','Acidente','Atmosfera deficiente ou tóxica em espaço confinado','Asfixia e intoxicação',1,5,'Eventual','PET, medição contínua, vigia e resgate','{16,48}','Tanques, poços e galerias');
  select app.atl_load('risks', jsonb_agg(jsonb_build_object('id','atl-rk-'||substr(x.sector,8)||'-'||lpad(x.k::text,2,'0'),'u',x.unit,'d',jsonb_build_object(
     'hazard',a.hz,'riskType',a.rt,'description',a.dano,'unit',x.unit,'sector',x.sector,'workplace',x.wp,'agent',a.ag,
     'jobrole',(select jr from atl_p p where p.sector=x.sector and p.rs=2 limit 1),'exposure',a.ex,
     'prob',least(5,greatest(1,a.p + case when x.h%5=0 then 1 when x.h%7=0 then -1 else 0 end)),'sev',a.s,
     'controls',a.ctl,'ppe',(select coalesce(jsonb_agg('atl-ppe-'||lpad(i::text,2,'0')),'[]') from unnest(a.ppe) i),'source',a.src,
     'ghe','GHE '||split_part(x.sector,'-',4)||' · '||x.sname,'measures','Manter controles existentes; monitorar por avaliação ambiental periódica.',
     'nextReview',app.atl_d(case when x.h<6 then 10+x.h else 90+x.h*3 end),'status',case when x.h<20 then 'Em tratamento' else 'Ativo' end,'inventory','atl-pgr-'||x.code||'-2026')))) into vn
  from (select w.data->>'sector' sector, w.data->>'unit' unit, split_part(w.data->>'unit','-',3) code, w.id wp, s.name sname, ag.value#>>'{}' agn, row_number() over (partition by w.data->>'sector' order by ag.value#>>'{}') k,
          abs(hashtext(w.id||ag.value::text))%100 h, ord
        from public.records w join atl_s s on s.id=w.data->>'sector' cross join lateral jsonb_array_elements(w.data->'agents') with ordinality ag(value,ord)
        where w.tenant_id=vT and w.entity='workplaces' and w.id like '%-1' and (split_part(w.data->>'unit','-',3) in ('BR001','BR002','BR003','BR004','BR010') or ord=1)
        union all
        select s.id, s.unit, s.code, 'atl-wp-'||substr(s.id,8)||'-1', s.name, 'Espaços confinados', 9, 50, 1 from atl_s s where s.name in ('ETE','ETA','Casa de bombas','Coqueria','Moagem')) x
  join atl_ag a on a.ag=x.agn;
  tot:=tot||jsonb_build_object('risks',vn);
  -- Cenário 6: fumos metálicos na Aciaria de Tubarão (alto, com ação pendente)
  update public.records set data=data||'{"prob":4,"sev":4,"status":"Em tratamento","measures":"Ampliar captação secundária de fumos na Aciaria (ação ATL-AC-FUMOS) e reavaliar exposição por NHO 08."}'::jsonb
   where tenant_id=vT and entity='risks' and data->>'sector'=app.atl_sec('BR001','Aciaria') and data->>'agent'='Fumos metálicos';
  -- PGR por unidade (versões e histórico de revisões)
  select app.atl_load('riskinv', jsonb_agg(jsonb_build_object('id','atl-pgr-'||code||'-2026','u','atl-un-'||code,'d',jsonb_build_object('title','PGR '||name||' · inventário de riscos 2026 (demonstrativo, sem validade legal)','unit','atl-un-'||code,'version','2026.'||case when det then '2' else '1' end,
     'scope',(select count(*) from atl_s s where s.code=u.code)||' setores, '||(select count(*) from public.records r where r.tenant_id=vT and r.entity='risks' and r.unit_id='atl-un-'||u.code)||' riscos avaliados por GHE. Critério: matriz 5x5 (probabilidade x severidade); nível = P x S; Alto a partir de 10 e Crítico a partir de 17.',
     'link','Documento demonstrativo gerado no iNOVA','author',case when code in ('BR001','BR002') then 'atl-k-tst1' else (select id from atl_p p where p.unit='atl-un-'||u.code and p.jr='atl-jr-25' limit 1) end,
     'analyst',case code when 'BR002' then 'atl-k-eng2' when 'BR004' then 'atl-k-eng3' when 'BR010' then 'atl-k-eng4' when 'BR003' then 'atl-k-eng5' else 'atl-k-eng1' end,'approver','atl-k-gm-'||code,
     'status',case when code='BR005' then 'Aguardando aprovação' when code='BR007' then 'Em análise' else 'Aprovado' end,
     'flow',jsonb_build_array(jsonb_build_object('at',app.atl_d(-60)||'T09:00','from','Rascunho','to','Em análise','by','Técnico de Segurança'),jsonb_build_object('at',app.atl_d(-50)||'T15:00','from','Em análise','to','Aguardando aprovação','by','Engenharia de Segurança'))
       || case when code in ('BR005','BR007') then '[]'::jsonb else jsonb_build_array(jsonb_build_object('at',app.atl_d(-45)||'T10:00','from','Aguardando aprovação','to','Aprovado','by','Gerência da unidade','note','Revisão anual aprovada.')) end,
     'notes','Histórico: 2024.1 emissão inicial; 2025.1 revisão anual; 2026.'||case when det then '1 inclusão de novas áreas; 2026.2 revisão pós-mudança de processo' else '1 revisão anual' end||'.')) order by ord)) into vn
  from (select split_part(id,'-',3) code, data->>'name' name, split_part(id,'-',3) in ('BR001','BR002','BR003','BR004','BR010') det, row_number() over (order by id) ord from public.records where tenant_id=vT and entity='units') u;
  select app.atl_load('riskinv', jsonb_build_array(jsonb_build_object('id','atl-pgr-BR001-2025','u','atl-un-BR001','d',jsonb_build_object('title','PGR Atlas Tubarão · inventário 2025 (versão anterior)','unit','atl-un-BR001','version','2025.1','status','Aprovado','author','atl-k-tst1','analyst','atl-k-eng1','approver','atl-k-gm-BR001','notes','Versão substituída pela 2026.2.')))) into vn;

  -- Avaliações ambientais e instrumentos
  select app.atl_load('instruments', jsonb_agg(jsonb_build_object('id','atl-in-'||g,'d',jsonb_build_object('name',nm,'model','Modelo fictício '||g,'kind',k,'calibratedAt',app.atl_d(-200+g*10),'calibrationDue',app.atl_d(case when g=2 then 15 else 160+g*10 end),'certificate','CAL-FICT-'||g)))) into vn
  from (values (1,'Dosímetro de ruído 01','Dosímetro'),(2,'Dosímetro de ruído 02','Dosímetro'),(3,'Medidor de estresse térmico','Termômetro de globo'),(4,'Bomba de amostragem 01','Bomba de amostragem'),(5,'Bomba de amostragem 02','Bomba de amostragem'),(6,'Decibelímetro','Decibelímetro')) v(g,nm,k);
  select app.atl_load('assessments', jsonb_agg(jsonb_build_object('id','atl-as-'||substr(r.id,8),'u',r.unit_id,'d',jsonb_build_object('agent',r.data->>'agent','agentType',r.data->>'riskType','unit',r.unit_id,'sector',r.data->>'sector','jobrole',r.data->>'jobrole',
     'method',case r.data->>'agent' when 'Ruído' then 'NHO 01 (dosimetria)' when 'Calor' then 'NHO 06 (IBUTG)' else 'NHO 08 (amostragem)' end,
     'result',case r.data->>'agent' when 'Ruído' then 84+abs(hashtext(r.id))%9 when 'Calor' then 27+abs(hashtext(r.id))%5 when 'Fumos metálicos' then round((2+abs(hashtext(r.id))%5)::numeric,1) else round((0.5+(abs(hashtext(r.id))%20)/10.0)::numeric,1) end,
     'limit',case r.data->>'agent' when 'Ruído' then 85 when 'Calor' then 28 when 'Fumos metálicos' then 5 else 2.5 end,
     'uom',case r.data->>'agent' when 'Ruído' then 'dB(A)' when 'Calor' then '°C IBUTG' else 'mg/m³' end,'date',app.atl_d(-120),
     'instrument',case r.data->>'agent' when 'Ruído' then 'atl-in-1' when 'Calor' then 'atl-in-3' else 'atl-in-4' end,'nextDate',app.atl_d(case when abs(hashtext(r.id))%10=0 then 20 else 245 end))))) into vn
  from public.records r where r.tenant_id=vT and r.entity='risks' and r.data->>'agent' in ('Ruído','Calor','Fumos metálicos','Poeiras minerais') and split_part(r.unit_id,'-',3) in ('BR001','BR002','BR004','BR010');
  tot:=tot||jsonb_build_object('assessments',vn);

  -- Modelos de checklist (configuráveis)
  select app.atl_load('checklists', jsonb_agg(jsonb_build_object('id','atl-cl-'||g,'d',jsonb_build_object('name',nm,'kind',k,'norm',nr,'active',true,'items',it)))) into vn
  from (values (1,'Inspeção geral de área','Área','NR-01','Piso, passagens e rotas de fuga desobstruídos
Sinalização de segurança visível e íntegra
Organização e limpeza (5S)
Proteções de máquinas no lugar
Extintores e hidrantes acessíveis e inspecionados
Iluminação adequada
Uso correto de EPI pelos trabalhadores
Produtos químicos rotulados e armazenados'),
   (2,'Ponte rolante (pré-uso e periódica)','Equipamento','NR-11 / NR-12','Fim de curso de elevação funcionando
Freio de elevação e translação testados
Cabo de aço sem amassamentos ou fios rompidos
Gancho com trava de segurança
Botoeira com parada de emergência
Sinalização sonora e luminosa
Capacidade nominal visível'),
   (3,'Trabalho em altura e andaimes','Área','NR-35 / NR-18','Andaime com guarda-corpo e rodapé
Piso do andaime completo e travado
Linha de vida ou ancoragem certificada
Área abaixo isolada
Trabalhadores com cinturão inspecionado
PTA emitida e no local'),
   (4,'Painel elétrico e subestação','Equipamento','NR-10','Porta do painel fechada e sinalizada
Diagrama unifilar disponível
Sem partes energizadas expostas
Aterramento visível e íntegro
Termografia em dia
Acesso restrito a autorizados'),
   (5,'Correia transportadora','Equipamento','NR-12','Proteções de tambores e roletes
Cabo de emergência ao longo da correia
Chave de desalinhamento funcionando
Passarelas com guarda-corpo
Acúmulo de material derramado
Ponto de bloqueio (LOTO) identificado'),
   (6,'Empilhadeira (pré-uso)','Equipamento','NR-11','Buzina e alarme de ré
Cinto de segurança
Garfos sem trincas
Pneus em bom estado
Vazamentos hidráulicos
Operador com cartão de autorização'),
   (7,'Emergência e combate a incêndio','Área','NR-23','Extintores com carga e lacre
Hidrantes com mangueira e esguicho
Alarme testado
Rotas de fuga sinalizadas
Ponto de encontro identificado
Iluminação de emergência'),
   (8,'Armazenamento de produtos químicos','Área','NR-20 / NR-26','Rótulos GHS legíveis
FDS disponível no local
Bacia de contenção
Segregação de incompatíveis
Ventilação adequada
Kit de emergência para derrames'),
   (9,'Inspeção ambiental de área','Ambiental','ISO 14001 (referência)','Resíduos segregados por classe
Coletores identificados
Sem vazamentos de óleo
Canaletas e drenagem limpas
Emissões visíveis fora do padrão')) v(g,nm,k,nr,it);
  tot:=tot||jsonb_build_object('checklists',vn);
  return tot;
end $$;
revoke all on function app.atl_seed_b(), app.atl_people_ok() from public, anon, authenticated;

-- ================= PARTE C: PT/APR, inspeções, desvios, ações, ocorrências, HHT, DDS =================
create or replace function app.atl_seed_c() returns jsonb language plpgsql security definer set search_path='' as $$
declare vT uuid := app.atl_t(); vn int; tot jsonb := '{}'; chk jsonb := app.atl_ptchk(); jo text; jo2 text;
begin
  perform app.atl_people_ok();
  select id into jo from public.records where tenant_id=vT and entity='cworkers' and data->>'name'='João Santos';
  select id into jo2 from public.records where tenant_id=vT and entity='cworkers' and data->>'name'='Wellington Araújo Prates';
  -- Permissões de trabalho e APR (28): equipe, verificações, assinaturas, bloqueios e encerramento
  drop table if exists atl_pt;
  create temp table atl_pt(n int, code text, u text, sec text, act text, st text, ctr text, d int, link text);
  insert into atl_pt values
   (1,'APR','BR001','Manutenção de pontes rolantes','APR · troca do cabo de aço da ponte rolante PR-02 da Aciaria','Encerrada','atl-ct-02',-1,null),
   (2,'PTA','BR001','Manutenção de pontes rolantes','Manutenção em altura no caminho de rolamento da ponte rolante da Aciaria','Aguardando liberação','atl-ct-02',0,'heightpts'),
   (3,'PTE','BR001','Manutenção elétrica','Intervenção no CCM da Aciaria para troca de disjuntor','Liberada',null,0,'elecinst'),
   (4,'LOTO','BR001','Manutenção elétrica','Bloqueio do acionamento principal do laminador para troca de rolos','Liberada',null,0,'lotopts'),
   (5,'PTE','BR001','Manutenção elétrica','Manobra na subestação principal 138 kV (desenergização programada)','Aguardando liberação',null,1,'elecinst'),
   (6,'PET','BR001','ETE','Entrada no tanque de equalização da ETE para limpeza','Liberada','atl-ct-05',0,'confined'),
   (7,'PTQ','BR001','Soldagem','Soldagem de reforço em estrutura metálica da Aciaria','Liberada','atl-ct-09',0,'hotareas'),
   (8,'PTI','BR001','Lingotamento contínuo','Içamento de panela de aço para manutenção de refratário','Encerrada',null,-2,'liftequip'),
   (9,'PTM','BR001','Laminação a quente','Intervenção nas cadeiras de laminação (troca de cilindros)','Encerrada',null,-3,'machines'),
   (10,'PTA','BR001','Oficina central','Trabalho em telhado da oficina central para troca de telhas','Suspensa','atl-ct-04',-1,'heightpts'),
   (11,'PT','BR001','Aciaria','Limpeza industrial com hidrojateamento na Aciaria','Encerrada','atl-ct-05',-4,null),
   (12,'PTX','BR001','ETE','Escavação para reparo de tubulação de efluentes','Rascunho',null,2,null),
   (13,'PTA','BR002','Alto-forno','Inspeção na plataforma do topo do alto-forno','Encerrada',null,-5,'heightpts'),
   (14,'PET','BR002','Coqueria','Entrada na galeria de gás de coqueria para inspeção','Suspensa',null,-1,'confined'),
   (15,'PTQ','BR002','Caldeiraria','Corte a quente de chapas na caldeiraria','Encerrada','atl-ct-09',-6,'hotareas'),
   (16,'LOTO','BR004','Laminação de fio-máquina','Bloqueio do laminador para manutenção de guias','Encerrada',null,-2,'lotopts'),
   (17,'PTI','BR004','Lingotamento contínuo','Içamento de distribuidor do lingotamento','Liberada',null,0,'liftequip'),
   (18,'PTE','BR004','Manutenção elétrica','Troca de banco de capacitores na subestação','Encerrada','atl-ct-03',-8,'elecinst'),
   (19,'PTM','BR010','Correias transportadoras','Manutenção de correia transportadora TC-03 (troca de roletes)','Liberada',null,0,'lotopts'),
   (20,'PET','BR010','Moagem','Entrada no silo de minério para desobstrução','Aguardando liberação',null,1,'confined'),
   (21,'PT','BR010','Manutenção de equipamentos móveis','Manutenção de bombas da drenagem da mina','Encerrada','atl-ct-12',-3,null),
   (22,'PTA','BR010','Correias transportadoras','Manutenção em altura na galeria elevada da correia','Encerrada',null,-7,'heightpts'),
   (23,'PTQ','BR003','Galvanização','Trabalho a quente no pote de zinco (troca de rolo)','Encerrada',null,-4,'hotareas'),
   (24,'PTI','BR003','Armazenagem de produtos','Movimentação de bobinas com ponte rolante para inventário','Liberada',null,0,'liftequip'),
   (25,'PTE','BR001','Manutenção elétrica','Troca de iluminação do galpão de laminação (circuito energizado próximo)','Rascunho',null,1,'elecinst'),
   (26,'PT','BR001','Porto','Manutenção do carregador de navios (correia do píer)','Solicitada',null,2,null),
   (27,'PTA','BR004','Oficina central','Troca de telhas no galpão da oficina','Cancelada','atl-ct-04',-10,'heightpts'),
   (28,'PTE','BR001','Manutenção elétrica','Manutenção de painel da Laminação (eletricista com NR-10 vencida, liberação bloqueada)','Rascunho',null,1,'elecinst');
  update atl_pt set sec='Armazenagem' where u='BR003' and sec='Armazenagem de produtos';
  update atl_pt set sec='Laminação a frio' where n=24;
  select app.atl_load('permits', jsonb_agg(jsonb_build_object('id','atl-pt-'||lpad(p.n::text,2,'0'),'u','atl-un-'||p.u,'d',
    jsonb_build_object('number',case when p.st in ('Rascunho','Solicitada') then null else p.code||'-'||extract(year from current_date)||'-'||lpad((p.n*7)::text,4,'0') end,
      'kind',(array['PET · Entrada e trabalho em espaço confinado (NR-33)','PTA · Trabalho em altura (NR-35)','APR · Análise preliminar de risco','PT · Trabalho a quente','PT · Serviços em eletricidade (NR-10)','PT · Bloqueio de energias perigosas (LOTO)','PT · Içamento de cargas','PT · Máquinas e equipamentos (NR-12)','PT · Escavação','PT · Outras atividades'])
             [array_position(array['PET','PTA','APR','PTQ','PTE','LOTO','PTI','PTM','PTX','PT'],p.code)],
      'activity',p.act,'unit','atl-un-'||p.u,'sector',app.atl_sec(p.u,p.sec),'place',p.sec||' · '||(select data->>'name' from public.records where id='atl-un-'||p.u),
      'requester',coalesce(app.atl_okp(p.u,3,p.n),'atl-k-man1'),'approver',case p.u when 'BR001' then 'atl-k-tst1' when 'BR002' then 'atl-k-tst5' when 'BR004' then 'atl-k-tst3' when 'BR010' then 'atl-k-tst4' else 'atl-k-tst6' end,
      'from',app.atl_dt(p.d,7),'to',app.atl_dt(p.d, case when p.n=17 then 9 else 17 end),'status',p.st,
      'what',p.act,'how','Executar conforme procedimento padrão da área, APR discutida com a equipe e bloqueios aplicados quando aplicável.',
      'checks',case when p.st in ('Rascunho','Solicitada') then '{}'::jsonb else (select jsonb_object_agg(q,'Sim') from jsonb_array_elements_text(chk->'chk'->(case when p.code='PTX' then 'PTX' else p.code end)) q) end,
      'closeChecks',case when p.st='Encerrada' then (select jsonb_object_agg(q,true) from jsonb_array_elements_text(chk->'close') q) else '{}'::jsonb end,
      'closeNote',case when p.st='Encerrada' then 'Atividade concluída sem ocorrências. Área devolvida à operação.' end,
      'suspendNote',case when p.st='Suspensa' then case when p.n=10 then 'Suspensa por chuva e vento acima do limite.' else 'Suspensa: medição de CO acima do limite. Reavaliar ventilação.' end end,
      'contractors',case when p.ctr is null then '[]'::jsonb else jsonb_build_array(p.ctr) end,
      'aprRef',case when p.n=2 then 'atl-pt-01' end,
      'ppeList',case p.code when 'PTA' then '["atl-ppe-40","atl-ppe-41","atl-ppe-01"]' when 'PTE' then '["atl-ppe-21","atl-ppe-35","atl-ppe-28"]' when 'PTQ' then '["atl-ppe-07","atl-ppe-31","atl-ppe-18"]' when 'PET' then '["atl-ppe-48","atl-ppe-16","atl-ppe-40"]' else '["atl-ppe-01","atl-ppe-03","atl-ppe-25"]' end::jsonb,
      'gas',case when p.code='PET' and p.st<>'Rascunho' then jsonb_build_array(jsonb_build_object('at',app.atl_dt(p.d,7),'o2','20.9','lel','0','h2s','0','co',case when p.st='Suspensa' then '45' else '2' end,'by','Técnico de Segurança')) else '[]'::jsonb end,
      'steps',case when p.code='APR' then '[{"step":"Isolar a área e bloquear a ponte rolante (LOTO)","hazard":"Movimentação inesperada","control":"Bloqueio elétrico e mecânico com cadeado individual"},{"step":"Acessar o carro da ponte","hazard":"Queda de altura","control":"Linha de vida e cinturão com talabarte duplo"},{"step":"Substituir o cabo de aço","hazard":"Prensamento de mãos","control":"Luvas, ferramentas adequadas e comunicação por rádio"}]'::jsonb else '[]'::jsonb end,
      'team',case p.code
        when 'APR' then jsonb_build_array(jsonb_build_object('cw',jo2,'role','Participante'),jsonb_build_object('emp','atl-k-tst1','role','Coordenador da APR'))
        when 'PTA' then case when p.n=2 then jsonb_build_array(jsonb_build_object('cw',jo,'role','Executante'),jsonb_build_object('cw',jo2,'role','Executante'),jsonb_build_object('emp',app.atl_okp(p.u,3,1),'role','Supervisor'))
                         else jsonb_build_array(jsonb_build_object('emp',app.atl_okp(p.u,12,p.n),'role','Executante'),jsonb_build_object('emp',app.atl_okp(p.u,3,p.n),'role','Supervisor'),jsonb_build_object('emp',app.atl_okp(p.u,12,p.n+1),'role','Equipe de resgate')) end
        when 'PTE' then jsonb_build_array(jsonb_build_object('emp',case when p.n=28 then 'atl-k-ele2' when p.u='BR001' then 'atl-k-ele1' else app.atl_okp(p.u,13,p.n) end,'role','Executante'),jsonb_build_object('emp',case when p.u='BR001' then 'atl-k-man1' else app.atl_okp(p.u,3,p.n) end,'role','Supervisor'),jsonb_build_object('emp',app.atl_okp(p.u,13,p.n+2),'role','Responsável pela desenergização'))
        when 'LOTO' then jsonb_build_array(jsonb_build_object('emp',app.atl_okp(p.u,12,p.n),'role','Executante (cadeado individual)'),jsonb_build_object('emp',app.atl_okp(p.u,13,p.n),'role','Responsável pelo bloqueio'),jsonb_build_object('emp',app.atl_okp(p.u,9,p.n),'role','Operador da área'))
        when 'PET' then jsonb_build_array(jsonb_build_object('emp',app.atl_okp(p.u,50,1),'role','Trabalhador autorizado (entrante)'),jsonb_build_object('emp',app.atl_okp(p.u,16,p.n),'role','Trabalhador autorizado (entrante)'),jsonb_build_object('emp',app.atl_okp(p.u,19,p.n),'role','Vigia'),jsonb_build_object('emp',app.atl_okp(p.u,3,p.n),'role','Supervisor de entrada'),jsonb_build_object('emp',app.atl_okp(p.u,33,p.n),'role','Brigada de incêndio (ciência)'))
        when 'PTQ' then jsonb_build_array(jsonb_build_object('emp',app.atl_okp(p.u,17,p.n),'role','Executante'),jsonb_build_object('emp',app.atl_okp(p.u,19,p.n),'role','Vigia de fogo'),jsonb_build_object('emp',app.atl_okp(p.u,3,p.n),'role','Supervisor'),jsonb_build_object('emp',app.atl_okp(p.u,33,p.n),'role','Brigada de incêndio (ciência)'))
        when 'PTI' then jsonb_build_array(jsonb_build_object('emp',app.atl_okp(p.u,10,p.n),'role','Operador'),jsonb_build_object('emp',app.atl_okp(p.u,19,p.n),'role','Rigger / sinaleiro'),jsonb_build_object('emp',app.atl_okp(p.u,2,p.n),'role','Supervisor'))
        when 'PTM' then jsonb_build_array(jsonb_build_object('emp',app.atl_okp(p.u,12,p.n),'role','Executante'),jsonb_build_object('emp',app.atl_okp(p.u,3,p.n),'role','Supervisor'))
        else jsonb_build_array(jsonb_build_object('emp',app.atl_okp(p.u,12,p.n),'role','Executante'),jsonb_build_object('emp',app.atl_okp(p.u,3,p.n),'role','Supervisor')) end,
      'sigs',case when p.st in ('Rascunho','Solicitada') then '[]'::jsonb
        else jsonb_build_array(app.atl_sig('Requisitante da área','Emissão',app.atl_d(p.d)))
          || case when p.st in ('Liberada','Encerrada','Suspensa') then jsonb_build_array(app.atl_sig('Técnico de Segurança','Liberação',app.atl_d(p.d))) else '[]'::jsonb end
          || case when p.st='Encerrada' then jsonb_build_array(app.atl_sig('Requisitante da área','Encerramento',app.atl_d(p.d))) else '[]'::jsonb end end)
    || case when p.link is null then '{}'::jsonb else jsonb_build_object(
         case p.link when 'heightpts' then 'hpoint' when 'elecinst' then 'elec' when 'lotopts' then 'loto' when 'confined' then 'space' when 'hotareas' then 'hot' when 'liftequip' then 'lift' when 'machines' then 'mach' end,
         (select id from public.records x where x.tenant_id=vT and x.entity=p.link and x.unit_id='atl-un-'||p.u order by (x.data->>'sector')=app.atl_sec(p.u,p.sec) desc, x.id limit 1)) end))) into vn
  from atl_pt p;
  tot:=tot||jsonb_build_object('permits',vn);
  -- remove chaves nulas da equipe (pessoa não encontrada)
  update public.records set data=jsonb_set(data,'{team}',(select coalesce(jsonb_agg(t),'[]') from jsonb_array_elements(data->'team') t where t ? 'emp' and t->>'emp' is not null or t ? 'cw' and t->>'cw' is not null))
   where tenant_id=vT and entity='permits';
  update public.records r0 set data=jsonb_set(r0.data,'{team}',(select coalesce(jsonb_agg(t || case when r0.data->>'status' in ('Liberada','Encerrada','Suspensa') then jsonb_build_object('sig',app.atl_sig('Integrante da equipe','Ciência da equipe',left(r0.data->>'from',10))) else '{}'::jsonb end),'[]') from jsonb_array_elements(r0.data->'team') t))
   where r0.tenant_id=vT and r0.entity='permits';

  -- riggers e sinaleiros das PTs de içamento com autorização registrada
  select app.atl_load('operators', jsonb_agg(distinct jsonb_build_object('id','atl-opr-'||substr(t->>'emp',5),'u',r.unit_id,'d',jsonb_build_object('employee',t->>'emp','equipment','["Rigger / sinalização de cargas"]'::jsonb,
     'courseValid',app.atl_d(400),'asoValid',app.atl_d(200),'badge',true,'status','Autorizado')))) into vn
  from public.records r, jsonb_array_elements(r.data->'team') t where r.tenant_id=vT and r.entity='permits' and t->>'role' like 'Rigger%' and t->>'emp' is not null;
  -- Inspeções: 30 do cenário + histórico de 24 meses
  drop table if exists atl_in;
  create temp table atl_in as
  select g, case when g<=18 then 'BR001' else (array['BR002','BR004','BR010','BR003'])[1+g%4] end u,
     case when g<=10 then 'Concluída' when g<=15 then 'Concluída' when g<=20 then 'Aguardando correção' when g<=25 then 'Em andamento' else 'Programada' end st,
     case when g<=10 then 'ok' when g<=15 then 'nc' when g<=20 then 'nc' when g<=25 then 'and' else 'venc' end tp,
     (array[1,2,3,4,5,6,7,8,9])[1+g%9] cl from generate_series(1,30) g;
  insert into atl_in select 100+g, (array['BR001','BR002','BR003','BR004','BR010','BR005','BR006','BR007','BR008','BR009','AR001','MX001'])[1+g%12],'Concluída',case when g%3=0 then 'nc' else 'ok' end,1+g%9 from generate_series(1,600) g;
  select app.atl_load('inspections', jsonb_agg(jsonb_build_object('id','atl-ip-'||i.g,'u','atl-un-'||i.u,'d',jsonb_build_object(
     'title',c.data->>'name'||' · '||w.sname,'kind',c.data->>'kind','unit','atl-un-'||i.u,'sector',w.sector,'workplace',w.id,'place',w.name,'checklistRef',c.id,
     'inspector',case when i.u='BR001' then case when i.g%2=0 then 'atl-k-tst1' else 'atl-k-tst2' end when i.u='BR002' then 'atl-k-tst5' when i.u='BR004' then 'atl-k-tst3' when i.u='BR010' then 'atl-k-tst4' when i.u='BR003' then 'atl-k-tst6' when i.u='AR001' then 'atl-k-tst7' when i.u='MX001' then 'atl-k-tst8' else coalesce(app.atl_okp(i.u,25,1),'atl-k-tst1') end,
     'date',app.atl_d(case when i.g>100 then -((i.g-100)*730/600) when i.tp='venc' then -3-i.g%5 when i.tp='and' then 0 when i.g<=10 then -i.g when i.g<=20 then -i.g+5 else 0 end),
     'time',lpad((7+i.g%9)::text,2,'0')||':30','status',case when i.st='Aguardando correção' then 'Concluída' else i.st end,'stage',i.st,
     'checklist',array_length(string_to_array(c.data->>'items',E'\n'),1),'nonconform',case when i.tp='nc' then 1+i.g%2 else 0 end,
     'riskLevel',case when i.tp='nc' then case when i.g%4=0 then 'Alto' else 'Moderado' end end,
     'owner',case when i.tp='nc' then w.mgr end,'due',case when i.tp='nc' then app.atl_d(case when i.g between 16 and 20 then 7+i.g%5 when i.g>100 then -((i.g-100)*365/300)+15 else 10 end) end,
     'items',case when i.tp in ('ok','nc') then (select jsonb_agg(jsonb_build_object('q',q,'a',case when i.tp='nc' and o<=1+i.g%2 then 'NC' else 'C' end,'note',case when i.tp='nc' and o<=1+i.g%2 then 'Não conformidade registrada em campo (demonstração).' end)) from unnest(string_to_array(c.data->>'items',E'\n')) with ordinality z(q,o)) else '[]'::jsonb end,
     'findings',case when i.tp='nc' then 'Itens não conformes registrados com foto ilustrativa e tratativa aberta.' when i.tp='ok' then 'Sem não conformidades.' end,
     'confirmBy',case when i.tp in ('ok','nc') then 'Confirmação eletrônica do responsável da área (demonstrativa)' end)))) into vn
  from atl_in i join public.records c on c.id='atl-cl-'||i.cl
  join (select w.id, w.data->>'sector' sector, w.data->>'name' name, s.name sname, s.mgr, w.unit_id, row_number() over (partition by w.unit_id order by abs(hashtext(w.id))) k from public.records w join atl_s s on s.id=w.data->>'sector' where w.tenant_id=vT and w.entity='workplaces') w
    on w.unit_id='atl-un-'||i.u and w.k=1+(i.g*7)%30;
  tot:=tot||jsonb_build_object('inspections',vn);

  -- Desvios gerados das NCs das inspeções + desvios avulsos
  select app.atl_load('deviations', jsonb_agg(jsonb_build_object('id','atl-dvn-'||substr(r.id,8)||'-'||it.o,'u',r.unit_id,'d',jsonb_build_object('description',it.v->>'q'||' · não conforme','details','Gerado automaticamente a partir da inspeção '||(r.data->>'title')||'.',
     'kind','Condição insegura','unit',r.unit_id,'sector',r.data->>'sector','location',r.data->>'place','date',r.data->>'date','reporter',r.data->>'inspector','severity',case when r.data->>'riskLevel'='Alto' then 'Alta' else 'Média' end,
     'action','Corrigir a condição e anexar evidência.','owner',r.data->>'owner','due',r.data->>'due','status',case when r.data->>'stage'='Aguardando correção' then 'Em tratamento' when (r.data->>'due')::date<current_date-20 then 'Encerrado' else 'Em tratamento' end,
     'srcEnt','inspections','srcId',r.id)))) into vn
  from public.records r cross join lateral jsonb_array_elements(r.data->'items') with ordinality it(v,o) where r.tenant_id=vT and r.entity='inspections' and it.v->>'a'='NC';
  tot:=tot||jsonb_build_object('deviations_ncs',vn);
  select app.atl_load('deviations', jsonb_agg(jsonb_build_object('id','atl-dv-'||g,'u','atl-un-'||u,'d',jsonb_build_object('description',(array['Trabalhador sem protetor auricular em área de ruído','Material obstruindo rota de fuga','Proteção de correia removida','Empilhadeira acima da velocidade','Vazamento de óleo hidráulico no piso','Uso correto de EPI pela equipe (positivo)','Iluminação deficiente em passarela','Extintor sem lacre'])[1+g%8],
     'details','Registro fictício de campo para demonstração.','kind',case when g%8=5 then 'Observação positiva' when g%8 in (0,3) then 'Ato inseguro' else 'Condição insegura' end,'unit','atl-un-'||u,'sector',(select id from atl_s where unit='atl-un-'||u order by rn offset g%20 limit 1),
     'date',app.atl_d(-g%60),'reporter',coalesce(app.atl_okp(u,25,g),'atl-k-tst1'),'severity',(array['Baixa','Média','Alta','Média'])[1+g%4],'owner',(select mgr from atl_s where unit='atl-un-'||u order by rn offset g%20 limit 1),'due',app.atl_d(15-g%30),
     'status',case when g%8=5 then 'Encerrado' when g%3=0 then 'Aberto' when g%3=1 then 'Em tratamento' else 'Tratado' end)))) into vn
  from (select g,(array['BR001','BR002','BR004','BR010','BR003','BR005'])[1+g%6] u from generate_series(1,80) g) x;

  -- Ocorrências (24 meses), investigações e horas-homem (denominador TF/TG)
  drop table if exists atl_inc;
  create temp table atl_inc as
  select u.code, u.hc, m, k.kind, s, abs(hashtext(u.code||m||k.kind||s||'b'))%10000 h, k.rate
  from (select split_part(id,'-',3) code, (data->>'headcount')::int hc from public.records where tenant_id=vT and entity='units') u
  cross join generate_series(0,23) m cross join (values ('Acidente com afastamento',0.9),('Acidente sem afastamento',2.2),('Quase acidente',9.0),('Primeiros socorros',3.0),('Incidente',1.5)) k(kind,rate)
  cross join generate_series(1,6) s;
  delete from atl_inc where h >= (rate*hc/8450.0/6.0)*10000;
  select app.atl_load('incidents', jsonb_agg(jsonb_build_object('id','atl-oc-'||code||'-'||m||'-'||substr(md5(kind),1,4)||s,'u','atl-un-'||code,'d',jsonb_build_object(
     'title',(case kind when 'Acidente com afastamento' then (array['Prensamento de mão em rolo de correia','Queimadura por projeção de escória','Fratura no pé por queda de peça','Corte profundo no antebraço em chapa'])[1+h%4]
                 when 'Acidente sem afastamento' then (array['Corte superficial no dedo','Torção do tornozelo em escada','Contusão no ombro','Partícula no olho'])[1+h%4]
                 when 'Quase acidente' then (array['Queda de peça de andaime sem atingir ninguém','Empilhadeira quase colide com pedestre','Carga balançou durante içamento','Vazamento de gás detectado pelo detector'])[1+h%4]
                 when 'Primeiros socorros' then 'Atendimento ambulatorial (curativo)' else 'Dano material sem vítima' end),
     'kind',kind,'date',(date_trunc('month',current_date) - make_interval(months=>m) + make_interval(days=>(h%27)))::date::text,'unit','atl-un-'||code,
     'sector',(select id from atl_s where unit='atl-un-'||code order by rn offset h%15 limit 1),
     'employee',case when kind like 'Acidente%' or kind='Primeiros socorros' then (select id from atl_p where unit='atl-un-'||code and id like 'atl-e-%' order by ra offset h%200 limit 1) end,
     'daysLost',case when kind='Acidente com afastamento' then 5+h%40 else 0 end,'daysDebited',case when kind='Acidente com afastamento' and code='BR002' and m=14 and s=1 then 300 else 0 end,
     'cause',(array['Método','Máquina','Material','Mão de obra','Meio ambiente','Medição'])[1+h%6],'cat',case when kind like 'Acidente%' then 'CAT-FICT-'||lpad((h)::text,5,'0') end,
     'description','Ocorrência fictícia registrada para demonstração.','status',case when m=0 then 'Em investigação' when m=1 and kind like 'Acidente%' then 'Em investigação' else 'Concluída' end)))) into vn
  from atl_inc where (date_trunc('month',current_date) - make_interval(months=>m) + make_interval(days=>(h%27)))::date <= current_date;
  tot:=tot||jsonb_build_object('incidents',vn);
  select app.atl_load('investigations', jsonb_agg(jsonb_build_object('id','atl-iv-'||substr(r.id,8),'u',r.unit_id,'d',jsonb_build_object('incident',r.id,'method',(array['5 Porquês','Ishikawa','Árvore de causas'])[1+abs(hashtext(r.id))%3],
     'leader',case split_part(r.unit_id,'-',3) when 'BR001' then 'atl-k-eng1' when 'BR002' then 'atl-k-eng2' when 'BR004' then 'atl-k-eng3' when 'BR010' then 'atl-k-eng4' when 'BR003' then 'atl-k-eng5' else 'atl-k-dirq' end,
     'why1','Contato com a fonte de energia durante a tarefa.','why2','Proteção ou bloqueio não aplicado na etapa.','why3','Procedimento não previa a etapa de ajuste.','why4','Análise de risco da tarefa desatualizada.','why5','Gestão de mudanças não acionada na alteração do processo.',
     'conclusion',case when r.data->>'status'='Concluída' then 'Causa raiz em gestão de mudanças; plano de ação aberto e eficácia verificada.' else 'Investigação em andamento.' end,'date',case when r.data->>'status'='Concluída' then (((r.data->>'date')::date)+12)::text end)))) into vn
  from public.records r where r.tenant_id=vT and r.entity='incidents' and r.data->>'kind' like 'Acidente%';
  tot:=tot||jsonb_build_object('investigations',vn);
  select app.atl_load('hours', jsonb_agg(jsonb_build_object('id','atl-hh-'||u.code||'-'||m||'-'||k,'u','atl-un-'||u.code,'d',jsonb_build_object('unit','atl-un-'||u.code,'month',to_char(current_date - make_interval(months=>m),'YYYY-MM'),'kind',k,
     'workers',case k when 'Próprios' then u.hc else u.tc end,'dailyHours',8.8,'days',21,'overtime',0,'absent',0,'hht',round((case k when 'Próprios' then u.hc else u.tc end)*8.8*21),'source','Folha de ponto (fictícia)')))) into vn
  from (select split_part(id,'-',3) code, (data->>'headcount')::int hc, (select count(*) from public.records w where w.tenant_id=vT and w.entity='cworkers' and w.unit_id=u0.id) tc from public.records u0 where tenant_id=vT and entity='units') u
  cross join generate_series(0,23) m cross join (values ('Próprios'),('Terceiros')) kk(k) where m>0 or extract(day from current_date)>=1;
  tot:=tot||jsonb_build_object('hours',vn);

  -- Planos de ação (inspeções, investigações, riscos, desvios)
  select app.atl_load('actions', jsonb_agg(x)) into vn from (
    select jsonb_build_object('id','atl-ac-'||substr(r.id,8),'u',r.unit_id,'d',jsonb_build_object('title','Corrigir não conformidades da inspeção: '||(r.data->>'title'),'origin','Inspeção','kind','Corretiva','unit',r.unit_id,'owner',r.data->>'owner','approver',r.data->>'inspector',
      'due',r.data->>'due','priority',case when r.data->>'riskLevel'='Alto' then 'Alta' else 'Média' end,'where',r.data->>'place','how','Corrigir a condição, registrar evidência fotográfica e solicitar validação ao TST.',
      'status',case when r.data->>'stage'='Aguardando correção' then 'Em andamento' when (r.data->>'due')::date < current_date-30 then 'Eficácia validada' when (r.data->>'due')::date < current_date then 'Concluída' else 'Aberta' end,
      'srcEnt','inspections','srcId',r.id,'evidence',case when (r.data->>'due')::date < current_date then 'Foto da correção anexada (ilustrativa).' end)) x
    from public.records r where r.tenant_id=vT and r.entity='inspections' and (r.data->>'nonconform')::int>0
    union all
    select jsonb_build_object('id','atl-ac-'||substr(r.id,8),'u',r.unit_id,'d',jsonb_build_object('title','Ação da investigação: eliminar causa raiz ('||(i.data->>'title')||')','origin','Acidente/incidente','kind','Corretiva','unit',r.unit_id,'owner',(select mgr from atl_s where id=i.data->>'sector'),'approver',r.data->>'leader',
      'due',(((i.data->>'date')::date)+45)::text,'priority','Alta','how','Revisar procedimento, APR da tarefa e treinar a equipe.',
      'status',case when ((i.data->>'date')::date)+45 < current_date - 30 then 'Eficácia validada' when ((i.data->>'date')::date)+45 < current_date then case when abs(hashtext(r.id))%5=0 then 'Em andamento' else 'Concluída' end else 'Aberta' end,'srcEnt','investigations','srcId',r.id))
    from public.records r join public.records i on i.id=r.data->>'incident' where r.tenant_id=vT and r.entity='investigations'
    union all
    select jsonb_build_object('id','atl-ac-rk-'||substr(r.id,8),'u',r.unit_id,'d',jsonb_build_object('title','Reduzir exposição: '||(r.data->>'hazard'),'origin','Risco/PGR','kind','Preventiva','unit',r.unit_id,'owner',(select mgr from atl_s where id=r.data->>'sector'),'approver','atl-k-eng1',
      'due',app.atl_d(case when abs(hashtext(r.id))%4=0 then -12 else 40 end),'priority','Alta','how',r.data->>'measures','status',case when abs(hashtext(r.id))%4=0 then 'Em andamento' else 'Aberta' end,'srcEnt','risks','srcId',r.id))
    from public.records r where r.tenant_id=vT and r.entity='risks' and (r.data->>'prob')::int*(r.data->>'sev')::int>=16) z;
  tot:=tot||jsonb_build_object('actions',vn);
  update public.records set data=data||'{"title":"Ampliar captação secundária de fumos na Aciaria (ATL-AC-FUMOS)","status":"Em andamento","cost":480000}'::jsonb||jsonb_build_object('due',app.atl_d(25),'owner','atl-k-prod1')
   where tenant_id=vT and entity='actions' and data->>'srcEnt'='risks' and data->>'srcId' in (select id from public.records where tenant_id=vT and entity='risks' and data->>'agent'='Fumos metálicos' and data->>'sector'=app.atl_sec('BR001','Aciaria'));

  -- DDS: 60 com lista de presença (últimos 45 dias) + histórico mensal
  select app.atl_load('dds', jsonb_agg(jsonb_build_object('id','atl-ds-'||g,'u','atl-un-'||u,'d',jsonb_build_object('topic',t.data->>'title','libRef',t.id,'unit','atl-un-'||u,'department',s.dep,'sector',s.id,'date',app.atl_d(-(g*3)/4),
     'leader',case when u='BR001' and g%2=0 then 'atl-k-tst1' else s.mgr end,'participants',(select jsonb_agg(p.id) from atl_p p where p.sector=s.id and p.rs between 2 and 9+g%6),
     'attendees',(select count(*) from atl_p p where p.sector=s.id and p.rs between 2 and 9+g%6),'content',left(t.data->>'text',400),'notes','Lista de presença com confirmação eletrônica (demonstrativa).','evidence','Foto ilustrativa do DDS (não é evidência real).',
     'actionsNote',case when g%7=0 then 'Equipe apontou falta de sinalização; registrado desvio.' end)))) into vn
  from (select g,(array['BR001','BR001','BR002','BR004','BR010','BR003'])[1+g%6] u from generate_series(1,60) g) x
  join lateral (select * from atl_s where unit='atl-un-'||x.u and name not in ('Gerência da unidade','Controladoria') order by rn offset (x.g*5)%25 limit 1) s on true
  join lateral (select * from public.records where tenant_id=vT and entity='ddslib' order by id offset x.g%16 limit 1) t on true;
  tot:=tot||jsonb_build_object('dds',vn);
  select app.atl_load('dds', jsonb_agg(jsonb_build_object('id','atl-dsh-'||u.code||'-'||m||'-'||k,'u','atl-un-'||u.code,'d',jsonb_build_object('topic',(array['Uso correto de EPI','Trabalho em altura','Bloqueio de energia','Movimentação de cargas','Prevenção de incêndios','Exposição a ruído','Produtos químicos','Organização e limpeza','Riscos de atropelamento','Proteção de mãos','Ergonomia','Espaços confinados'])[1+(m+k)%12],
     'unit','atl-un-'||u.code,'date',(date_trunc('month',current_date)-make_interval(months=>m)+make_interval(days=>k*6))::date::text,'attendees',8+(m*k)%10,'leader',(select id from atl_p where unit='atl-un-'||u.code and jr='atl-jr-25' limit 1))))) into vn
  from (select split_part(id,'-',3) code from public.records where tenant_id=vT and entity='units') u cross join generate_series(2,23) m cross join generate_series(1,4) k;
  return tot;
end $$;
revoke all on function app.atl_seed_c() from public, anon, authenticated;

select app.atl_seed_b();
select app.atl_seed_c();
