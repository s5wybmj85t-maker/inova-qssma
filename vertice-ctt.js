/* ---------- Gestão por contrato (regionais, clientes, contratos, pontos) e visita de campo ---------- */
const CF={reg:'',seg:'',cli:'',ctr:'',per:12,resp:'',cmpA:'',cmpB:''};
const hasCtt=()=>!!(D.contracts&&D.contracts.length);
const CTT_ENTS='contracts units employees cworkers contractors incidents hours inspections deviations actions ncs audits exams enrollments tsessions courses riskinv requests requirements deliveries ppe dds permits'.split(' ');
let CTX=null;
function cttIdx(){
  const key=TID+'|'+CTT_ENTS.map(e=>{const a=D[e];return a?(a.length+':'+(a._k||(a._k=Math.random()))):'0'}).join('|')+'|'+(ASROLE||'')+'|'+(MYU?.id||'');
  if(CTX&&CTX.key===key)return CTX;
  const by=new Map();const B=id=>{let x=by.get(id);if(!x){x={emp:0,empA:0,cw:0,cwBlk:0,cwPend:0,pts:0,inc:[],hrs:[],insp:[],dev:[],act:[],nc:[],aud:[],exam:[],req:[],trnExp:0,trnPend:0,trnOk:0,pgr:null,reqs:[],ppeCost:0,dds:[],pt:[]};by.set(id,x)}return x};
  const C=rows('contracts');C.forEach(c=>B(c.id));
  const cOf=r=>r&&(r.contract||(r.unit&&get('units',r.unit)?.contract))||'';
  rows('units').forEach(u=>{if(u.contract)B(u.contract).pts++});
  const emps=rows('employees');emps.forEach(e=>{if(!e.contract)return;const x=B(e.contract);x.emp++;if(e.status==='Ativo')x.empA++});
  rows('cworkers').forEach(w=>{const c=cOf(w);if(!c)return;const x=B(c);x.cw++;if(w.status==='Bloqueado')x.cwBlk++;else if(w.status==='Pendente')x.cwPend++});
  const push=(e,k)=>rows(e).forEach(r=>{const c=cOf(r);if(c)B(c)[k].push(r)});
  push('incidents','inc');push('hours','hrs');push('inspections','insp');push('deviations','dev');push('actions','act');push('ncs','nc');push('audits','aud');push('requests','req');push('requirements','reqs');push('dds','dds');push('permits','pt');
  rows('exams').forEach(r=>{const e=get('employees',r.employee);const c=r.contract||e?.contract;if(c)B(c).exam.push(r)});
  rows('riskinv').forEach(r=>{const c=cOf(r);if(c){const x=B(c);if(!x.pgr||(r.version||'')>(x.pgr.version||''))x.pgr=r}});
  const ppe=new Map(rows('ppe').map(p=>[p.id,+p.unitCost||0]));
  rows('deliveries').forEach(d=>{const e=get('employees',d.employee);const c=d.contract||e?.contract;if(c&&daysTo(d.date)>=-365)B(c).ppeCost+=(+d.qty||0)*(d.unitCost!=null?+d.unitCost:ppe.get(d.ppe)||0)});
  // treinamentos: melhor certificado por colaborador e curso (um passe só)
  const ses=new Map(rows('tsessions').map(s=>[s.id,s]));const cur=new Map(rows('courses').map(c=>[c.id,c]));const best=new Map();
  rows('enrollments').forEach(en=>{if(en.presence!=='Presente'||!en.approved)return;const s=ses.get(en.session);const c=s&&cur.get(s.course);if(!c)return;const v=c.validityMonths?addMonths(s.date,+c.validityMonths):'9999-12-31';const k=en.employee+'|'+c.id;if(!best.has(k)||v>best.get(k))best.set(k,v)});
  const byRole=new Map();cur.forEach(c=>(c.jobroles||[]).forEach(j=>{if(!byRole.has(j))byRole.set(j,[]);byRole.get(j).push(c.id)}));
  emps.forEach(e=>{if(!e.contract||e.status==='Desligado')return;const x=B(e.contract);(byRole.get(e.jobrole)||[]).forEach(cid=>{const v=best.get(e.id+'|'+cid);if(!v)x.trnPend++;else if(daysTo(v)<0)x.trnExp++;else x.trnOk++})});
  CTX={key,by,best,byRole};return CTX;
}
function cttSel(){const t0=today();return rows('contracts').filter(c=>(!CF.reg||c.region===CF.reg)&&(!CF.seg||c.segment===CF.seg)&&(!CF.cli||c.client===CF.cli)&&(!CF.ctr||c.id===CF.ctr)&&(!CF.resp||[c.manager,c.tst,c.coordinator,c.supervisor].includes(CF.resp)))}
const cttFrom=()=>addMonths(today(),-CF.per);
function cttStats(cs){const I=cttIdx(),f=cttFrom(),t0=today();const s={n:cs.length,act:0,emp:0,empA:0,cw:0,cwBlk:0,cwPend:0,pts:0,teams:0,hc:0,caf:0,saf:0,qa:0,dl:0,dd:0,hht:0,insp:0,inspLate:0,inspProg:0,devOpen:0,ncOpen:0,actOpen:0,actLate:0,trnExp:0,trnPend:0,trnOk:0,examLate:0,examPend:0,reqLate:0,reqOpen:0,pgrPend:0,slaSum:0,slaN:0,ppe:0,dds:0,ddsPart:0,reqC:0,reqT:0,ptOpen:0,monthly:{}};
  cs.forEach(c=>{const x=I.by.get(c.id);if(!x)return;if(c.status==='Ativo')s.act++;s.emp+=x.emp;s.empA+=x.empA;s.cw+=x.cw;s.cwBlk+=x.cwBlk;s.cwPend+=x.cwPend;s.pts+=x.pts;s.teams+=+c.teams||0;s.hc+=+c.headcountPlanned||0;
    x.inc.forEach(r=>{if(!r.date||r.date<f||r.date>t0)return;const m=r.date.slice(0,7);s.monthly[m]=s.monthly[m]||{a:0,q:0,i:0};if(r.kind==='Acidente com afastamento'){s.caf++;s.dl+=+r.daysLost||0;s.dd+=+r.daysDebited||0;s.monthly[m].a++}else if(r.kind==='Acidente sem afastamento'){s.saf++;s.monthly[m].a++}else if(r.kind==='Quase acidente'){s.qa++;s.monthly[m].q++}});
    x.hrs.forEach(h=>{if(h.month&&h.month+'-01'>=f.slice(0,7)+'-01'&&h.month<=t0.slice(0,7))s.hht+=+h.hht||0});
    x.insp.forEach(r=>{if(r.status==='Concluída'&&r.date>=f&&r.date<=t0){s.insp++;const m=r.date.slice(0,7);s.monthly[m]=s.monthly[m]||{a:0,q:0,i:0};s.monthly[m].i++}if(r.status==='Programada'){if(r.date<t0)s.inspLate++;else s.inspProg++}});
    s.devOpen+=x.dev.filter(r=>['Aberto','Em tratamento'].includes(r.status)).length;s.ncOpen+=x.nc.filter(r=>r.status!=='Encerrada').length;
    x.act.forEach(a=>{if(OPENA(a)){s.actOpen++;if(late(a.due))s.actLate++}});
    s.trnExp+=x.trnExp;s.trnPend+=x.trnPend;s.trnOk+=x.trnOk;
    x.exam.forEach(r=>{if(r.status==='Pendente'||(r.status!=='Cancelado'&&r.status!=='Realizado'&&late(r.due)))s.examLate++;else if(r.status==='Agendado')s.examPend++});
    x.req.forEach(r=>{if(OPENR(r)){s.reqOpen++;if(reqLate(r))s.reqLate++}if(r.status==='Concluído'&&r.closedAt&&r.due){s.reqT++;if(r.closedAt<=r.due)s.reqC++}});
    if(!x.pgr||x.pgr.status!=='Aprovado')s.pgrPend++;
    if(c.slaActual!=null){s.slaSum+=+c.slaActual;s.slaN++}
    s.ppe+=x.ppeCost;x.dds.forEach(d=>{if(d.date>=f&&d.date<=t0){s.dds++;s.ddsPart+=+d.attendees||0}});
    s.ptOpen+=x.pt.filter(p=>['Liberada','Aguardando liberação','Suspensa'].includes(p.status)).length});
  s.tf=s.hht?s.caf*1e6/s.hht:null;s.tg=s.hht?(s.dl+s.dd)*1e6/s.hht:null;s.trnPct=s.trnOk+s.trnExp+s.trnPend?s.trnOk*100/(s.trnOk+s.trnExp+s.trnPend):null;
  s.sla=s.slaN?s.slaSum/s.slaN:null;s.pend=s.actLate+s.ncOpen+s.trnExp+s.trnPend+s.examLate+s.cwBlk+s.inspLate+s.reqLate;return s}
