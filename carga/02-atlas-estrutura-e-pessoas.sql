-- iNOVA QSSMA · Empresa demo Grupo Metalúrgico Atlas (fictícia) · arquivo 02 de 05
-- Colar inteiro no Supabase > SQL Editor e clicar em Run. Pode rodar de novo sem duplicar dados.
-- Pré-requisito: arquivo 01 já executado.

-- 0009 · Empresa-demo "Grupo Metalúrgico Atlas" (100% fictícia) · parte 1: estrutura, pessoas e terceiros
-- Carga idempotente: ids determinísticos com prefixo "atl-"; rodar de novo atualiza sem duplicar.
-- Datas relativas a current_date: rodar de novo antes de uma apresentação renova a linha do tempo.
-- Não usa dados reais de nenhuma empresa. CPF não é preenchido; documentos são identificadores fictícios.

create or replace function app.atl_t() returns uuid language sql immutable as $$ select 'a71a5000-0000-4000-8000-000000000001'::uuid $$;

-- grava um lote: cada item {id, u (unidade, opcional), d (dados)}
create or replace function app.atl_load(ent text, arr jsonb) returns int language plpgsql security definer set search_path='' as $$
declare n int;
begin
  insert into public.records(id,tenant_id,entity,unit_id,data)
  select x->>'id', app.atl_t(), ent, case when ent='units' then x->>'id' else coalesce(x->>'u', x->'d'->>'unit') end,
         jsonb_strip_nulls(x->'d') || '{"demo":true}'::jsonb
  from jsonb_array_elements(coalesce(arr,'[]'::jsonb)) x
  on conflict (id) do update set data=excluded.data, unit_id=excluded.unit_id, deleted_at=null
    where public.records.tenant_id=app.atl_t() and (public.records.data is distinct from excluded.data or public.records.deleted_at is not null);
  get diagnostics n = row_count; return n;
end $$;

-- dia relativo em texto (AAAA-MM-DD)
create or replace function app.atl_d(n bigint) returns text language sql stable as $$ select (current_date + n::int)::text $$;
create or replace function app.atl_dt(n bigint, h bigint) returns text language sql stable as $$ select to_char(current_date + n::int + make_interval(hours => h::int), 'YYYY-MM-DD"T"HH24:MI') $$;

create or replace function app.atl_seed_base() returns jsonb language plpgsql security definer set search_path='' as $$
declare
  vT uuid := app.atl_t();
  BF text[] := array['Ana','Bruno','Carla','Daniel','Eduarda','Felipe','Gabriela','Henrique','Isabela','João','Karina','Leonardo','Mariana','Natália','Otávio','Paula','Rafael','Sabrina','Tiago','Vanessa','Wesley','Yasmin','André','Beatriz','César','Débora','Elias','Fernanda','Gustavo','Heloísa','Igor','Jéssica','Kléber','Lívia','Mateus','Nívea','Osvaldo','Priscila','Ricardo','Sílvia','Thales','Úrsula','Vítor','Adriana','Caio','Daniela','Fábio','Gisele','Hugo','Ingrid','Júlio','Letícia','Márcio','Patrícia','Renan','Simone','Tânia','Valter','Lucas','Camila','Rodrigo','Aline','Sérgio','Cristiane','Wagner','Luana','Alex','Elaine','Marcelo','Raquel'];
  BS text[] := array['Silva','Santos','Oliveira','Souza','Rodrigues','Ferreira','Alves','Pereira','Lima','Gomes','Costa','Ribeiro','Martins','Carvalho','Almeida','Lopes','Soares','Fernandes','Vieira','Barbosa','Rocha','Dias','Nascimento','Andrade','Moreira','Nunes','Marques','Machado','Mendes','Freitas','Cardoso','Ramos','Gonçalves','Santana','Teixeira','Araújo','Pinto','Correia','Batista','Moura','Campos','Cavalcanti','Monteiro','Duarte','Cunha','Rezende','Toledo','Bastos','Prates','Siqueira','Assis','Brandão','Coelho','Fonseca','Guimarães','Lacerda','Medeiros','Pacheco','Queiroz','Viana'];
  SF text[] := array['Agustín','Valentina','Santiago','Camila','Matías','Lucía','Facundo','Florencia','Joaquín','Martina','Diego','Sofía','Emiliano','Ximena','Rodrigo','Daniela','Alejandro','Fernanda','Mauricio','Paola','Gonzalo','Renata','Ignacio','Mariana','Tomás','Guadalupe','Esteban','Carolina','Iván','Natalia'];
  SS text[] := array['González','Rodríguez','Fernández','López','Martínez','García','Pérez','Sánchez','Romero','Díaz','Álvarez','Torres','Ruiz','Ramírez','Flores','Herrera','Medina','Castro','Vargas','Morales','Ortiz','Garza','Treviño','Villarreal','Cantú','Benítez','Acosta','Molina','Suárez','Rojas'];
  vn int; tot jsonb := '{}'::jsonb;