const cttName=id=>{const c=get('contracts',id);return c?c.code+' · '+(get('clients',c.client)?.name||'').replace(' (fictício)',''):'—'};
const ckpi=(l,v,sub,tone='',go='')=>`<button class="kpi ${tone}" ${go?`data-act="go" data-go="${go}"`:'data-ct="none"'}><span>${esc(l)}</span><b>${esc(v)}</b>${sub?`<small>${esc(sub)}</small>`:''}</button>`;
function vCtrPanel(){
  if(!hasCtt())return `<div class="empty"><h2>Nenhum contrato cadastrado</h2><p>Cadastre regionais, clientes e contratos em <a href="#m-ctt">Contratos e regionais</a> para habilitar a gestão por contrato.</p></div>`;
  const regs=rows('regions'),cls=rows('clients').filter(c=>!CF.seg||c.segment===CF.seg),segs=[...new Set(rows('contracts').map(c=>c.segment).filter(Boolean))];
  const cs=cttSel(),s=cttStats(cs),I=cttIdx();
  const resp=[...new Set(rows('contracts').flatMap(c=>[c.manager,c.tst]).filter(Boolean))].map(id=>get('employees',id)).filter(Boolean).sort((a,b)=>a.name.localeCompare(b.name));
  const opt=(arr,cur,lab,all)=>`<option value="">${all}</option>`+arr.map(x=>`<option value="${esc(x.id??x)}" ${(x.id??x)===cur?'selected':''}>${esc(lab(x))}</option>`).join('');
  const filt=`<div style="display:grid;grid-template-columns:repeat(auto-fill,minmax(190px,1fr));gap:8px;margin-bottom:14px">
   <select data-cf="reg" aria-label="Regional">${opt(regs,CF.reg,r=>r.name,'Todas as regionais')}</select>
   <select data-cf="seg" aria-label="Segmento">${opt(segs,CF.seg,x=>x,'Todos os segmentos')}</select>
   <select data-cf="cli" aria-label="Cliente">${opt(cls.sort((a,b)=>a.name.localeCompare(b.name)),CF.cli,c=>c.name,'Todos os clientes')}</select>
   <select data-cf="ctr" aria-label="Contrato">${opt(rows('contracts').filter(c=>(!CF.reg||c.region===CF.reg)&&(!CF.seg||c.segment===CF.seg)&&(!CF.cli||c.client===CF.cli)).sort((a,b)=>a.code.localeCompare(b.code)),CF.ctr,c=>cttName(c.id),'Todos os contratos')}</select>
   <select data-cf="resp" aria-label="Responsável">${opt(resp,CF.resp,e=>e.name,'Todos os responsáveis')}</select>
   <select data-cf="per" aria-label="Período">${[3,6,12,18].map(n=>`<option value="${n}" ${CF.per===n?'selected':''}>Últimos ${n} meses</option>`).join('')}</select>
   ${CF.reg||CF.seg||CF.cli||CF.ctr||CF.resp?'<button class="btn sm" data-ct="clear">Limpar filtros</button>':''}</div>`;
  const pct=(a,b)=>b?nf(a*100/b,1)+'%':'—';
  const kp=`<div class="kpis">
   ${ckpi('Contratos ativos',nf(s.act),`${nf(s.n)} no filtro · ${nf(s.pts)} pontos de atendimento`)}
   ${ckpi('Colaboradores próprios',nf(s.emp),`${nf(s.empA)} em atividade · efetivo previsto ${nf(s.hc)}`)}
   ${ckpi('Terceiros',nf(s.cw),`${s.cwBlk} bloqueados · ${s.cwPend} com pendência`,s.cwBlk?'bad':s.cwPend?'warn':'ok','m-ctr-cworkers')}
   ${ckpi('Equipes operacionais',nf(s.teams),'')}
   ${ckpi('Acidentes',nf(s.caf+s.saf),`${s.caf} com afastamento · ${s.qa} quase acidentes`,s.caf?'bad':'ok','m-acc-incidents')}
   ${ckpi('Taxa de frequência (CAF)',s.tf==null?'—':nf(s.tf,2),s.hht?`${s.caf} CAF × 1.000.000 / ${nf(s.hht)} HHT`:'sem horas-homem',s.tf>3?'bad':s.tf>1.5?'warn':'ok','m-acc-tftg')}
   ${ckpi('Taxa de gravidade',s.tg==null?'—':nf(s.tg,0),`${nf(s.dl)} dias perdidos + ${nf(s.dd)} debitados`,s.tg>100?'warn':'ok','m-acc-tftg')}
   ${ckpi('Inspeções realizadas',nf(s.insp),`${s.inspLate} programadas em atraso · ${s.inspProg} a realizar`,s.inspLate?'warn':'ok','m-ops-inspections')}
   ${ckpi('Não conformidades abertas',nf(s.ncOpen+s.devOpen),`${s.ncOpen} de auditoria · ${s.devOpen} de campo`,s.ncOpen+s.devOpen?'warn':'ok','m-aud-ncs')}
   ${ckpi('Planos de ação vencidos',nf(s.actLate),`${s.actOpen} em aberto`,s.actLate?'bad':'ok','m-aud-actions')}
   ${ckpi('Treinamentos obrigatórios',s.trnPct==null?'—':nf(s.trnPct,1)+'%',`${nf(s.trnExp)} vencidos · ${nf(s.trnPend)} sem registro`,s.trnPct<90?'bad':s.trnPct<97?'warn':'ok','m-trn-tmatrix')}
   ${ckpi('Exames ocupacionais',nf(s.examLate),`vencidos ou pendentes · ${s.examPend} agendados`,s.examLate?'warn':'ok','m-health-exams')}
   ${ckpi('PGR do contrato',nf(s.n-s.pgrPend)+' de '+nf(s.n),'aprovados (demais em elaboração ou análise)',s.pgrPend?'warn':'ok','m-risk-riskinv')}
   ${ckpi('SLA médio dos contratos',s.sla==null?'—':nf(s.sla,1)+'%',`portal: ${pct(s.reqC,s.reqT)} das solicitações no prazo · ${s.reqLate} fora do SLA`,s.sla<97?'warn':'ok','m-wf-requests')}
   ${ckpi('Custo de EPI (12 meses)',brl(s.ppe),s.emp?brl(s.ppe/s.emp)+' por colaborador':'','','m-ppe-deliveries')}
   ${ckpi('DDS no período',nf(s.dds),`${nf(s.ddsPart)} participações`,'','m-ops-dds')}
  </div>`;
  // tendência mensal
  const ms=Array.from({length:CF.per},(_,i)=>addMonths(today(),-(CF.per-1-i)).slice(0,7));const mx=Math.max(1,...ms.map(m=>Math.max(s.monthly[m]?.i||0,(s.monthly[m]?.a||0)*5,(s.monthly[m]?.q||0)*5)));
  const trend=card('Tendência mensal: inspeções e acidentes',`<div class="cols">${ms.map(m=>{const v=s.monthly[m]||{a:0,q:0,i:0};return `<div class="col" title="${MES[+m.slice(5)-1]}/${m.slice(0,4)}: ${v.i} inspeções, ${v.a} acidentes, ${v.q} quase acidentes"><span class="area"><b>${v.a||''}</b><span class="stk" style="height:${v.i/mx*100}%"><i style="height:100%;background:var(--p)"></i></span></span><small>${MES[+m.slice(5)-1].slice(0,3)}</small></div>`}).join('')}</div><p class="mut" style="font-size:13px;margin:6px 0 0">Barras: inspeções concluídas. Número acima: acidentes do mês.</p>`);
  // ranking de contratos
  const rk=cs.map(c=>({c,s:cttStats([c])})).sort((a,b)=>b.s.pend-a.s.pend).slice(0,CF.ctr?1:15);
  const rank=card(`Contratos com mais pendências${cs.length>15&&!CF.ctr?' (15 de '+cs.length+')':''}`,`<div class="scroll"><div class="scroll"><table class="t stack"><thead><tr><th>Contrato</th><th>Regional</th><th class="num">Colab.</th><th class="num">Ações vencidas</th><th class="num">NC abertas</th><th class="num">Trein. venc./pend.</th><th class="num">Exames</th><th class="num">Terceiros bloq.</th><th class="num">TF</th><th class="num">SLA</th><th class="num">Pendências</th></tr></thead><tbody>${rk.map(({c,s:x})=>`<tr data-ct="pick" data-id="${esc(c.id)}" style="cursor:pointer"><td data-l="Contrato"><b>${esc(cttName(c.id))}</b><div class="mut" style="font-size:12px">${esc(c.segment)} · ${esc(c.city||'')}</div></td><td data-l="Regional">${esc((get('regions',c.region)?.name||'').replace('Regional ',''))}</td><td class="num" data-l="Colab.">${nf(x.emp)}</td><td class="num" data-l="Ações vencidas">${x.actLate}</td><td class="num" data-l="NC abertas">${x.ncOpen+x.devOpen}</td><td class="num" data-l="Treinamentos">${nf(x.trnExp)} / ${nf(x.trnPend)}</td><td class="num" data-l="Exames">${x.examLate}</td><td class="num" data-l="Terceiros bloq.">${x.cwBlk}</td><td class="num" data-l="TF">${x.tf==null?'—':nf(x.tf,2)}</td><td class="num" data-l="SLA">${c.slaActual!=null?nf(c.slaActual,1)+'%':'—'}</td><td class="num" data-l="Pendências">${badge(nf(x.pend),x.pend>150?'bad':x.pend>60?'warn':'ok')}</td></tr>`).join('')}</tbody></table></div></div><p class="mut" style="font-size:13px;margin:6px 0 0">Pendências = ações vencidas + NC de auditoria abertas + treinamentos vencidos ou sem registro + exames vencidos + terceiros bloqueados + inspeções atrasadas + solicitações fora do SLA. Toque em um contrato para filtrar.</p>`);
  const grp=(key,lab,name)=>{const g=new Map();cs.forEach(c=>{const k=c[key]||'—';if(!g.has(k))g.set(k,[]);g.get(k).push(c)});return card('Distribuição por '+lab,`<div class="scroll"><div class="scroll"><table class="t stack"><thead><tr><th>${esc(lab.charAt(0).toUpperCase()+lab.slice(1))}</th><th class="num">Contratos</th><th class="num">Pontos</th><th class="num">Colab.</th><th class="num">Acidentes</th><th class="num">TF</th><th class="num">Inspeções</th><th class="num">Trein. em dia</th><th class="num">Pendências</th></tr></thead><tbody>${[...g.entries()].map(([k,v])=>{const x=cttStats(v);return `<tr data-ct="${key==='region'?'preg':'pseg'}" data-id="${esc(k)}" style="cursor:pointer"><td data-l="${esc(lab)}"><b>${esc(name(k))}</b></td><td class="num" data-l="Contratos">${v.length}</td><td class="num" data-l="Pontos">${x.pts}</td><td class="num" data-l="Colab.">${nf(x.emp)}</td><td class="num" data-l="Acidentes">${x.caf+x.saf}</td><td class="num" data-l="TF">${x.tf==null?'—':nf(x.tf,2)}</td><td class="num" data-l="Inspeções">${nf(x.insp)}</td><td class="num" data-l="Trein. em dia">${x.trnPct==null?'—':nf(x.trnPct,1)+'%'}</td><td class="num" data-l="Pendências">${nf(x.pend)}</td></tr>`}).join('')}</tbody></table></div></div>`)};
  const byReg=grp('region','regional',k=>(get('regions',k)?.name||k)),bySeg=grp('segment','segmento',k=>k);
  // comparação de dois contratos
  const all=rows('contracts').sort((a,b)=>a.code.localeCompare(b.code));const A=CF.cmpA||rk[0]?.c.id||'',Bc=CF.cmpB||rk[rk.length-1]?.c.id||'';
  const sa=A?cttStats([get('contracts',A)].filter(Boolean)):null,sb=Bc?cttStats([get('contracts',Bc)].filter(Boolean)):null;
  const line=(l,fa,fb,better='down')=>{const a=fa(sa),b=fb(sb);const na=typeof a==='number'?a:null,nb=typeof b==='number'?b:null;const w=na!=null&&nb!=null&&na!==nb?((better==='down')===(na<nb)?'a':'b'):'';const fmt=v=>v==null?'—':typeof v==='number'?nf(v,v%1?2:0):v;return `<tr><td data-l="Indicador">${esc(l)}</td><td class="num" data-l="A" style="${w==='a'?'font-weight:700;color:var(--g)':''}">${fmt(a)}</td><td class="num" data-l="B" style="${w==='b'?'font-weight:700;color:var(--g)':''}">${fmt(b)}</td></tr>`};
  const cmp=card('Comparar dois contratos',`<div class="row" style="gap:8px;flex-wrap:wrap;margin-bottom:10px"><select data-cf="cmpA" aria-label="Contrato A">${all.map(c=>`<option value="${esc(c.id)}" ${c.id===A?'selected':''}>A: ${esc(cttName(c.id))}</option>`).join('')}</select><select data-cf="cmpB" aria-label="Contrato B">${all.map(c=>`<option value="${esc(c.id)}" ${c.id===Bc?'selected':''}>B: ${esc(cttName(c.id))}</option>`).join('')}</select></div>`+(sa&&sb?`<div class="scroll"><div class="scroll"><table class="t stack"><thead><tr><th>Indicador (últimos ${CF.per} meses)</th><th class="num">A</th><th class="num">B</th></tr></thead><tbody>
    ${line('Colaboradores',x=>x.emp,x=>x.emp,'none')}${line('Acidentes com afastamento',x=>x.caf,x=>x.caf)}${line('Quase acidentes registrados',x=>x.qa,x=>x.qa,'up')}${line('Taxa de frequência',x=>x.tf,x=>x.tf)}${line('Taxa de gravidade',x=>x.tg,x=>x.tg)}
    ${line('Inspeções realizadas por 100 colaboradores',x=>x.emp?x.insp*100/x.emp:null,x=>x.emp?x.insp*100/x.emp:null,'up')}${line('Não conformidades abertas',x=>x.ncOpen+x.devOpen,x=>x.ncOpen+x.devOpen)}${line('Ações vencidas',x=>x.actLate,x=>x.actLate)}
    ${line('Treinamentos em dia (%)',x=>x.trnPct,x=>x.trnPct,'up')}${line('Exames vencidos ou pendentes',x=>x.examLate,x=>x.examLate)}${line('Terceiros bloqueados',x=>x.cwBlk,x=>x.cwBlk)}${line('SLA do contrato (%)',x=>x.sla,x=>x.sla,'up')}${line('Custo de EPI por colaborador (R$)',x=>x.emp?x.ppe/x.emp:null,x=>x.emp?x.ppe/x.emp:null,'none')}
    </tbody></table></div></div><p class="mut" style="font-size:13px;margin:6px 0 0">Em verde, o melhor resultado de cada linha.</p>`:''));
  const one=CF.ctr&&get('contracts',CF.ctr);
  const det=one?card('Ficha do contrato',`<div class="grid2" style="gap:6px 18px">${[['Cliente',get('clients',one.client)?.name],['Segmento',one.segment],['Regional',get('regions',one.region)?.name],['Escopo',one.scope],['Vigência',fD(one.start)+' a '+fD(one.end)],['Situação',one.status],['Turnos',one.shifts],['Efetivo previsto / postos / equipes',nf(one.headcountPlanned)+' / '+nf(one.postsPlanned)+' / '+nf(one.teams)],['Gestor do contrato',get('employees',one.manager)?.name],['Coordenador operacional',get('employees',one.coordinator)?.name],['Supervisor',get('employees',one.supervisor)?.name],['Técnico de Segurança',get('employees',one.tst)?.name],['SLA meta / realizado',nf(one.slaTarget,1)+'% / '+nf(one.slaActual,1)+'%'],['Documentos obrigatórios',one.documents],['Obrigações de QSSMA',one.obligations]].map(([l,v])=>`<div><div class="mut" style="font-size:12px">${esc(l)}</div><div>${esc(v||'—')}</div></div>`).join('')}</div>`,`<button class="btn sm" data-act="open" data-e="contracts" data-id="${esc(one.id)}">Abrir cadastro</button>`)+card('Pontos de atendimento',`<div class="scroll"><div class="scroll"><table class="t stack"><thead><tr><th>Ponto</th><th class="num">Colab.</th><th class="num">Inspeções</th><th>Última inspeção</th></tr></thead><tbody>${rows('units').filter(u=>u.contract===one.id).map(u=>{const ins=(I.by.get(one.id)?.insp||[]).filter(r=>r.unit===u.id&&r.status==='Concluída');const last=ins.map(r=>r.date).sort().pop();return `<tr><td data-l="Ponto">${esc(u.name)}</td><td class="num" data-l="Colab.">${nf(rows('employees').filter(e=>e.unit===u.id).length)}</td><td class="num" data-l="Inspeções">${ins.length}</td><td data-l="Última">${last?fD(last):'—'}</td></tr>`}).join('')}</tbody></table></div></div>`):'';
  return `<div class="hd"><div><h1>Gestão por contrato</h1><p>Indicadores calculados a partir dos registros de ${nf(s.n)} contrato${s.n===1?'':'s'} no filtro.</p></div><div class="row"><a class="btn pri" href="#visita">Iniciar visita de campo</a></div></div>${filt}${kp}${det}<div class="grid2">${trend}${cmp}</div>${rank}<div class="grid2">${byReg}${bySeg}</div>
  <p class="note">Dados de saúde aparecem só como contagens administrativas (exames vencidos, pendentes e agendados). Diagnósticos e aptidão ficam restritos aos perfis de saúde.</p>`;
}

/* Visita de campo do técnico (celular): cliente > contrato > ponto > setor > checklist > NC > relatório */
const VCHK={
 'Saúde':['Diluição de saneantes conforme tabela e rótulo','Segregação de panos e baldes por área (crítica, semicrítica, não crítica)','Coletores de perfurocortantes abaixo do limite','Abrigo de resíduos identificado e higienizado','Uso de luvas, avental e máscara na limpeza terminal','FDS disponíveis no DML','Sinalização de piso molhado','Carro de limpeza em bom estado e sem obstruir rotas'],
 'Indústria':['Bloqueio de energia antes da limpeza de máquinas','Proteções de partes móveis instaladas','Produtos químicos rotulados (GHS) e com FDS','Rotas de pedestres segregadas de empilhadeiras','PT emitida para trabalho em altura ou espaço confinado','Uso de EPI conforme a função','Extintores desobstruídos e dentro da validade','Organização e limpeza do setor (5S)'],
 'Aeroportos':['Credencial válida para área restrita','Colete refletivo no pátio','Rotas de fuga livres de carros de limpeza','Esteiras bloqueadas antes da limpeza','Produtos químicos rotulados no carrinho','Inspeção diária da PEMT','Protetor auricular no pátio','Comunicação por rádio com a operação'],
 'Shopping centers':['Saídas de emergência desobstruídas','Ancoragem certificada para fachada e claraboias','Casa de máquinas sinalizada e trancada','Produtos concentrados separados de alimentos','Escadas e plataformas em bom estado','Extintores com carga válida','Sinalização de piso molhado em horário de público','Uso de EPI conforme a função'],
 'Condomínios e educação':['Roçadeira com proteção e área isolada','Escadas portáteis em bom estado','Produtos de limpeza em embalagem original','Pausas registradas no turno noturno da portaria','Caixa d’água e casa de bombas trancadas','Iluminação de emergência operante','Uso de EPI conforme a função','Organização dos depósitos de material de limpeza']
};
let VV=null;const vvNew=()=>({cli:'',ctr:'',unit:'',sector:'',start:null,geo:null,items:[],photos:[],obs:'',done:null,saving:false});
const RISKSEV={Baixo:'Baixa',Médio:'Média',Alto:'Alta',Crítico:'Crítica'},RISKDAYS={Baixo:30,Médio:15,Alto:7,Crítico:2};
function vVisit(){
  if(!hasCtt())return vCtrPanel();
  VV=VV||vvNew();const V_=VV;
  if(V_.done)return vVisitReport();
  const c=V_.ctr&&get('contracts',V_.ctr),u=V_.unit&&get('units',V_.unit);
  const myTst=MYU?.employee||'';const mine=rows('contracts').filter(x=>!myTst||x.tst===myTst||x.manager===myTst||!rows('contracts').some(y=>y.tst===myTst));
  const cls=[...new Set(mine.map(x=>x.client))].map(id=>get('clients',id)).filter(Boolean).sort((a,b)=>a.name.localeCompare(b.name));
  const step=(n,l,body,on)=>`<section class="card" style="margin-bottom:10px;${on?'':'opacity:.55'}"><h3 style="margin:0 0 8px">${n}. ${esc(l)}</h3>${body}</section>`;
  let h=`<div class="hd"><div><h1>Visita de campo</h1><p>${c?esc(cttName(c.id)):'Selecione o local da visita.'}${V_.start?' · iniciada às '+esc(V_.start.slice(11,16)):''}</p></div><div class="row"><a class="btn sm" href="#contratos">Gestão por contrato</a>${V_.ctr?'<button class="btn sm" data-vv="reset">Recomeçar</button>':''}</div></div>`;
  h+=step(1,'Cliente',`<select data-vf="cli" style="width:100%"><option value="">Selecione</option>${cls.map(x=>`<option value="${esc(x.id)}" ${x.id===V_.cli?'selected':''}>${esc(x.name)}</option>`).join('')}</select>`,true);
  if(V_.cli)h+=step(2,'Contrato',`<select data-vf="ctr" style="width:100%"><option value="">Selecione</option>${mine.filter(x=>x.client===V_.cli).map(x=>`<option value="${esc(x.id)}" ${x.id===V_.ctr?'selected':''}>${esc(x.code+' · '+(x.city||''))}</option>`).join('')}</select>`,true);
  if(c)h+=step(3,'Ponto de atendimento',`<select data-vf="unit" style="width:100%"><option value="">Selecione</option>${rows('units').filter(x=>x.contract===c.id).map(x=>`<option value="${esc(x.id)}" ${x.id===V_.unit?'selected':''}>${esc(x.name.split(' · ').slice(1).join(' · ')||x.name)}</option>`).join('')}</select>`,true);
  if(u)h+=step(4,'Setor ou posto de trabalho',`<select data-vf="sector" style="width:100%"><option value="">Selecione</option>${rows('sectors').filter(x=>x.unit===u.id).map(x=>`<option value="${esc(x.id)}" ${x.id===V_.sector?'selected':''}>${esc(x.name)}</option>`).join('')}</select>
    <details style="margin-top:8px"><summary>Criar novo setor ou posto durante a visita</summary><div class="row" style="gap:8px;margin-top:8px;flex-wrap:wrap"><input id="vv_ns" placeholder="Nome do setor ou posto" style="flex:1;min-width:180px"><input id="vv_na" placeholder="Área (opcional)" style="width:160px"><button class="btn" data-vv="newsec">Cadastrar</button></div><p class="mut" style="font-size:12px">O novo setor entra no cadastro do ponto e fica disponível para inspeções, riscos, PGR, APR e planos de ação.</p></details>`,true);
  if(V_.sector&&!V_.start)h+=`<button class="btn pri" style="width:100%;padding:14px;margin:6px 0 14px" data-vv="start">Iniciar visita (registrar entrada)</button>`;
  if(V_.start){
    if(!V_.items.length)V_.items=(VCHK[c.segment]||VCHK['Indústria']).map(q=>({q,st:'',risk:'Médio',owner:c.supervisor||c.manager||'',due:addMonths(today(),0),obs:'',photos:[]}));
    const team=rows('employees').filter(e=>e.contract===c.id&&['vtx-fun-20','vtx-fun-21','vtx-fun-23'].includes(e.jobrole)||e.id===c.manager||e.id===c.supervisor).sort((a,b)=>a.name.localeCompare(b.name)).slice(0,120);
    const ok=V_.items.filter(i=>i.st==='C').length,nc=V_.items.filter(i=>i.st==='NC').length,na=V_.items.filter(i=>i.st==='NA').length;
    h+=step(5,`Checklist ${c.segment} (${ok} conformes, ${nc} não conformes, ${na} não aplicáveis)`,V_.items.map((it,i)=>`<div style="border-top:1px solid var(--line);padding:10px 0"><div style="margin-bottom:6px">${esc(it.q)}</div>
      <div class="row" style="gap:6px">${[['C','Conforme','ok'],['NC','Não conforme','bad'],['NA','N/A','neu']].map(([k,l,t])=>`<button class="btn sm ${it.st===k?'pri':''}" data-vv="st" data-i="${i}" data-v="${k}" aria-pressed="${it.st===k}">${l}</button>`).join('')}</div>
      ${it.st==='NC'?`<div class="grid2" style="gap:8px;margin-top:8px">
        <label>Classificação do risco<select data-vi="risk" data-i="${i}">${Object.keys(RISKSEV).map(r=>`<option ${r===it.risk?'selected':''}>${r}</option>`).join('')}</select></label>
        <label>Responsável<select data-vi="owner" data-i="${i}">${team.map(e=>`<option value="${esc(e.id)}" ${e.id===it.owner?'selected':''}>${esc(e.name)}</option>`).join('')}</select></label>
        <label>Prazo<input type="date" data-vi="due" data-i="${i}" value="${esc(it.due)}"></label>
        <label>Foto da evidência<input type="file" accept="image/*" capture="environment" data-vp="${i}"></label>
        <label style="grid-column:1/-1">Observação<textarea data-vi="obs" data-i="${i}" rows="2">${esc(it.obs)}</textarea></label>
        ${it.photos.length?`<div class="mut" style="font-size:12px">${it.photos.length} foto(s) anexada(s)</div>`:''}</div>`:''}</div>`).join(''),true);
    h+=step(6,'Evidências gerais e observações',`<label>Fotos do local<input type="file" accept="image/*" capture="environment" multiple data-vp="g"></label><p class="mut" style="font-size:12px">${V_.photos.length+V_.items.reduce((s,i)=>s+i.photos.length,0)} foto(s) no total. A inspeção concluída exige ao menos 3 fotos.</p><textarea data-vi="gobs" rows="3" placeholder="Observações gerais da visita" style="width:100%">${esc(V_.obs)}</textarea>`,true);
    const pend=V_.items.filter(i=>!i.st).length;
    h+=`<button class="btn pri" style="width:100%;padding:14px;margin:6px 0 20px" data-vv="finish" ${V_.saving?'disabled':''}>${V_.saving?'Salvando…':pend?`Responda os ${pend} itens restantes`:'Finalizar visita e gerar relatório'}</button>`;
  }
  return h;
}
function vVisitReport(){const d=VV.done;const c=get('contracts',d.ctr),u=get('units',d.unit),s=get('sectors',d.sector);
  return `<div class="hd"><div><h1>Relatório da visita</h1><p>${esc(cttName(c?.id))}</p></div><div class="row"><button class="btn" onclick="window.print()">Imprimir ou salvar PDF</button><button class="btn pri" data-vv="reset">Nova visita</button></div></div>
  <section class="card"><div class="grid2" style="gap:6px 18px">${[['Ponto',u?.name],['Setor',s?.name],['Técnico',get('employees',MYU?.employee)?.name||ME.name],['Entrada',fD(d.start)],['Saída',fD(d.end)],['Itens avaliados',d.items.length],['Conformes',d.items.filter(i=>i.st==='C').length],['Não conformes',d.items.filter(i=>i.st==='NC').length]].map(([l,v])=>`<div><div class="mut" style="font-size:12px">${esc(l)}</div><div>${esc(v??'—')}</div></div>`).join('')}</div></section>
  <section class="card"><h3>Não conformidades e ações</h3>${d.items.filter(i=>i.st==='NC').map(i=>`<div class="slot"><div style="flex:1"><b>${esc(i.q)}</b><div class="mut" style="font-size:13px">Risco ${esc(i.risk)} · responsável ${esc(get('employees',i.owner)?.name||'—')} · prazo ${fD(i.due)}${i.obs?' · '+esc(i.obs):''}</div></div>${badge('Ação aberta','warn')}</div>`).join('')||'<p class="mut">Nenhuma não conformidade.</p>'}</section>
  <p class="row" style="gap:8px"><a class="btn" href="#m-ops-inspections">Ver inspeção</a><a class="btn" href="#m-ops-deviations">Ver desvios</a><a class="btn" href="#m-aud-actions">Ver planos de ação</a></p>${d.obs?`<section class="card"><h3>Observações</h3><p>${esc(d.obs)}</p></section>`:''}`}