begin
  -- 1. Cliente (tenant) isolado, plano Enterprise, demonstração
  insert into public.tenants(id,name,cnpj,plan,status,seats,modules,demo)
  values (vT,'Grupo Metalúrgico Atlas',null,'Enterprise','Ativo',60,'{}',true)
  on conflict (id) do update set name=excluded.name, plan='Enterprise', status='Ativo', demo=true, seats=greatest(public.tenants.seats,60);
  insert into public.tenant_billing(tenant_id,base_fee,extra_fee,impl_fee,impl_paid,impl_stage,contract_start,billing_status,seats_initial,notes)
  values (vT,2990,39,2500,false,'Operação assistida',current_date-30,'Isento',60,'Ambiente demonstrativo. Dados fictícios. Sem cobrança.')
  on conflict (tenant_id) do update set notes=excluded.notes, billing_status='Isento';
  insert into public.tenant_settings(tenant_id,display_name,timezone)
  values (vT,'Grupo Metalúrgico Atlas','America/Sao_Paulo')
  on conflict (tenant_id) do update set display_name=excluded.display_name;

  -- 2. Tabelas de apoio (temporárias, só durante a carga)
  drop table if exists atl_u; drop table if exists atl_tpl; drop table if exists atl_jr; drop table if exists atl_key;
  create temp table atl_u(code text, name text, city text, state text, country text, comp text, tpl text, hc int, q int, det boolean, act text, ord int);
  insert into atl_u values
   ('BR001','Atlas Tubarão','Serra','Espírito Santo','Brasil','atl-co-1','INT',1850,22,true,'Siderurgia integrada · aços planos (placas e bobinas a quente)',1),
   ('BR002','Atlas Pecém','São Gonçalo do Amarante','Ceará','Brasil','atl-co-1','INT',780,12,true,'Siderurgia integrada · placas',2),
   ('BR003','Atlas Vega','São Francisco do Sul','Santa Catarina','Brasil','atl-co-1','TRF',620,9,true,'Transformação de aço · laminação a frio e galvanização',3),
   ('BR004','Atlas Monlevade','João Monlevade','Minas Gerais','Brasil','atl-co-2','LNI',980,14,true,'Aços longos integrada · fio-máquina',4),
   ('BR005','Atlas Juiz de Fora','Juiz de Fora','Minas Gerais','Brasil','atl-co-2','LNG',640,9,false,'Aços longos · aciaria elétrica e laminação',5),
   ('BR006','Atlas Piracicaba','Piracicaba','São Paulo','Brasil','atl-co-2','LNG',560,8,false,'Aços longos · vergalhões',6),
   ('BR007','Atlas Barra Mansa','Barra Mansa','Rio de Janeiro','Brasil','atl-co-2','LNG',520,8,false,'Aços longos · perfis e barras',7),
   ('BR008','Atlas Resende','Resende','Rio de Janeiro','Brasil','atl-co-2','LNG',410,6,false,'Aços longos · laminação de perfis',8),
   ('BR009','Atlas Mineração Andrade','Bela Vista de Minas','Minas Gerais','Brasil','atl-co-3','MIN',450,8,false,'Mineração de ferro · lavra e beneficiamento',9),
   ('BR010','Atlas Mineração Azul','Itatiaiuçu','Minas Gerais','Brasil','atl-co-3','MIN',520,10,true,'Mineração de ferro · lavra, beneficiamento e barragem',10),
   ('AR001','Atlas Acindar','Villa Constitución','Santa Fe','Argentina','atl-co-4','LNG',640,10,false,'Aços longos · aciaria elétrica e laminação',11),
   ('MX001','Atlas Monterrey','Monterrey','Nuevo León','México','atl-co-5','TRF',480,8,false,'Transformação de aço · corte, trefilação e acabamento',12);

  -- templates: tpl, ordem do depto, depto, tipo (P produção, M manutenção, L logística, I infraestrutura, Q QSSMA, A administrativo), setores
  create temp table atl_tpl(tpl text, dord int, dept text, kind text, sectors text);
  insert into atl_tpl values
   ('INT',1,'Produção','P','Coqueria|Pátio de carvão|Sinterização|Alto-forno|Casa de corrida|Aciaria|Convertedores|Refino secundário|Lingotamento contínuo|Laminação a quente|Acabamento|Pátio de placas|Pátio de bobinas'),
   ('INT',2,'Manutenção','M','Oficina mecânica|Manutenção elétrica|Instrumentação|Automação industrial|Caldeiraria|Soldagem|Manutenção de pontes rolantes|Oficina central'),
   ('INT',3,'Logística','L','Recebimento de matérias-primas|Pátio de matérias-primas|Movimentação interna|Ferrovia|Porto|Expedição|Armazenagem'),
   ('INT',4,'Infraestrutura','I','Subestações|Sala elétrica|Casa de bombas|Compressores|ETA|ETE|Torres de resfriamento|Oficinas de apoio|Almoxarifado|Restaurante|Vestiários'),
   ('LNI',1,'Produção','P','Pátio de matérias-primas|Sinterização|Alto-forno|Aciaria|Lingotamento contínuo|Laminação de fio-máquina|Acabamento|Expedição de produtos'),
   ('LNG',1,'Produção','P','Pátio de sucata|Aciaria elétrica|Forno panela|Lingotamento contínuo|Laminação de barras e perfis|Acabamento|Expedição de produtos'),
   ('TRF',1,'Produção','P','Recebimento de bobinas|Decapagem|Laminação a frio|Recozimento|Galvanização|Corte longitudinal|Corte transversal|Acabamento e embalagem'),
   ('MIN',1,'Operação de mina','P','Lavra|Perfuração e desmonte|Transporte de minério|Pátio de estocagem'),
   ('MIN',2,'Beneficiamento','P','Britagem primária|Britagem secundária|Peneiramento|Moagem|Concentração magnética|Filtragem|Correias transportadoras|Laboratório químico'),
   ('MIN',3,'Manutenção','M','Manutenção de equipamentos móveis|Manutenção de planta|Manutenção elétrica|Lubrificação'),
   ('MIN',4,'Geotecnia e barragem','I','Barragem de rejeitos|Geotecnia e hidrogeologia|Drenagem'),
   ('MIN',5,'Logística','L','Expedição ferroviária|Balança rodoviária');
  insert into atl_tpl select t,2,'Manutenção','M','Oficina mecânica|Manutenção elétrica|Automação industrial|Caldeiraria e soldagem|Manutenção de pontes rolantes' from unnest(array['LNI','LNG']) t;
  insert into atl_tpl select t,3,'Logística','L','Recebimento de sucata|Movimentação interna|Armazenagem|Expedição rodoviária' from unnest(array['LNI','LNG']) t;
  insert into atl_tpl select t,4,'Infraestrutura','I','Subestação|Casa de bombas|Compressores|ETA|ETE|Almoxarifado|Restaurante' from unnest(array['LNI','LNG']) t;
  insert into atl_tpl values ('TRF',2,'Manutenção','M','Oficina mecânica|Manutenção elétrica|Automação industrial|Manutenção de pontes rolantes'),
   ('TRF',3,'Logística','L','Movimentação interna|Expedição|Armazenagem'),('TRF',4,'Infraestrutura','I','Subestação|Casa de bombas|Compressores|ETE|Almoxarifado|Restaurante');
  insert into atl_tpl select t,8,'QSSMA','Q','Segurança do Trabalho|Saúde Ocupacional|Meio Ambiente|Qualidade|Segurança Patrimonial|Brigada de Emergência' from unnest(array['INT','LNI','LNG','TRF','MIN']) t;
  insert into atl_tpl select t,9,'Administrativo','A','Gerência da unidade|Recursos Humanos|Suprimentos e compras|Controladoria' from unnest(array['INT','LNI','LNG','TRF','MIN']) t;

  -- funções (cargos)
  create temp table atl_jr(c int, name text, cbo text);
  insert into atl_jr values (1,'Gerente de unidade','1414-10'),(2,'Supervisor de produção','3102-05'),(3,'Supervisor de manutenção','9101-05'),(4,'Operador de coqueria','8212-05'),(5,'Operador de sinterização','8212-10'),(6,'Operador de alto-forno','8212-15'),(7,'Operador de aciaria','8213-05'),(8,'Operador de lingotamento contínuo','8213-10'),(9,'Operador de laminação','8214-05'),(10,'Operador de ponte rolante','7822-20'),(11,'Operador de empilhadeira','7822-05'),(12,'Mecânico de manutenção','9113-05'),(13,'Eletricista de manutenção','9511-05'),(14,'Instrumentista','9131-05'),(15,'Técnico de automação','3003-05'),(16,'Caldeireiro','7244-40'),(17,'Soldador','7243-15'),(18,'Maquinista ferroviário','7832-05'),(19,'Operador de pátio e logística','7832-25'),(20,'Conferente de expedição','4141-05'),(21,'Operador de ETA/ETE','8621-55'),(22,'Operador de utilidades','8621-20'),(23,'Almoxarife','4141-10'),(24,'Cozinheiro industrial','5132-05'),(25,'Técnico de Segurança do Trabalho','3516-05'),(26,'Engenheiro de Segurança do Trabalho','2149-15'),(27,'Médico do Trabalho','2251-40'),(28,'Enfermeiro do Trabalho','2235-30'),(29,'Técnico de Enfermagem do Trabalho','3222-05'),(30,'Analista ambiental','2140-05'),(31,'Inspetor de qualidade','3912-05'),(32,'Vigilante patrimonial','5173-30'),(33,'Bombeiro civil (brigada profissional)','5171-10'),(34,'Analista de RH','2524-05'),(35,'Comprador','3542-05'),(36,'Analista administrativo','2521-05'),(37,'Operador de equipamentos móveis de mina','7151-15'),(38,'Operador de britagem e peneiramento','7121-05'),(39,'Operador de moagem e concentração','7121-10'),(40,'Técnico de laboratório','3011-05'),(41,'Técnico em geotecnia','3125-05'),(42,'Operador de decapagem','8214-10'),(43,'Operador de galvanização','7232-15'),(44,'Operador de corte e acabamento','7211-05'),(45,'Diretor executivo (CEO)','1210-10'),(46,'Coordenador de QSSMA','1427-05'),(47,'Lubrificador','9193-10'),(48,'Diretor corporativo de QSSMA','1210-10'),(49,'Gerente regional','1414-10'),(50,'Auxiliar de limpeza industrial','5143-20'),(51,'Motorista de caminhão','7825-10'),(52,'Montador de andaimes','7152-10'),(53,'Inspetor de equipamentos (END)','3912-15'),(54,'Assistente de QSSMA','4110-10');
  select app.atl_load('jobroles', jsonb_agg(jsonb_build_object('id','atl-jr-'||lpad(c::text,2,'0'),'d',jsonb_build_object('name',name,'cbo',cbo,'description','Função fictícia do Grupo Atlas para demonstração.')))) into vn from atl_jr; tot:=tot||jsonb_build_object('jobroles',vn);

  -- 3. Empresas legais e unidades
  select app.atl_load('companies', jsonb_agg(jsonb_build_object('id',id,'d',jsonb_build_object('name',nm,'cnpj',doc,'group','Grupo Metalúrgico Atlas','country',ct,'code',cd,'cnae',cn,'grauRisco','4','status','Ativa','description',ds)))) into vn
  from (values ('atl-co-1','Atlas Aços Planos do Brasil S.A. (fictícia)','FICT-BR-0001','Brasil','ATL-BR-PL','2411-3/00','Siderurgia integrada de aços planos'),
               ('atl-co-2','Atlas Aços Longos do Brasil S.A. (fictícia)','FICT-BR-0002','Brasil','ATL-BR-LG','2423-7/01','Aços longos, vergalhões, fio-máquina e perfis'),
               ('atl-co-3','Atlas Mineração Ltda. (fictícia)','FICT-BR-0003','Brasil','ATL-BR-MN','0710-3/01','Extração e beneficiamento de minério de ferro'),
               ('atl-co-4','Atlas Acindar S.A. (fictícia)','FICT-AR-0001','Argentina','ATL-AR','Não se aplica','Aços longos na Argentina'),
               ('atl-co-5','Atlas Aceros de México S.A. de C.V. (fictícia)','FICT-MX-0001','México','ATL-MX','Não se aplica','Transformação de aço no México')) v(id,nm,doc,ct,cd,cn,ds);
  tot:=tot||jsonb_build_object('companies',vn);
  select app.atl_load('units', jsonb_agg(jsonb_build_object('id','atl-un-'||code,'d',jsonb_build_object('name',name,'code',code,'company',comp,'city',city||'/'||state,'state',state,'country',country,'headcount',hc,'activity',act,'status','Ativa','manager','atl-k-gm-'||code,
     'description',act||'. Unidade fictícia do Grupo Metalúrgico Atlas, criada para demonstração.')) order by ord)) into vn from atl_u;
  tot:=tot||jsonb_build_object('units',vn);

  -- 4. Departamentos e setores (com área e responsável)
  drop table if exists atl_sec;
  create temp table atl_sec as
  select u.code, u.det, u.country, p.dord, p.dept, p.kind, s.sord, s.sname,
         'atl-dp-'||u.code||'-'||p.dord as dep_id, 'atl-st-'||u.code||'-'||p.dord||lpad(s.sord::text,2,'0') as sec_id
  from atl_u u join atl_tpl p on p.tpl=u.tpl
  cross join lateral (select ord::int sord, x sname from unnest(string_to_array(p.sectors,'|')) with ordinality z(x,ord)) s;
  select app.atl_load('departments', jsonb_agg(distinct jsonb_build_object('id',dep_id,'u','atl-un-'||code,'d',jsonb_build_object('name',dept,'unit','atl-un-'||code,'code',code||'-D'||dord,'status','Ativo','manager',coalesce((select r.data->>'manager' from public.records r where r.id=dep_id),'atl-k-gm-'||code),'description',dept||' da unidade '||code)))) into vn from atl_sec;
  tot:=tot||jsonb_build_object('departments',vn);
  select app.atl_load('sectors', jsonb_agg(jsonb_build_object('id',sec_id,'u','atl-un-'||code,'d',jsonb_build_object('name',sname,'department',dep_id,'unit','atl-un-'||code,'code',code||'-S'||dord||lpad(sord::text,2,'0'),
     'area',case kind when 'P' then 'Área industrial · '||dept when 'Q' then 'Área de apoio QSSMA' when 'A' then 'Área administrativa' else 'Área de apoio · '||dept end,'manager',coalesce((select r.data->>'manager' from public.records r where r.id=sec_id),'atl-e-'||code||'-'||sec_id),'status','Ativo')))) into vn from atl_sec;
  tot:=tot||jsonb_build_object('sectors',vn);

  -- 5. Pessoas-chave (histórias consistentes usadas nos cenários)
  create temp table atl_key(id text, name text, code text, sname text, jr int, shift text, note text);
  insert into atl_key values
   ('atl-k-ceo','Ricardo Almeida Prado','BR001','Gerência da unidade',45,'Administrativo','CEO do Grupo Atlas (fictício). Visão consolidada das 12 unidades.'),
   ('atl-k-dirq','Helena Duarte Campos','BR001','Segurança do Trabalho',48,'Administrativo','Diretora corporativa de QSSMA.'),
   ('atl-k-latam','Martín Ezequiel Ríos','AR001','Gerência da unidade',49,'Administrativo','Gerente regional LATAM (Argentina e México).'),
   ('atl-k-gm-BR001','Eduardo Vasconcelos','BR001','Gerência da unidade',1,'Administrativo',null),('atl-k-gm-BR002','Antônio Carlos Bezerra','BR002','Gerência da unidade',1,'Administrativo',null),
   ('atl-k-gm-BR003','Marcelo Schmitt','BR003','Gerência da unidade',1,'Administrativo',null),('atl-k-gm-BR004','Cláudia Rezende','BR004','Gerência da unidade',1,'Administrativo',null),
   ('atl-k-gm-BR005','Fábio Antunes','BR005','Gerência da unidade',1,'Administrativo',null),('atl-k-gm-BR006','Renata Bertolini','BR006','Gerência da unidade',1,'Administrativo',null),
   ('atl-k-gm-BR007','Jorge Luiz Tavares','BR007','Gerência da unidade',1,'Administrativo',null),('atl-k-gm-BR008','Sandra Mattos','BR008','Gerência da unidade',1,'Administrativo',null),
   ('atl-k-gm-BR009','Wagner Coelho','BR009','Gerência da unidade',1,'Administrativo',null),('atl-k-gm-BR010','Rogério Diniz','BR010','Gerência da unidade',1,'Administrativo',null),
   ('atl-k-gm-AR001','Gabriela Paz','AR001','Gerência da unidade',1,'Administrativo',null),('atl-k-gm-MX001','Jorge Garza','MX001','Gerência da unidade',1,'Administrativo',null),
   ('atl-k-eng1','Carlos Henrique Batista','BR001','Segurança do Trabalho',26,'Administrativo','Engenheiro de Segurança de Tubarão e Pecém.'),
   ('atl-k-eng2','Larissa Monteiro','BR002','Segurança do Trabalho',26,'Administrativo',null),('atl-k-eng3','Gustavo Lacerda','BR004','Segurança do Trabalho',26,'Administrativo',null),
   ('atl-k-eng4','Thiago Andrade Reis','BR010','Segurança do Trabalho',26,'Administrativo',null),('atl-k-eng5','Vanessa Cordeiro','BR003','Segurança do Trabalho',26,'Administrativo',null),
   ('atl-k-tst1','Maria Oliveira','BR001','Segurança do Trabalho',25,'Turno A','TST de Tubarão: Aciaria, Lingotamento e Laminação. Inspeções, DDS e planos de ação.'),
   ('atl-k-tst2','Paulo Roberto Nunes','BR001','Segurança do Trabalho',25,'Turno B',null),('atl-k-tst3','Sérgio Ramos','BR004','Segurança do Trabalho',25,'Turno A',null),
   ('atl-k-tst4','Aline Santana','BR010','Segurança do Trabalho',25,'Turno A',null),('atl-k-tst5','Francisco das Chagas Lima','BR002','Segurança do Trabalho',25,'Turno A',null),
   ('atl-k-tst6','Eduardo Pinheiro','BR003','Segurança do Trabalho',25,'Turno A',null),('atl-k-tst7','Lucía Fernández','AR001','Segurança do Trabalho',25,'Turno A',null),
   ('atl-k-tst8','Alejandro Treviño','MX001','Segurança do Trabalho',25,'Turno A',null),
   ('atl-k-med1','Fernanda Lopes Ribeiro','BR001','Saúde Ocupacional',27,'Administrativo','Médica coordenadora do PCMSO de Tubarão (fictícia).'),
   ('atl-k-med2','Roberto Fonseca','BR004','Saúde Ocupacional',27,'Administrativo',null),
   ('atl-k-enf1','Juliana Prates Moreira','BR001','Saúde Ocupacional',28,'Administrativo','Enfermeira do Trabalho: agenda de exames e convocações.'),
   ('atl-k-enf2','Simone Freitas','BR010','Saúde Ocupacional',28,'Administrativo',null),('atl-k-tenf1','Rosana Alves Teixeira','BR001','Saúde Ocupacional',29,'Administrativo',null),
   ('atl-k-amb1','Bruno Tavares Lima','BR001','Meio Ambiente',30,'Administrativo',null),('atl-k-amb2','Paula Siqueira','BR010','Meio Ambiente',30,'Administrativo',null),
   ('atl-k-qual1','Patrícia Gomes Viana','BR001','Qualidade',31,'Administrativo',null),('atl-k-assist','Camila Ferraz','BR001','Segurança do Trabalho',54,'Administrativo','Assistente de QSSMA.'),
   ('atl-k-rh1','Luciana Barros','BR001','Recursos Humanos',34,'Administrativo',null),('atl-k-comp1','Rodrigo Menezes','BR001','Suprimentos e compras',35,'Administrativo',null),
   ('atl-k-prod1','Anderson Silva Rocha','BR001','Aciaria',2,'Turno A','Gestor de produção da Aciaria de Tubarão.'),
   ('atl-k-man1','Ronaldo Peixoto','BR001','Manutenção elétrica',3,'Administrativo','Supervisor de manutenção elétrica.'),
   ('atl-k-ele1','Marcos Vinícius Souza','BR001','Manutenção elétrica',13,'Turno A','Eletricista autorizado NR-10 (BT e SEP).'),
   ('atl-k-ele2','Diego Ferreira Lima','BR001','Manutenção elétrica',13,'Turno B','Eletricista com reciclagem NR-10 vencida: bloqueado para PT elétrica.'),
   ('atl-k-sold1','Renato Costa','BR001','Soldagem',17,'Turno A',null),('atl-k-pr1','José Antônio Pereira','BR001','Aciaria',10,'Turno A','Operador de ponte rolante; usa o portal do colaborador.'),
   ('atl-k-brig1','Leandro Matos','BR001','Brigada de Emergência',33,'Turno A','Coordenador da brigada de Tubarão.'),
   ('atl-k-pat1','Cícero Barbosa','BR001','Segurança Patrimonial',32,'Turno A','Supervisor de segurança patrimonial.');
  select app.atl_load('employees', jsonb_agg(jsonb_build_object('id',k.id,'u','atl-un-'||k.code,'d',jsonb_build_object(
      'name',k.name,'registration','ATL-'||k.code||'-K'||lpad(k.rn::text,3,'0'),'unit','atl-un-'||k.code,'sector',s.sec_id,'department',s.dep_id,'company',u.comp,
      'jobrole','atl-jr-'||lpad(k.jr::text,2,'0'),'manager',case when k.id='atl-k-ceo' then null when k.id like 'atl-k-gm-%' or k.id in ('atl-k-dirq','atl-k-latam') then 'atl-k-ceo' when k.id like 'atl-k-%' and k.jr in (25,26,27,28,29,30,31,54,33,32) then case when k.code='BR001' and k.jr=26 then 'atl-k-dirq' when k.jr in (25,54) and k.code='BR001' then 'atl-k-eng1' else 'atl-k-gm-'||k.code end else 'atl-k-gm-'||k.code end,
      'admission',app.atl_d(-400-k.rn::int*97),'status','Ativo','shift',k.shift,
      'schedule',case when k.shift='Administrativo' then 'Segunda a sexta, 08h às 17h' else 'Revezamento 4 turmas, 8 h (6x2)' end,
      'history',coalesce(k.note||' ','')||'Admissão registrada na carga demonstrativa. Dados fictícios.')))) into vn
  from (select k0.*, row_number() over (order by k0.id) rn from atl_key k0) k join atl_u u on u.code=k.code join atl_sec s on s.code=k.code and s.sname=k.sname;
  tot:=tot||jsonb_build_object('key_people',vn);

  -- 6. Colaboradores próprios: total por unidade = headcount (inclui as pessoas-chave)
  drop table if exists atl_w;
  create temp table atl_w as
  select s.*, case kind when 'P' then 4 when 'M' then 3 when 'L' then 2 when 'Q' then case sname when 'Segurança do Trabalho' then 5 when 'Saúde Ocupacional' then 2 else 1 end else 1 end w
  from atl_sec s;
  alter table atl_w add column lo int, add column hi int, add column grp text;
  update atl_w set grp=case when kind='Q' then 'Q' else 'N' end;
  update atl_w a set lo=x.c-a.w, hi=x.c from (select sec_id, sum(w) over (partition by code,grp order by dord,sord) c from atl_w) x where x.sec_id=a.sec_id;
  drop table if exists atl_e;
  create temp table atl_e as
  with need as (
    select u.code, u.country, g.grp,
      case g.grp when 'Q' then u.q - (select count(*) from atl_key k where k.code=u.code and k.sname in ('Segurança do Trabalho','Saúde Ocupacional','Meio Ambiente','Qualidade','Segurança Patrimonial','Brigada de Emergência'))
                 else u.hc - u.q - (select count(*) from atl_key k where k.code=u.code and k.sname not in ('Segurança do Trabalho','Saúde Ocupacional','Meio Ambiente','Qualidade','Segurança Patrimonial','Brigada de Emergência')) end n,
      (select max(hi) from atl_w w where w.code=u.code and w.grp=g.grp) wt
    from atl_u u cross join (values ('Q'),('N')) g(grp))
  select nd.code, nd.country, nd.grp, i, w.sec_id, w.dep_id, w.sname, w.kind, w.dept
  from need nd cross join lateral generate_series(1, greatest(nd.n,0)) i
  join atl_w w on w.code=nd.code and w.grp=nd.grp and ((i-1) % nd.wt) >= w.lo and ((i-1) % nd.wt) < w.hi;
  alter table atl_e add column k int, add column id text, add column jr int[], add column lead text;
  create index on atl_e(code,grp,i);
  update atl_e a set k=x.k from (select code,grp,i, row_number() over (partition by sec_id order by i) k from atl_e) x where x.code=a.code and x.grp=a.grp and x.i=a.i;
  update atl_e set id='atl-e-'||code||'-'||grp||lpad(i::text,5,'0');
  update atl_e a set lead=x.id from atl_e x where x.sec_id=a.sec_id and x.k=1;
  update atl_e set jr = case
    when sname ilike 'Coqueria%' then '{2,4,4,4,12}' when sname ilike any(array['Pátio de carvão','Pátio de matérias%','Pátio de sucata','Recebimento de sucata','Pátio de estocagem']) then '{2,19,19,11,10}'
    when sname ilike 'Sinteriza%' then '{2,5,5,12}' when sname ilike any(array['Alto-forno','Casa de corrida']) then '{2,6,6,6,13}'
    when sname ilike any(array['Aciaria%','Convertedores','Refino%','Forno panela']) then '{2,7,7,10,17}' when sname ilike 'Lingotamento%' then '{2,8,8,10}'
    when sname ilike 'Laminação%' then '{2,9,9,10,12}' when sname ilike any(array['Acabamento%','Corte%']) then '{2,44,44,10,11}'
    when sname ilike any(array['Pátio de placas','Pátio de bobinas','Armazenagem%','Recebimento de bobinas']) then '{2,10,10,11,19}'
    when sname in ('Decapagem','Recozimento') then '{2,42,42,10}' when sname='Galvanização' then '{2,43,43,10}'
    when sname ilike any(array['Expedição%','Balança%']) then '{2,20,11,19}' when sname='Movimentação interna' then '{2,11,11,19}'
    when sname in ('Ferrovia','Expedição ferroviária') then '{2,18,18,19}' when sname='Porto' then '{2,19,19,10}' when sname ilike 'Recebimento de matérias%' then '{2,19,20}'
    when sname in ('Oficina mecânica','Oficina central','Manutenção de planta') then '{3,12,12,16}' when sname='Manutenção elétrica' then '{3,13,13,13}'
    when sname='Instrumentação' then '{3,14,14}' when sname ilike 'Automação%' then '{3,15,15}' when sname ilike 'Caldeiraria%' then '{3,16,17}' when sname='Soldagem' then '{3,17,17}'
    when sname ilike 'Manutenção de pontes%' then '{3,12,13}' when sname='Manutenção de equipamentos móveis' then '{3,12,12,47}' when sname='Lubrificação' then '{3,47}'
    when sname in ('Subestações','Subestação','Sala elétrica') then '{3,22,13}' when sname in ('Casa de bombas','Compressores','Torres de resfriamento') then '{3,22}'
    when sname in ('ETA','ETE','Drenagem') then '{3,21}' when sname='Oficinas de apoio' then '{3,12}' when sname='Almoxarifado' then '{36,23,23}'
    when sname in ('Restaurante','Vestiários') then '{36,24}' when sname in ('Barragem de rejeitos','Geotecnia e hidrogeologia') then '{41,41}'
    when sname in ('Lavra','Perfuração e desmonte','Transporte de minério') then '{2,37,37,37}' when sname in ('Britagem primária','Britagem secundária','Peneiramento') then '{2,38,38}'
    when sname in ('Moagem','Concentração magnética','Filtragem') then '{2,39,39}' when sname='Correias transportadoras' then '{2,38,12}' when sname ilike 'Laboratório%' then '{31,40,40}'
    when sname='Segurança do Trabalho' then '{26,25,25,25,54}' when sname='Saúde Ocupacional' then '{27,28,29,29}' when sname='Meio Ambiente' then '{30,30}'
    when sname='Qualidade' then '{31,31}' when sname='Segurança Patrimonial' then '{32,32,32}' when sname ilike 'Brigada%' then '{33,33}'
    when sname='Gerência da unidade' then '{36,36}' when sname='Recursos Humanos' then '{34,34,36}' when sname ilike 'Suprimentos%' then '{35,35}' when sname='Controladoria' then '{36,36}'
    else '{2,19}' end::int[];
  select app.atl_load('employees', jsonb_agg(jsonb_build_object('id',e.id,'u','atl-un-'||e.code,'d',jsonb_build_object(
      'name', case when e.country='Brasil' then BF[1+(e.i*7+ascii(substr(e.code,5,1)))%array_length(BF,1)]||' '||BS[1+(e.i*13+e.k)%array_length(BS,1)]||' '||BS[1+(e.i*31+5)%array_length(BS,1)]
                   else SF[1+(e.i*7)%array_length(SF,1)]||' '||SS[1+(e.i*13+e.k)%array_length(SS,1)]||' '||SS[1+(e.i*29+3)%array_length(SS,1)] end,
      'registration','ATL-'||e.code||'-'||e.grp||lpad(e.i::text,5,'0'),'unit','atl-un-'||e.code,'sector',e.sec_id,'department',e.dep_id,'company',u.comp,
      'jobrole','atl-jr-'||lpad((case when e.k=1 then e.jr[1] else e.jr[2+((e.k-2)%(array_length(e.jr,1)-1))] end)::text,2,'0'),
      'manager',case when e.k=1 then 'atl-k-gm-'||e.code else e.lead end,
      'admission',app.atl_d(-60-((e.i*37+e.k*11)%7200)),
      'status',case when e.i%211=0 then 'Afastado' when e.i%97=0 then 'Férias' else 'Ativo' end,
      'shift',case when e.kind in ('A') or e.sname in ('Segurança do Trabalho','Saúde Ocupacional','Meio Ambiente','Qualidade','Recursos Humanos') or e.k=1 then 'Administrativo' else (array['Turno A','Turno B','Turno C','Turno D'])[1+e.i%4] end,
      'schedule',case when e.kind in ('A') or e.k=1 or e.sname in ('Segurança do Trabalho','Saúde Ocupacional','Meio Ambiente','Qualidade','Recursos Humanos') then 'Segunda a sexta, 08h às 17h' else 'Revezamento 4 turmas, 8 h (6x2), operação contínua' end)))) into vn
  from atl_e e join atl_u u on u.code=e.code;
  tot:=tot||jsonb_build_object('employees',vn);
  -- responsável de cada setor = primeiro colaborador gerado (supervisor/líder)
  update public.records r set data=jsonb_set(r.data,'{manager}',to_jsonb(x.id)) from atl_e x where x.k=1 and r.id=x.sec_id and r.tenant_id=vT and r.data->>'manager' is distinct from x.id;
  update public.records r set data=jsonb_set(r.data,'{manager}',to_jsonb('atl-k-gm-'||split_part(r.id,'-',3))) where r.tenant_id=vT and r.entity='departments' and r.data->>'manager' is distinct from 'atl-k-gm-'||split_part(r.id,'-',3);

  -- 7. Locais de trabalho e postos (5 unidades detalhadas recebem 2 a 3 locais por setor)
  select app.atl_load('workplaces', jsonb_agg(jsonb_build_object('id','atl-wp-'||substr(s.sec_id,8)||'-'||l.n,'u','atl-un-'||s.code,'d',jsonb_build_object(
      'name',s.sname||' · '||l.nm,'unit','atl-un-'||s.code,'department',s.dep_id,'sector',s.sec_id,'code',s.code||'-L'||substr(s.sec_id,14)||l.n,
      'envType',case when l.nm ilike 'Sala%' or l.nm ilike 'Escrit%' then 'Interno climatizado' when s.kind='P' then 'Interno industrial' when s.kind='L' then 'Externo (pátio)' else 'Interno industrial' end,
      'description','Local de trabalho cadastrado na estrutura corporativa (fictício).',
      'activities',case s.kind when 'P' then 'Operação, inspeção de rotina e pequenas intervenções' when 'M' then 'Manutenção preventiva e corretiva' when 'L' then 'Movimentação, carga e descarga' when 'Q' then 'Atividades de apoio QSSMA' when 'A' then 'Atividades administrativas' else 'Operação e manutenção de utilidades' end,
      'agents',case when s.sname ilike any(array['Aciaria%','Alto-forno','Casa de corrida','Convertedores','Forno panela','Refino%']) then '["Calor","Ruído","Fumos metálicos","Poeiras minerais","Radiação não ionizante"]'::jsonb
                    when s.sname ilike 'Coqueria%' then '["Calor","Agentes químicos","Poeiras minerais","Ruído"]'::jsonb
                    when s.sname ilike any(array['Laminação%','Lingotamento%']) then '["Calor","Ruído","Vibração","Movimentação de cargas"]'::jsonb
                    when s.sname ilike any(array['Britagem%','Moagem','Peneiramento','Correias%','Lavra','Perfuração e desmonte']) then '["Poeiras minerais","Ruído","Vibração","Máquinas e equipamentos"]'::jsonb
                    when s.sname ilike any(array['Galvanização','Decapagem']) then '["Agentes químicos","Calor","Ruído"]'::jsonb
                    when s.kind='M' then '["Eletricidade","Trabalho em altura","Máquinas e equipamentos","Ruído"]'::jsonb
                    when s.kind='L' then '["Trânsito industrial","Movimentação de cargas","Ruído"]'::jsonb
                    when s.kind='A' or s.kind='Q' then '["Riscos ergonômicos"]'::jsonb else '["Ruído","Eletricidade"]'::jsonb end,
      'workers',case s.kind when 'P' then 18 when 'M' then 10 when 'L' then 8 else 4 end + (length(s.sname)%7),
      'manager',coalesce((select r.data->>'manager' from public.records r where r.id=s.sec_id),'atl-e-'||s.code||'-'||s.sec_id),'needsEval',false,'status','Aprovado','origin','Cadastro corporativo')))) into vn
  from atl_sec s cross join lateral (select * from (values (1, case s.kind when 'P' then 'Área operacional' when 'M' then 'Oficina' when 'L' then 'Pátio' when 'A' then 'Escritório' when 'Q' then 'Base de apoio' else 'Área técnica' end),
       (2, case s.kind when 'P' then 'Sala de controle' when 'M' then 'Manutenção em campo' when 'L' then 'Área de carregamento' else 'Sala de equipamentos' end),
       (3, case s.kind when 'P' then 'Plataforma de manutenção' else null end)) v(n,nm) where v.nm is not null and (s.det or v.n=1) and not (s.kind in ('A','Q') and v.n>1)) l;
  tot:=tot||jsonb_build_object('workplaces',vn);
  -- setores sem pessoa própria (apoio): gestor passa a ser o primeiro da área ou o gerente da unidade
  update public.records r set data=jsonb_set(r.data,'{manager}',to_jsonb(coalesce((select min(e.id) from public.records e where e.tenant_id=vT and e.entity='employees' and e.data->>'sector'=r.id),'atl-k-gm-'||(r.data->>'unit')::text)))
   where r.tenant_id=vT and r.entity='sectors' and not exists(select 1 from public.records x where x.id=r.data->>'manager');
  update public.records set data=jsonb_set(data,'{manager}',to_jsonb('atl-k-gm-'||substr(data->>'manager',17))) where tenant_id=vT and entity='sectors' and data->>'manager' like 'atl-k-gm-atl-un-%';
  -- corrige gestor do local para o responsável real do setor
  update public.records r set data=jsonb_set(r.data,'{manager}',x.m) from (select id, data->'manager' m from public.records where tenant_id=vT and entity='sectors') x
   where r.tenant_id=vT and r.entity='workplaces' and x.id=r.data->>'sector' and r.data->'manager' is distinct from x.m;
  select app.atl_load('workstations', jsonb_agg(jsonb_build_object('id','atl-ws-'||substr(e.sec_id,8)||'-'||j,'u','atl-un-'||e.code,'d',jsonb_build_object(
      'name','Posto · '||(select name from atl_jr where c=e.jr[1+j]),'workplace','atl-wp-'||substr(e.sec_id,8)||'-1','unit','atl-un-'||e.code,'sector',e.sec_id,
      'jobrole','atl-jr-'||lpad(e.jr[1+j]::text,2,'0'),'code',e.code||'-P'||substr(e.sec_id,14)||j,'shift','Operação contínua (4 turmas)','status','Ativo',
      'description','Posto de trabalho fictício para demonstração da hierarquia completa.')))) into vn
  from (select distinct on (sec_id) * from atl_e where grp='N' and kind in ('P','M') order by sec_id) e join atl_u u on u.code=e.code and u.det
  cross join generate_series(1,2) j where array_length(e.jr,1)>j;
  tot:=tot||jsonb_build_object('workstations',vn);

  -- 8. Empresas terceiras, contratos e trabalhadores (1.200)
  drop table if exists atl_c;
  create temp table atl_c(c int, name text, svc text, units text[], qty int, st text, jr int[], fiscal text, scope text);
  insert into atl_c values
   (1,'Atlas Serviços Industriais Ltda. (fictícia)','Serviços gerais de apoio à produção','{BR001,BR002,BR004}',160,'Aprovada','{19,50}','atl-k-prod1','Apoio operacional em pátios, limpeza técnica de áreas de produção e movimentação de materiais.'),
   (2,'Mecânica Forte Manutenção Ltda. (fictícia)','Manutenção mecânica de pontes rolantes e equipamentos','{BR001,BR004,BR005}',150,'Aprovada','{12,12,16}','atl-k-man1','Manutenção preventiva e corretiva de pontes rolantes, redutores e sistemas de translação.'),
   (3,'EletroPower Engenharia Ltda. (fictícia)','Manutenção elétrica e subestações','{BR001,BR002,BR006}',90,'Aprovada','{13,13,14}','atl-k-man1','Manutenção de subestações, painéis de média e baixa tensão e termografia.'),
   (4,'MontaSteel Montagens Ltda. (fictícia)','Montagem eletromecânica e estruturas metálicas','{BR001,BR003}',110,'Aprovada','{16,17,52}','atl-k-man1','Montagem de estruturas metálicas e tubulações em paradas programadas.'),
   (5,'ProAtiva Limpeza Industrial Ltda. (fictícia)','Limpeza industrial e hidrojateamento','{BR001,BR002,BR004,BR007}',140,'Aprovada','{50,50,51}','atl-k-prod1','Limpeza industrial, hidrojateamento de alta pressão e sucção a vácuo.'),
   (6,'TransLog Transportes Ltda. (fictícia)','Transporte interno e rodoviário','{BR001,BR004,BR009,BR010}',80,'Aprovada','{51,51,11}','atl-k-prod1','Transporte interno de bobinas, placas e minério.'),
   (7,'Altura Segura Acessos Ltda. (fictícia)','Andaimes e acesso por corda','{BR001,BR002}',45,'Bloqueada','{52,52}','atl-k-eng1','Montagem de andaimes e trabalhos com acesso por corda.'),
   (8,'QuimServ Serviços Técnicos Ltda. (fictícia)','Tratamento químico de água','{BR001,BR003,BR006}',30,'Aprovada','{21,40}','atl-k-amb1','Dosagem e controle de produtos químicos em ETA, ETE e torres de resfriamento.'),
   (9,'SoldaMaster Industrial Ltda. (fictícia)','Soldagem e caldeiraria','{BR001,BR004,BR008}',70,'Aprovada','{17,17,16}','atl-k-man1','Recuperação por solda e caldeiraria de equipamentos.'),
   (10,'EcoAmbiental Gestão de Resíduos Ltda. (fictícia)','Coleta e destinação de resíduos','{BR001,BR002,BR003,BR004,BR009,BR010}',50,'Aprovada','{51,50}','atl-k-amb1','Coleta, transporte e destinação final de resíduos industriais.'),
   (11,'Prime Facilities Ltda. (fictícia)','Restaurante, portaria e conservação','{BR001,BR002,BR003,BR004,BR005}',120,'Aprovada','{24,32,50}','atl-k-rh1','Restaurante industrial, portaria e conservação predial.'),
   (12,'HidroTech Manutenção Ltda. (fictícia)','Manutenção de bombas e sistemas hidráulicos','{BR001,BR009,BR010}',35,'Em homologação','{12,22}','atl-k-man1','Manutenção de bombas, válvulas e sistemas hidráulicos.'),
   (13,'FireControl Emergências Ltda. (fictícia)','Brigada profissional e extintores','{BR001,BR002,BR004,BR010}',40,'Aprovada','{33,33}','atl-k-brig1','Brigada profissional 24 h e manutenção de extintores e hidrantes.'),
   (14,'Inspeção Total Ltda. (fictícia)','Inspeções NR-13 e ensaios não destrutivos','{BR001,BR004,AR001,MX001}',30,'Aprovada','{53,53}','atl-k-eng1','Inspeções de caldeiras e vasos de pressão, END e medição de espessura.'),
   (15,'MoviCarga Logística Ltda. (fictícia)','Operação de empilhadeiras e pátios','{BR003,BR006,AR001,MX001}',50,'Aprovada','{11,11,19}','atl-k-gm-BR003','Operação de empilhadeiras, pórticos e pátios de produtos acabados.');
  select app.atl_load('contractors', jsonb_agg(jsonb_build_object('id','atl-ct-'||lpad(c::text,2,'0'),'d',jsonb_build_object(
      'name',name,'cnpj','FICT-TERC-'||lpad(c::text,4,'0'),'service',svc,'contractNo','CT-ATL-2026-'||lpad((100+c)::text,4,'0'),
      'units',(select jsonb_agg('atl-un-'||x) from unnest(units) x),'contractStart',app.atl_d(-300-c*20),
      'contractEnd',case when c=6 then app.atl_d(25) when c=12 then app.atl_d(50) else app.atl_d(180+c*30) end,
      'docsValid',case when c in (4,7) then app.atl_d(-12) when c=12 then app.atl_d(10) else app.atl_d(60+c*7) end,
      'status',st,'representative',(array['Sr. Roberto','Sra. Márcia','Sr. Luís','Sra. Denise','Sr. Paulo'])[1+c%5]||' (representante legal fictício)',
      'contractManager',(array['Gestor contratual A','Gestor contratual B','Gestor contratual C'])[1+c%3]||' · empresa contratada','fiscal',fiscal,'scope',scope,
      'score',case when c=7 then 52 when c=4 then 71 when c=12 then 78 else 86+c%12 end,
      'evalNotes',case when c=7 then 'Apólice de seguro e PGR da contratada vencidos: empresa bloqueada até regularização.' when c=4 then 'Documentação crítica vencida (PGR da contratada). Liberação de novos trabalhadores suspensa.' else 'Desempenho satisfatório no último ciclo de avaliação.' end,
      'supervisors','Encarregado de campo da contratada (fictício)','sstContacts','Técnico de segurança da contratada (fictício)')))) into vn from atl_c;
  tot:=tot||jsonb_build_object('contractors',vn);

  drop table if exists atl_cw;
  create temp table atl_cw as
  select c.c, c.st, c.units, c.jr, i, row_number() over (order by c.c, i) g from atl_c c cross join lateral generate_series(1,c.qty) i;
  select app.atl_load('cworkers', jsonb_agg(jsonb_build_object('id','atl-cw-'||lpad(w.g::text,5,'0'),'u','atl-un-'||w.units[1+(w.i%array_length(w.units,1))],'d',jsonb_build_object(
      'name',case when w.units[1+(w.i%array_length(w.units,1))] in ('AR001','MX001') then SF[1+(w.g*11)%array_length(SF,1)]||' '||SS[1+(w.g*7)%array_length(SS,1)]||' '||SS[1+(w.g*17+2)%array_length(SS,1)]
                   else BF[1+(w.g*11+3)%array_length(BF,1)]||' '||BS[1+(w.g*7+1)%array_length(BS,1)]||' '||BS[1+(w.g*19+4)%array_length(BS,1)] end,
      'contractor','atl-ct-'||lpad(w.c::text,2,'0'),'jobrole','atl-jr-'||lpad(w.jr[1+(w.i%array_length(w.jr,1))]::text,2,'0'),'unit','atl-un-'||w.units[1+(w.i%array_length(w.units,1))],
      'registration','TERC-ATL-'||lpad(w.g::text,5,'0'),'document','DOC-FICT-'||lpad((w.g*7919%99991)::text,5,'0'),
      'integration',case when w.i%23=0 then null else app.atl_d(-20-(w.g*13)%300) end,
      'asoValid',case when w.i%31=0 then app.atl_d(-15) when w.i%17=0 then app.atl_d(20) else app.atl_d(90+(w.g*7)%250) end,
      'trainingValid',case when w.i%29=0 then app.atl_d(-5) else app.atl_d(60+(w.g*11)%400) end,
      'status',case when w.st='Bloqueada' then 'Bloqueado' when w.i%23=0 or w.i%31=0 then 'Pendente' else 'Liberado' end,
      'activities',(select string_agg(name,', ') from atl_jr where c=any(w.jr)))))) into vn from atl_cw w;
  tot:=tot||jsonb_build_object('cworkers',vn);
  -- João Santos (Mecânica Forte): trabalhador-chave do cenário de terceiros
  update public.records set data=data||jsonb_build_object('name','João Santos','unit','atl-un-BR001','integration',app.atl_d(-40),'asoValid',app.atl_d(200),'trainingValid',app.atl_d(-3),'status','Liberado','activities','Manutenção mecânica de pontes rolantes; trabalho em altura (requer NR-35 válida)'), unit_id='atl-un-BR001'
   where id=(select 'atl-cw-'||lpad(min(g)::text,5,'0') from atl_cw where c=2) and tenant_id=vT;
  update public.records set data=data||jsonb_build_object('name','Wellington Araújo Prates','unit','atl-un-BR001','integration',app.atl_d(-60),'asoValid',app.atl_d(150),'status','Liberado'), unit_id='atl-un-BR001'
   where id=(select 'atl-cw-'||lpad((min(g)+1)::text,5,'0') from atl_cw where c=2) and tenant_id=vT;
  return tot;
end $$;
revoke all on function app.atl_seed_base(), app.atl_load(text,jsonb) from public, anon, authenticated;

select app.atl_seed_base();