async function vvPhoto(input){const k=input.dataset.vp;const files=[...input.files].filter(f=>/^image\//.test(f.type)).slice(0,4);for(const f of files){try{const data=await shrink(f,true);const pid=uid();await DB.doc(`t/${TID}/photos/${pid}`).set({id:pid,data});if(k==='g')VV.photos.push(pid);else VV.items[+k].photos.push(pid)}catch(x){toast('Não foi possível anexar a foto: '+(x.message||x))}}input.value='';render()}
async function vvFinish(){const V_=VV;if(V_.saving)return;const pend=V_.items.filter(i=>!i.st).length;if(pend)return toast(`Faltam ${pend} itens do checklist.`);
  const allPh=V_.photos.concat(...V_.items.map(i=>i.photos));if(allPh.length<3)return toast('Anexe ao menos 3 fotos de evidência para concluir a inspeção.');
  const c=get('contracts',V_.ctr),u=get('units',V_.unit),s=get('sectors',V_.sector);const ncs=V_.items.filter(i=>i.st==='NC');const end=new Date();const endS=ld(end)+'T'+end.toTimeString().slice(0,5);
  V_.saving=true;render();
  const ok=await withSig(`Finalizar inspeção · ${c.code} · ${s?.name||''}`,async()=>{
    const insp={id:uid(),title:'Visita de campo · '+(s?.name||u.name),kind:'Área',unit:u.id,sector:V_.sector,place:s?.name||'',inspector:MYU?.employee||c.tst,date:today(),time:V_.start.slice(11,16),status:'Concluída',checklist:V_.items.filter(i=>i.st!=='NA').length,nonconform:ncs.length,
      findings:(ncs.length?ncs.map(i=>'NC: '+i.q+(i.obs?' ('+i.obs+')':'')).join('; '):'Sem não conformidades.')+(V_.obs?' Observações: '+V_.obs:''),photos:allPh.slice(0,12),contract:c.id,client:c.client,segment:c.segment,region:c.region,checkIn:V_.start,checkOut:endS,geo:V_.geo||undefined,
      checklistModel:'Checklist '+c.segment,answers:V_.items.map(i=>({q:i.q,st:i.st}))};
    const si=await put('inspections',insp,null,'Visita de campo pelo celular');
    for(const i of ncs){const dv=await put('deviations',{id:uid(),description:i.q,details:(i.obs||i.q)+'. Registrado na visita de campo.',kind:'Condição insegura',unit:u.id,sector:V_.sector,location:s?.name||'',date:today(),reporter:insp.inspector,severity:RISKSEV[i.risk],action:'Corrigir e registrar evidência.',owner:i.owner,due:i.due,status:'Aberto',photos:i.photos,inspection:si.id,contract:c.id,segment:c.segment,region:c.region},null,'Gerado pela visita de campo');
      await put('actions',{id:uid(),title:'Tratar: '+i.q,origin:'Inspeção',kind:'Corretiva',why:'Não conformidade em visita de campo.',where:s?.name||u.name,unit:u.id,owner:i.owner,approver:insp.inspector,due:i.due,how:i.obs||'Corrigir a condição e anexar evidência.',priority:RISKSEV[i.risk],status:'Aberta',srcEnt:'deviations',srcId:dv.id,contract:c.id,segment:c.segment,region:c.region},null,'Gerado pela visita de campo')}
    return true});
  V_.saving=false;if(ok){V_.done={...V_,end:endS};toast(`Visita registrada: 1 inspeção${ncs.length?`, ${ncs.length} desvio(s) e ${ncs.length} ação(ões)`:''}.`)}render()}
document.addEventListener('change',ev=>{const t=ev.target;
  if(t.dataset.cf){const k=t.dataset.cf;CF[k]=k==='per'?+t.value:t.value;if(k==='seg'){CF.cli='';CF.ctr=''}if(k==='reg'||k==='cli')CF.ctr='';render();return}
  if(t.dataset.vf&&VV){const k=t.dataset.vf;VV[k]=t.value;if(k==='cli'){VV.ctr='';VV.unit='';VV.sector=''}if(k==='ctr'){VV.unit='';VV.sector=''}if(k==='unit')VV.sector='';render();return}
  if(t.dataset.vi&&VV){const k=t.dataset.vi;if(k==='gobs'){VV.obs=t.value;return}const it=VV.items[+t.dataset.i];if(it){it[k]=t.value;if(k==='risk')it.due=ld(new Date(Date.now()+RISKDAYS[t.value]*864e5))}return}
  if(t.dataset.vp&&VV){vvPhoto(t)}});
document.addEventListener('click',async ev=>{const b=ev.target.closest('[data-ct],[data-vv]');if(!b)return;
  if(b.dataset.ct==='pick'){CF.ctr=b.dataset.id;render();scrollTo(0,0)}else if(b.dataset.ct==='preg'){CF.reg=b.dataset.id;CF.ctr='';render()}else if(b.dataset.ct==='pseg'){CF.seg=b.dataset.id;CF.cli='';CF.ctr='';render()}else if(b.dataset.ct==='clear'){Object.assign(CF,{reg:'',seg:'',cli:'',ctr:'',resp:''});render()}
  const a=b.dataset.vv;if(!a||!VV)return;
  if(a==='reset'){VV=vvNew();render()}
  else if(a==='start'){VV.start=ld()+'T'+new Date().toTimeString().slice(0,5);if(navigator.geolocation)navigator.geolocation.getCurrentPosition(p=>{VV.geo={lat:+p.coords.latitude.toFixed(6),lng:+p.coords.longitude.toFixed(6),acc:Math.round(p.coords.accuracy),at:new Date().toISOString(),src:'gps'}},()=>{},{timeout:8000});render()}
  else if(a==='st'){const it=VV.items[+b.dataset.i];it.st=b.dataset.v;if(it.st==='NC')it.due=ld(new Date(Date.now()+RISKDAYS[it.risk]*864e5));render()}
  else if(a==='finish')vvFinish();
  else if(a==='newsec'){const nm=$('#vv_ns').value.trim();if(!nm)return toast('Informe o nome do setor ou posto.');const u=get('units',VV.unit);const dep=rows('departments').find(d=>d.unit===u.id);
    const okk=await withSig('Incluir setor · '+nm+' · '+u.name,async()=>{const r=await put('sectors',{id:uid(),name:nm,unit:u.id,department:dep?.id,area:$('#vv_na').value.trim()||'Criado em visita de campo',contract:u.contract,createdInVisit:true},null,'Criado durante visita de campo');VV.sector=r.id;return true});
    if(okk){toast('Setor cadastrado.');render()}}});
