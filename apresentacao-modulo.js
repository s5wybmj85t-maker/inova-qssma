/* iNOVA QSSMA · Módulo Apresentação
   O usuário escolhe o público, o recorte e os módulos. A plataforma monta a apresentação
   com os dados do cliente e escreve as manchetes por regras (sem IA nesta fase).
   Depende da ponte window.__inova.api exposta pelo app.html. Nada é gravado no banco:
   as apresentações salvas ficam no navegador (localStorage). */
(() => {
'use strict';
const AP = { aud: 'diretoria', unit: '', year: new Date().getFullYear(), mods: null, removed: new Set(), titles: {}, order: null, name: '', cache: null, cur: 0, bg: 'escuro' };
const LOGO_D = 'assets/logo-dark.png', LOGO_L = 'assets/logo.png';
const light = () => AP.bg === 'claro';
const api = () => window.__inova && window.__inova.api;

/* ---------- Públicos e capítulos (o arco narrativo) ---------- */
const AUD = {
  diretoria: { l: 'Diretoria', sub: 'Resultados, riscos e próximos passos', order: ['resultado', 'riscos', 'conformidade', 'pessoas', 'negocio'] },
  cliente: { l: 'Cliente ou contratante', sub: 'Como cuidamos da segurança na sua operação', order: ['negocio', 'resultado', 'pessoas', 'riscos', 'conformidade'] },
  auditoria: { l: 'Auditoria', sub: 'Evidências de conformidade e controle', order: ['conformidade', 'riscos', 'pessoas', 'resultado', 'negocio'] },
  integracao: { l: 'Integração de equipe', sub: 'Como trabalhamos com segurança aqui', order: ['riscos', 'pessoas', 'resultado', 'conformidade', 'negocio'], noSummary: true }
};
const CHAP = {
  resultado: ['Resultados de segurança', 'O que os números do período contam'],
  riscos: ['Riscos sob controle', 'Onde estão os perigos e como estão tratados'],
  pessoas: ['Pessoas preparadas e protegidas', 'Treinamento, saúde, proteção e participação'],
  conformidade: ['Conformidade e melhoria contínua', 'Requisitos legais, auditorias e ações'],
  negocio: ['Gestão e contratos', 'Estrutura, contratos e orçamento']
};
// Módulos sugeridos por público (o usuário pode marcar ou desmarcar qualquer um)
const DEF = {
  diretoria: 'org acc ops risk ptw comp aud trn health ppe ctt fin',
  cliente: 'org ctt acc ops trn ppe ctr ptw aud',
  auditoria: 'org comp aud risk docs trn health ppe env ptw',
  integracao: 'org risk ptw ppe fire cipa trn acc'
};
// Ordem de importância dentro de cada capítulo
const PRI = 'acc ops sec risk ptw conf alt nrg load mach flam chem eng trn health ppe cipa fire ctr team comp aud docs env wf ctt fin gov'.split(' ');
const MODCH = {
  acc: 'resultado', ops: 'resultado', sec: 'resultado',
  risk: 'riscos', ptw: 'riscos', conf: 'riscos', alt: 'riscos', nrg: 'riscos', load: 'riscos', mach: 'riscos', flam: 'riscos', chem: 'riscos', eng: 'riscos',
  trn: 'pessoas', health: 'pessoas', ppe: 'pessoas', team: 'pessoas', cipa: 'pessoas', fire: 'pessoas', ctr: 'pessoas',
  comp: 'conformidade', aud: 'conformidade', docs: 'conformidade', env: 'conformidade', wf: 'conformidade',
  ctt: 'negocio', fin: 'negocio', gov: 'negocio'
};

/* ---------- utilidades ---------- */
const E = s => api().esc(s);
const N = (n, d = 0) => api().nf(n, d);
const pctOf = (a, b) => (b ? Math.round(a * 100 / b) : null);
const chg = (cur, prev) => (prev ? Math.round(Math.abs(cur - prev) * 100 / prev) : null);
const plural = (n, s, p) => (n === 1 ? s : (p || s + 's'));
const lower1 = s => s.charAt(0).toLowerCase() + s.slice(1);
const SEV = { ok: 'ok', warn: 'warn', bad: 'bad', zero: 'ok', neu: '' };

/* ---------- blocos visuais dos slides ---------- */
const kpis = list => `<div class="ap-kpis n${Math.min(list.length, 4)}">${list.slice(0, 4).map(k => `<div class="ap-kpi ${SEV[k.tone] || ''}"><b>${E(k.v)}</b><span>${E(k.l)}</span>${k.sub ? `<small>${E(k.sub)}</small>` : ''}</div>`).join('')}</div>`;
const bars = (list, fmt = v => N(v), maxV) => { const max = maxV || Math.max(1, ...list.map(x => x.v)); return `<div class="ap-bars">${list.map(x => `<div class="ap-bar ${x.tone || ''}"><span class="l">${E(x.l)}</span><span class="tr"><i style="width:${Math.max(1.5, x.v * 100 / max)}%"></i></span><span class="v">${E(fmt(x.v))}</span></div>`).join('')}</div>` };
const table = (head, rows) => `<table class="ap-t"><thead><tr>${head.map(h => `<th>${E(h)}</th>`).join('')}</tr></thead><tbody>${rows.map(r => `<tr>${r.map(c => `<td>${c}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
const pill = (t, c) => `<span class="ap-pill ${c}">${E(t)}</span>`;
function cols(months, keys) { // months: [{a,o}], keys: legendas
  const max = Math.max(1, ...months.map(m => m.a + m.o)); const A = api();
  return `<div class="ap-cols">${months.map((m, i) => `<div class="c"><b>${m.a + m.o || ''}</b><span class="st" style="height:${(m.a + m.o) * 100 / max}%"><i class="o" style="flex-grow:${m.o}"></i><i class="a" style="flex-grow:${m.a}"></i></span><em>${A.MES[i]}</em></div>`).join('')}</div><div class="ap-leg"><span><i class="a"></i>${E(keys[0])}</span><span><i class="o"></i>${E(keys[1])}</span></div>`;
}
function matrix(rs) {
  const A = api(); let h = '<div class="ap-mx">';
  for (let s = 5; s >= 1; s--) { h += `<div class="ax">S${s}</div>`; for (let p = 1; p <= 5; p++) { const n = rs.filter(r => +r.prob === p && +r.sev === s).length; h += `<div class="cell ${A.lvlCls ? '' : ''} l${p * s >= 17 ? 4 : p * s >= 10 ? 3 : p * s >= 5 ? 2 : 1}">${n || ''}</div>` } }
  return h + '<div></div>' + [1, 2, 3, 4, 5].map(p => `<div class="ax">P${p}</div>`).join('') + '</div>';
}

/* ---------- geradores por módulo ---------- */
const nrCode = r => { const m = String(r.item || '').match(/NR[- ]?(\d{1,2})/i) || String(r.nr || '').match(/nr-?(\d{1,2})$/i); return m ? 'NR-' + m[1].padStart(2, '0') : 'Outros' };
// Cada gerador devolve slides { id, mod, kicker, title, sub, body, score, short }.
// score > 0: boa notícia; score < 0: ponto de atenção. "short" entra no slide "Em resumo".
function wk(mod) { const A = api(); return Object.keys(A.W).filter(k => A.W[k].mod === mod); }
function kv(k) { const A = api(); try { const w = A.W[k], x = A.kval(k); return { k, l: w.l, v: x.v, sub: x.sub, tone: x.tone, neutral: w.neutral || w.calc || w.yoy, cmp: x.cmp } } catch (e) { return null } }

const G = {
  org(c) {
    const A = api(); const us = A.rows('units').filter(u => !c.unit || u.id === c.unit);
    const emp = A.rowsD('employees').filter(e => e.status !== 'Desligado');
    const sec = A.rowsD('sectors').length, jr = A.rows('jobroles').length;
    const out = [{ id: 'org:quem', mod: 'org', kicker: 'Quem somos', title: `${N(emp.length)} ${plural(emp.length, 'colaborador', 'colaboradores')} em ${N(us.length)} ${plural(us.length, 'unidade')}, com a segurança gerida em um só lugar`, sub: c.unitName ? `Recorte: ${c.unitName}` : 'Visão consolidada de todas as unidades', body: kpis([{ l: plural(us.length, 'Unidade'), v: N(us.length) }, { l: 'Colaboradores ativos', v: N(emp.length) }, { l: 'Setores', v: N(sec) }, { l: 'Funções', v: N(jr) }]), score: 0 }];
    if (!c.unit && us.length > 1) {
      const by = new Map(); emp.forEach(e => by.set(e.unit, (by.get(e.unit) || 0) + 1));
      const top = us.map(u => ({ l: u.name, v: by.get(u.id) || 0 })).sort((a, b) => b.v - a.v).slice(0, 8);
      out.push({ id: 'org:unid', mod: 'org', kicker: 'Onde estamos', title: `${top[0] ? top[0].l + ' concentra a maior equipe' : 'Distribuição das equipes'}`, sub: us.length > 8 ? `As 8 maiores de ${N(us.length)} unidades` : 'Colaboradores ativos por unidade', body: bars(top), score: 0 });
    }
    return out;
  },
  acc(c) {
    const A = api(); const a = A.tftg(c.year, c.unit, 0, c.cut), b = A.tftg(c.year - 1, c.unit, 0, c.cut);
    const last = A.rowsD('incidents').filter(r => r.kind === 'Acidente com afastamento' && r.date && r.date <= A.today()).map(r => r.date).sort().pop();
    const dsa = last ? -A.daysTo(last) : null;
    let title, score;
    if (!a.ac.length) { title = `Zero acidentes em ${c.year}${c.perTxt}`; score = 3 }
    else if (a.caf.length < b.caf.length) { title = `Acidentes com afastamento caíram ${chg(a.caf.length, b.caf.length)}% em relação a ${c.year - 1}`; score = 3 }
    else if (a.caf.length > b.caf.length) { title = `Acidentes com afastamento passaram de ${b.caf.length} para ${a.caf.length}: a resposta já está em plano de ação`; score = -3 }
    else { title = `${a.ac.length} ${plural(a.ac.length, 'acidente')} em ${c.year}, mesmo patamar de ${c.year - 1}`; score = 0 }
    const short = !a.ac.length ? `Zero acidentes em ${c.year}` : a.caf.length < b.caf.length ? `Afastamentos ${chg(a.caf.length, b.caf.length)}% menores que em ${c.year - 1}` : a.caf.length > b.caf.length ? `Afastamentos subiram de ${b.caf.length} para ${a.caf.length}` : `Acidentes estáveis em relação a ${c.year - 1}`;
    const out = [{ id: 'acc:tf', mod: 'acc', kicker: 'Acidentes e indicadores', title, sub: a.hht ? `Taxa de frequência ${a.tf == null ? 'sem dado' : N(a.tf, 2)} e taxa de gravidade ${a.tg == null ? 'sem dado' : N(a.tg, 0)} sobre ${N(a.hht)} horas-homem trabalhadas` : 'Lance as horas-homem para calcular TF e TG', score, short,
      body: kpis([{ l: 'Acidentes no período', v: N(a.ac.length), sub: `${c.year - 1}: ${b.ac.length}`, tone: a.ac.length > b.ac.length ? 'bad' : 'ok' }, { l: 'Com afastamento', v: N(a.caf.length), sub: `${c.year - 1}: ${b.caf.length}`, tone: a.caf.length ? 'warn' : 'ok' }, { l: 'Taxa de frequência', v: a.tf == null ? 'sem dado' : N(a.tf, 2), sub: b.tf == null ? '' : `${c.year - 1}: ${N(b.tf, 2)}` }, { l: 'Dias sem acidente com afastamento', v: dsa == null ? 'sem registro' : N(dsa), tone: 'ok' }]) }];
    const m = Array.from({ length: 12 }, () => ({ a: 0, o: 0 }));
    A.rowsD('incidents').forEach(r => { if (!r.date || +r.date.slice(0, 4) !== c.year) return; const k = +r.date.slice(5, 7) - 1; if (/^Acidente (com|sem)/.test(r.kind || '')) m[k].a++; else m[k].o++ });
    const ta = m.reduce((s, x) => s + x.a, 0), to = m.reduce((s, x) => s + x.o, 0);
    if (ta + to) out.push({ id: 'acc:mes', mod: 'acc', kicker: 'Ocorrências mês a mês', title: ta && to / ta >= 3 ? `Para cada acidente, ${N(to / ta, 0)} outras ocorrências reportadas: a cultura de reporte está ativa` : `${N(ta + to)} ocorrências registradas em ${c.year}`, sub: 'Acidentes e demais ocorrências (incidentes, quase acidentes, trajeto, primeiros socorros)', body: cols(m, ['Acidentes', 'Outras ocorrências']), score: ta && to / ta >= 3 ? 1 : 0, short: ta && to / ta >= 3 ? `${N(to / ta, 0)} reportes para cada acidente` : '' });
    return out;
  },
  risk(c) {
    const A = api(); const rs = A.rowsD('risks').filter(r => r.status !== 'Eliminado');
    const crit = rs.filter(r => A.lvl(r) >= 10); const acts = A.rowsD('actions').filter(r => r.origin === 'Risco/PGR' && A.OPENA(r));
    const out = [{ id: 'risk:mx', mod: 'risk', kicker: 'Riscos e PGR', title: crit.length ? `${N(crit.length)} ${plural(crit.length, 'risco alto ou crítico mapeado', 'riscos altos ou críticos mapeados')} e priorizados no PGR` : 'Nenhum risco alto ou crítico em aberto no inventário', sub: `${N(rs.length)} riscos ativos no inventário · ${N(acts.length)} ${plural(acts.length, 'ação', 'ações')} de controle em andamento`, body: `<div class="ap-split">${matrix(rs)}<div>${kpis([{ l: 'Riscos ativos', v: N(rs.length) }, { l: 'Altos e críticos', v: N(crit.length), tone: crit.length ? 'bad' : 'ok' }, { l: 'Ações de controle abertas', v: N(acts.length) }])}</div></div>`, score: crit.length ? -1 : 2, short: crit.length ? `${N(crit.length)} riscos altos ou críticos em tratamento` : 'Nenhum risco alto ou crítico' }];
    if (crit.length) {
      const top = crit.slice().sort((a, b) => A.lvl(b) - A.lvl(a)).slice(0, 6);
      out.push({ id: 'risk:top', mod: 'risk', kicker: 'Onde está o maior risco', title: 'Os riscos que mais pedem atenção e como estão sendo tratados', sub: `Os ${top.length} de maior nível (probabilidade × severidade)`, body: table(['Perigo', 'Unidade', 'Nível', 'Situação'], top.map(r => { const n = A.lvl(r); return [E(r.hazard || ''), E(A.get('units', r.unit)?.name || ''), pill(n + ' · ' + A.lvlName(n), n >= 17 ? 'bad' : 'warn'), E(r.status || '')] })), score: 0 });
    }
    return out;
  },
  ptw(c) {
    const A = api(); const ps = A.rowsD('permits').filter(r => r.from && +String(r.from).slice(0, 4) === c.year);
    const g = k => kv(k)?.v || 0; const late = g('permitsLate'), gas = g('gasOut');
    const byK = {}; ps.forEach(p => { const k = (p.kind || 'Outra').split(' · ')[0]; byK[k] = (byK[k] || 0) + 1 });
    const bl = Object.entries(byK).map(([l, v]) => ({ l, v })).sort((a, b) => b.v - a.v).slice(0, 6);
    return [{ id: 'ptw:pt', mod: 'ptw', kicker: 'Permissões de trabalho', title: late || gas ? `${N(late + gas)} ${plural(late + gas, 'permissão pede', 'permissões pedem')} ação imediata em campo` : `${N(ps.length)} ${plural(ps.length, 'permissão emitida', 'permissões emitidas')} em ${c.year}, nenhuma vencida em campo`, sub: 'Atividades críticas liberadas com análise de risco e assinatura', body: `<div class="ap-split">${bars(bl.length ? bl : [{ l: 'Sem permissões no período', v: 0 }])}<div>${kpis([{ l: 'Liberadas em campo agora', v: N(g('permitsActive')) }, { l: 'Aguardando liberação', v: N(g('permitsWait')), tone: g('permitsWait') ? 'warn' : 'ok' }, { l: 'Com prazo vencido', v: N(late), tone: late ? 'bad' : 'ok' }])}</div></div>`, score: late || gas ? -2 : ps.length ? 1 : 0, short: late || gas ? `${N(late + gas)} ${plural(late + gas, 'permissão', 'permissões')} com pendência em campo` : ps.length ? `${N(ps.length)} permissões sem nenhuma vencida` : '' }];
  },
  comp(c) {
    const A = api(); const q = A.rowsD('requirements').filter(r => r.applicability === 'Aplicável' && r.status !== 'Não avaliado');
    if (!q.length) return [{ id: 'comp:nr', mod: 'comp', kicker: 'NRs e compliance', title: 'Requisitos legais ainda em avaliação', sub: 'Avalie a aplicabilidade e a conformidade por NR para ver o índice', body: '', score: 0 }];
    const ok = q.filter(r => r.status === 'Conforme').length; const p = pctOf(ok, q.length);
    const by = new Map(); q.forEach(r => { const k = A.get('nrs', r.nr)?.code || nrCode(r); const x = by.get(k) || { n: 0, ok: 0 }; x.n++; if (r.status === 'Conforme') x.ok++; by.set(k, x) });
    const list = [...by.entries()].map(([l, x]) => ({ l, v: Math.round(x.ok * 100 / x.n), tone: x.ok * 100 / x.n >= 85 ? 'ok' : x.ok * 100 / x.n >= 70 ? 'warn' : 'bad' })).sort((a, b) => a.v - b.v);
    const worst = list[0];
    return [{ id: 'comp:nr', mod: 'comp', kicker: 'NRs e compliance', title: `${p}% de conformidade legal nos ${N(q.length)} requisitos avaliados`, sub: worst && worst.v < 100 ? `Maior lacuna: ${worst.l} (${worst.v}% conforme). As demais, do menor para o maior índice:` : 'Todas as normas avaliadas estão conformes', body: bars(list.slice(0, 9), v => v + '%', 100), score: p >= 85 ? 2 : p >= 70 ? 0 : -2, short: `${p}% de conformidade legal` }];
  },
  aud(c) {
    const A = api(); const rs = A.rowsD('actions'); const open = rs.filter(A.OPENA); const late = open.filter(r => A.late(r.due));
    const done = rs.filter(r => ['Concluída', 'Eficácia validada'].includes(r.status) && A.inY(r.updatedAt || r.due)).length;
    const ncs = A.rowsD('ncs').filter(r => r.status !== 'Encerrada').length;
    const st = ['Aberta', 'Em andamento', 'Reaberta', 'Concluída', 'Eficácia validada'].map(s => ({ l: s, v: rs.filter(r => r.status === s).length, tone: ['Concluída', 'Eficácia validada'].includes(s) ? 'ok' : s === 'Reaberta' ? 'bad' : 'warn' }));
    const lp = pctOf(late.length, open.length) || 0;
    return [{ id: 'aud:act', mod: 'aud', kicker: 'Auditorias e planos de ação', title: late.length ? `${N(open.length)} ${plural(open.length, 'ação aberta', 'ações abertas')}, ${N(late.length)} fora do prazo` : `${N(done)} ${plural(done, 'ação concluída', 'ações concluídas')} em ${c.year} e nenhuma atrasada`, sub: `${N(ncs)} ${plural(ncs, 'não conformidade aberta', 'não conformidades abertas')} · cada ação tem responsável, prazo e evidência`, body: `<div class="ap-split">${bars(st)}<div>${kpis([{ l: 'Concluídas no ano', v: N(done), tone: 'ok' }, { l: 'Em aberto', v: N(open.length) }, { l: 'Atrasadas', v: N(late.length), tone: late.length ? 'bad' : 'ok' }])}</div></div>`, score: !late.length ? 2 : lp > 25 ? -2 : -1, short: late.length ? `${N(late.length)} ações fora do prazo` : `${N(done)} ações concluídas, nenhuma atrasada` }];
  },
  trn(c) {
    const A = api(); const m = A.tmatrix(); if (!m.length) return [{ id: 'trn:mx', mod: 'trn', kicker: 'Treinamentos', title: 'Matriz de treinamentos ainda sem cursos vinculados às funções', sub: '', body: '', score: 0 }];
    const ok = m.filter(x => x.st === 'Válido').length, p = pctOf(ok, m.length); const soon = m.filter(x => x.st === 'A vencer').length;
    const by = new Map(); m.forEach(x => { const k = x.c.id; const y = by.get(k) || { l: x.c.name, n: 0, ok: 0 }; y.n++; if (x.st === 'Válido') y.ok++; by.set(k, y) });
    const list = [...by.values()].filter(x => x.n >= 3).map(x => ({ l: x.l, v: Math.round(x.ok * 100 / x.n), tone: x.ok * 100 / x.n >= 90 ? 'ok' : x.ok * 100 / x.n >= 70 ? 'warn' : 'bad' })).sort((a, b) => a.v - b.v).slice(0, 8);
    const ses = A.rowsD('tsessions').filter(s => A.inY(s.date) && s.status !== 'Cancelada').length;
    return [{ id: 'trn:mx', mod: 'trn', kicker: 'Treinamentos', title: `${p}% da matriz de treinamentos obrigatórios atendida`, sub: `${N(ses)} ${plural(ses, 'turma', 'turmas')} em ${c.year} · ${N(soon)} ${plural(soon, 'certificado vence', 'certificados vencem')} nos próximos 30 dias · cursos com menor cobertura:`, body: bars(list, v => v + '%', 100), score: p >= 90 ? 2 : p >= 75 ? 0 : -2, short: `${p}% da matriz de treinamentos em dia` }];
  },
  health(c) {
    const A = api(); const done = A.rowsD('exams').filter(r => A.inY(r.date)).length; const g = k => kv(k)?.v || 0;
    const due = g('examsDue');
    // Somente contagens agregadas. Nenhum dado clínico (resultado, CID, notas) entra no slide.
    return [{ id: 'health:aso', mod: 'health', kicker: 'Saúde ocupacional', title: `${N(done)} ${plural(done, 'exame ocupacional realizado', 'exames ocupacionais realizados')} em ${c.year}${due ? `, ${N(due)} a programar` : ', nenhum vencido'}`, sub: 'Indicadores agregados do PCMSO. Dados clínicos individuais não aparecem nesta apresentação.', body: kpis([{ l: 'Exames realizados no ano', v: N(done), tone: 'ok' }, { l: 'Vencidos ou a vencer (30 d)', v: N(due), tone: due ? 'warn' : 'ok' }, { l: 'Afastados sem exame de retorno', v: N(g('leavesActive')), tone: g('leavesActive') ? 'warn' : 'ok' }, { l: 'Campanhas em curso', v: N(g('campaignsActive')) }]), score: due ? -1 : 1, short: due ? `${N(due)} exames a programar` : 'Exames ocupacionais em dia' }];
  },
  ppe(c) {
    const A = api(); const dl = A.rowsD('deliveries').filter(r => A.inY(r.date)); const qty = dl.reduce((s, r) => s + (+r.qty || 0), 0);
    const g = k => kv(k)?.v || 0; const low = g('ppeLow'), ca = g('caExp');
    return [{ id: 'ppe:ent', mod: 'ppe', kicker: 'EPI e EPC', title: `${N(qty)} EPIs entregues em ${c.year}, com assinatura de recebimento`, sub: ca || low ? `${N(ca)} ${plural(ca, 'CA vencido ou a vencer', 'CAs vencidos ou a vencer')} e ${N(low)} ${plural(low, 'item', 'itens')} no estoque mínimo` : 'CAs válidos e estoque acima do mínimo', body: kpis([{ l: 'Entregas no ano', v: N(dl.length) }, { l: 'Itens entregues', v: N(qty), tone: 'ok' }, { l: 'CAs a renovar (60 d)', v: N(ca), tone: ca ? 'warn' : 'ok' }, { l: 'EPIs no estoque mínimo', v: N(low), tone: low ? 'warn' : 'ok' }]), score: ca || low ? 0 : 1, short: `${N(qty)} EPIs entregues` }];
  },
  ops(c) {
    const i = kv('inspMonth'), d = kv('ddsMonth'), dv = kv('devPer'), op = kv('devOpen');
    const up = i && i.cmp && i.cmp.prev && i.cmp.cur > i.cmp.prev;
    return [{ id: 'ops:campo', mod: 'ops', kicker: 'Operações de SST', title: up ? `Inspeções subiram ${chg(i.cmp.cur, i.cmp.prev)}% em relação a ${c.year - 1}: mais presença em campo` : `${N(i ? i.v : 0)} inspeções e ${N(d ? d.v : 0)} DDS em ${c.year}: a rotina de campo em números`, sub: `${N(dv ? dv.v : 0)} desvios registrados no período, ${N(op ? op.v : 0)} ainda abertos`, body: kpis([{ l: 'Inspeções realizadas', v: N(i ? i.v : 0), sub: i && i.cmp ? `${c.year - 1}: ${N(i.cmp.prev)}` : '' }, { l: 'DDS realizados', v: N(d ? d.v : 0), sub: d && d.cmp ? `${c.year - 1}: ${N(d.cmp.prev)}` : '' }, { l: 'Desvios registrados', v: N(dv ? dv.v : 0) }, { l: 'Desvios abertos', v: N(op ? op.v : 0), tone: op && op.v ? 'warn' : 'ok' }]), score: up ? 2 : 1, short: up ? `Inspeções ${chg(i.cmp.cur, i.cmp.prev)}% acima de ${c.year - 1}` : `${N(i ? i.v : 0)} inspeções no ano` }];
  },
  ctt(c) {
    const A = api(); const cs = A.rowsAll('contracts'); const act = cs.filter(r => r.status === 'Ativo');
    const regs = A.rowsAll('regions'); const cli = new Set(act.map(r => r.client)).size;
    const hc = act.reduce((s, r) => s + (+r.headcountPlanned || 0), 0);
    const by = new Map(); act.forEach(r => by.set(r.region, (by.get(r.region) || 0) + 1));
    const list = [...by.entries()].map(([k, v]) => ({ l: A.get('regions', k)?.name || 'Sem regional', v })).sort((a, b) => b.v - a.v).slice(0, 8);
    const ending = act.filter(r => r.end && A.daysTo(r.end) >= 0 && A.daysTo(r.end) <= 90).length;
    return [{ id: 'ctt:ctr', mod: 'ctt', kicker: 'Contratos e regionais', title: `${N(act.length)} ${plural(act.length, 'contrato ativo', 'contratos ativos')} em ${N(regs.length)} ${plural(regs.length, 'regional', 'regionais')}, para ${N(cli)} ${plural(cli, 'cliente')}`, sub: `${hc ? N(hc) + ' pessoas de efetivo previsto · ' : ''}${N(ending)} ${plural(ending, 'contrato vence', 'contratos vencem')} em 90 dias`, body: bars(list), score: 1, short: `${N(act.length)} contratos ativos` }];
  },
  fin(c) {
    const A = api(); const b = A.budgetSum(); if (!b.bs.length) return [];
    const p = b.orc ? Math.round((b.real + b.com) * 100 / b.orc) : 0; const over = b.fc > b.orc;
    return [{ id: 'fin:orc', mod: 'fin', kicker: 'Gestão financeira', title: `${p}% do orçamento de SST executado em ${c.year}${over ? ', com previsão acima do orçado' : ', dentro do previsto'}`, sub: `${A.brl(b.real + b.com)} executados de ${A.brl(b.orc)} orçados`, body: kpis([{ l: 'Orçado no ano', v: A.brl(b.orc) }, { l: 'Executado', v: p + '%', tone: p > 100 ? 'bad' : 'ok' }, { l: 'Previsão de fechamento', v: A.brl(b.fc), tone: over ? 'bad' : 'ok' }]), score: over ? -1 : 1, short: over ? 'Orçamento com previsão acima do orçado' : `Orçamento ${p}% executado, dentro do previsto` }];
  }
};
// Demais módulos: indicadores do painel do próprio módulo, com manchete por regra.
function generic(m, c) {
  const A = api(); const M = A.MOD[m]; const ks = wk(m).map(kv).filter(Boolean);
  const att = ks.filter(x => !x.neutral && typeof x.v === 'number' && x.v > 0).sort((a, b) => (b.tone === 'bad') - (a.tone === 'bad') || b.v - a.v);
  const list = ks.slice(0, 4).map(x => ({ l: x.l, v: typeof x.v === 'number' ? N(x.v) : x.v, sub: x.sub, tone: x.neutral ? '' : x.tone }));
  if (list.length < 4) M.ents.forEach(e => { if (list.length < 4 && A.ENT[e]) list.push({ l: A.ENT[e].l, v: N(A.rowsD(e).length), sub: 'registros' }) });
  const a = att[0];
  return [{ id: m + ':ind', mod: m, kicker: M.l, title: a ? `${N(a.v)} ${lower1(a.l)}${att.length > 1 ? ` e mais ${att.length - 1} ${plural(att.length - 1, 'ponto', 'pontos')} de atenção` : ''}` : `${M.l}: nada vencido ou pendente no período`, sub: a ? 'Itens já listados nos próximos passos, com responsável e prazo' : 'Indicadores do módulo no recorte selecionado', body: kpis(list), score: a ? (a.tone === 'bad' ? -1 : 0) : 1, short: a ? '' : `${M.l} em dia` }];
}

/* ---------- montagem da apresentação ---------- */
function eligible() { const A = api(); return A.MODS.filter(m => m.id !== 'adm' && A.canR(m.id) && (m.id !== 'ctt' || A.hasCtt())).map(m => m.id); }
function selMods() { const el = eligible(); const def = new Set(DEF[AP.aud].split(' ')); return el.filter(m => AP.mods ? AP.mods.has(m) : def.has(m)); }
function ctx() {
  const A = api(); const s = A.scope(); const curY = new Date().getFullYear(); const per = AP.year === curY ? 'YTD' : 'FY';
  const cut = per === 'YTD' ? A.today().slice(5, 10) : '12-31';
  return { year: AP.year, unit: AP.unit, unitName: AP.unit ? (A.get('units', AP.unit)?.name || '') : '', per, cut, perTxt: per === 'YTD' ? ` até ${A.fD(A.today())}` : '', aud: AUD[AP.aud] || AUD.diretoria, tname: (s.SET && s.SET.displayName) || (A.state().T || {}).name || '' };
}
function build() {
  const A = api(); const key = JSON.stringify([A.state().TID, AP.aud, AP.unit, AP.year, selMods(), Object.values(A.state().D).map(a => a && a.length).join('.')]);
  if (AP.cache && AP.cache.key === key) return AP.cache.deck;
  const s0 = A.scope(); A.setScope(AP.unit, AP.year, AP.year === new Date().getFullYear() ? 'YTD' : 'FY');
  let deck;
  try { deck = build0() } finally { A.setScope(s0.DUNIT, s0.DYEAR, s0.PER) }
  AP.cache = { key, deck }; return deck;
}
function build0() {
  const A = api(); const c = ctx(); const mods = selMods(); const sl = {};
  mods.forEach(m => { let r = []; try { r = (G[m] ? G[m](c) : generic(m, c)) || [] } catch (e) { console.warn('Apresentação: falha no módulo', m, e) } sl[m] = r });
  const cover = { id: 'x:capa', mod: '', kind: 'cover', kicker: `Relatório QSSMA · ${c.year}${c.per === 'YTD' ? ' (acumulado até hoje)' : ''}`, title: c.tname, sub: c.aud.sub + (c.unitName ? ` · ${c.unitName}` : '') };
  const deck = [cover];
  (sl.org || []).forEach(x => deck.push(x));
  const body = mods.filter(m => m !== 'org').flatMap(m => sl[m]);
  if (!c.aud.noSummary) {
    const good = body.filter(x => x.score > 0 && x.short).sort((a, b) => b.score - a.score).slice(0, 2);
    const bad = body.filter(x => x.score < 0 && x.short).sort((a, b) => a.score - b.score).slice(0, good.length < 2 ? 2 : 1);
    const items = good.map(x => ['ok', x]).concat(bad.map(x => ['warn', x]));
    if (items.length) deck.push({ id: 'x:resumo', mod: '', kind: 'summary', kicker: 'Em resumo', title: bad.length ? 'O que avançou e onde vamos agir' : 'Um período de resultados consistentes', sub: `${c.year}${c.unitName ? ' · ' + c.unitName : ''}`, body: `<div class="ap-sum">${items.map(([t, x], i) => `<div class="ap-sc ${t}"><em>${t === 'ok' ? 'Avanço' : 'Atenção'}</em><b>${E(x.short)}</b><span>${E(A.MOD[x.mod]?.l || '')}</span></div>`).join('')}</div>` });
  }
  let chN = 0;
  c.aud.order.forEach(ch => {
    const ms = mods.filter(m => MODCH[m] === ch || (!MODCH[m] && ch === 'conformidade' && m !== 'org')).sort((a, b) => PRI.indexOf(a) - PRI.indexOf(b)); const xs = ms.flatMap(m => sl[m]);
    if (!xs.length) return; chN++;
    if (xs.length >= 2) deck.push({ id: 'x:cap-' + ch, mod: '', kind: 'divider', kicker: 'Capítulo ' + chN, title: CHAP[ch][0], sub: CHAP[ch][1] });
    xs.forEach(x => deck.push(x));
  });
  const al = A.alerts().filter(x => { const m = A.W[x.k]?.mod || (x.k === 'trnPending' ? 'trn' : x.k === 'chem' ? 'chem' : ''); return !m || mods.includes(m) }).sort((a, b) => (b.tone === 'bad') - (a.tone === 'bad') || b.n - a.n).slice(0, 6);
  deck.push({ id: 'x:passos', mod: '', kind: 'steps', kicker: 'Próximos passos', title: al.length ? `${al.length} ${plural(al.length, 'frente', 'frentes')} para os próximos 30 dias` : 'Sem pendências abertas: o foco é manter o padrão', sub: al.length ? 'Pendências calculadas pela plataforma, já com responsável e prazo no sistema' : 'Nenhum item vencido ou atrasado nos módulos apresentados', body: al.length ? `<ol class="ap-steps">${al.map(x => `<li class="${x.tone}"><b>${N(x.n)}</b><span>${E(x.l)}</span></li>`).join('')}</ol>` : '' });
  deck.push({ id: 'x:fim', mod: '', kind: 'closing', kicker: '', title: 'Segurança que se prova.', sub: c.tname });
  return deck;
}
function visibleDeck() {
  let d = build().filter(s => !AP.removed.has(s.id));
  if (AP.order) { const ix = new Map(AP.order.map((id, i) => [id, i])); d = d.map((s, i) => [s, ix.has(s.id) ? ix.get(s.id) : 1000 + i]).sort((a, b) => a[1] - b[1]).map(x => x[0]) }
  return d.map(s => AP.titles[s.id] ? { ...s, ...AP.titles[s.id] } : s);
}

/* ---------- desenho de um slide (1600 × 900) ---------- */
function slideHtml(s, i, n) {
  const A = api(); const c = ctx(); const k = s.kind || 'std'; const LOGO = light() ? LOGO_L : LOGO_D;
  const foot = `<footer><img src="${LOGO}" alt=""><span>${E(c.tname)}</span><span class="pg">${i + 1} / ${n}</span></footer>`;
  if (k === 'cover') return `<div class="ap-s ${light() ? 'ap-light ' : ''}ap-cover"><img class="lg" src="${LOGO}" alt="iNOVA QSSMA"><div class="ap-kick">${E(s.kicker)}</div><h1>${E(s.title)}</h1><p class="ap-sub">${E(s.sub)}</p><p class="ap-date">Gerado em ${E(A.fD(A.today()))} com dados da plataforma iNOVA QSSMA</p></div>`;
  if (k === 'closing') return `<div class="ap-s ${light() ? 'ap-light ' : ''}ap-closing"><img class="lg" src="${LOGO}" alt="iNOVA QSSMA"><h1>${E(s.title)}</h1><p class="ap-sub">${E(s.sub)}</p></div>`;
  if (k === 'divider') return `<div class="ap-s ${light() ? 'ap-light ' : ''}ap-divider"><div class="ap-kick">${E(s.kicker)}</div><h1>${E(s.title)}</h1><p class="ap-sub">${E(s.sub)}</p>${foot}</div>`;
  return `<div class="ap-s ${light() ? 'ap-light ' : ''}ap-std">${s.kicker ? `<div class="ap-kick">${E(s.kicker)}</div>` : ''}<h2>${E(s.title)}</h2>${s.sub ? `<p class="ap-sub">${E(s.sub)}</p>` : ''}<div class="ap-body">${s.body || ''}</div>${foot}</div>`;
}

/* ---------- tela do módulo ---------- */
const store = () => { try { return JSON.parse(localStorage.getItem('inova.apres.' + api().state().TID) || '[]') } catch (e) { return [] } };
const storeSet = v => { try { localStorage.setItem('inova.apres.' + api().state().TID, JSON.stringify(v)) } catch (e) { } };
function view() {
  const A = api(); css();
  if (AP.tid !== A.state().TID) { AP.tid = A.state().TID; AP.mods = null; AP.removed = new Set(); AP.titles = {}; AP.order = null; AP.unit = ''; AP.cache = null }
  const el = eligible(); const sel = new Set(selMods()); const d = visibleDeck(); const all = build(); const rem = all.filter(s => AP.removed.has(s.id));
  const units = A.rows('units'); const y0 = new Date().getFullYear(); const saved = store();
  const groups = {}; el.forEach(m => { const ch = m === 'org' ? 'abertura' : MODCH[m] || 'conformidade'; (groups[ch] = groups[ch] || []).push(m) });
  const gl = { abertura: 'Abertura', ...Object.fromEntries(Object.entries(CHAP).map(([k, v]) => [k, v[0]])) };
  return `<div class="hd"><div><h1>Apresentação</h1><p>Escolha o público e os módulos. A plataforma monta a história com os dados do cliente e escreve as manchetes.</p></div>
  <div class="row"><button class="btn pri" data-ap="present">▶ Apresentar</button><button class="btn" data-ap="pdf">Exportar PDF</button></div></div>
  <div class="ap-ui">
  <aside class="card ap-cfg">
    <h3>1. Público</h3><div class="ap-aud">${Object.entries(AUD).map(([k, v]) => `<button class="btn sm ${AP.aud === k ? 'pri' : ''}" data-ap="aud" data-v="${k}">${E(v.l)}</button>`).join('')}</div>
    <h3>Fundo dos slides</h3><div class="ap-aud"><button class="btn sm ${light() ? '' : 'pri'}" data-ap="bg" data-v="escuro">Escuro</button><button class="btn sm ${light() ? 'pri' : ''}" data-ap="bg" data-v="claro">Branco</button></div>
    <h3>2. Recorte</h3><div class="row"><select id="ap-unit" aria-label="Unidade"><option value="">Todas as unidades</option>${units.map(u => `<option value="${E(u.id)}" ${u.id === AP.unit ? 'selected' : ''}>${E(u.name)}</option>`).join('')}</select>
    <select id="ap-year" aria-label="Ano">${[0, 1, 2, 3].map(i => y0 - i).map(y => `<option ${y === AP.year ? 'selected' : ''}>${y}</option>`).join('')}</select></div>
    <h3>3. Módulos <span class="mut" style="font-weight:400">${sel.size} de ${el.length}</span></h3>
    <div class="row" style="margin-bottom:8px"><button class="btn sm" data-ap="all">Todos</button><button class="btn sm" data-ap="none">Nenhum</button></div>
    ${Object.entries(groups).map(([g, ms]) => `<div class="ap-grp"><b>${E(gl[g] || g)}</b>${ms.map(m => `<label><input type="checkbox" data-ap="mod" data-m="${m}" ${sel.has(m) ? 'checked' : ''}> ${E(A.MOD[m].l)}</label>`).join('')}</div>`).join('')}
    <h3>Salvar</h3><div class="row"><input id="ap-name" placeholder="Nome da apresentação" value="${E(AP.name)}" style="flex:1;min-width:0"><button class="btn sm" data-ap="save">Salvar</button></div>
    <p class="mut" style="font-size:12px;margin:6px 0 0">Fica salva neste navegador. Os números são recalculados ao abrir.</p>
    ${saved.length ? `<div class="ap-saved">${saved.map((x, i) => `<div><a href="#apresentacao" data-ap="load" data-i="${i}">${E(x.name)}</a><span class="mut">${E(A.fD(x.at))}</span><button class="btn sm" data-ap="del" data-i="${i}" aria-label="Excluir">✕</button></div>`).join('')}</div>` : ''}
  </aside>
  <section class="ap-prev">
    <p class="mut" style="margin:0 0 10px">${d.length} slides · ${E(AUD[AP.aud].l)}${AP.unit ? ' · ' + E(A.get('units', AP.unit)?.name || '') : ''} · ${AP.year}. Clique na manchete para editar.</p>
    <div class="ap-grid">${d.map((s, i) => `<figure class="ap-th"><button class="ap-mini" data-ap="go" data-i="${i}" aria-label="Apresentar a partir do slide ${i + 1}"><div class="ap-scale">${slideHtml(s, i, d.length)}</div></button>
      <figcaption><span class="n">${i + 1}</span><input id="ap-t-${E(s.id)}" data-apt="${E(s.id)}" value="${E(s.title)}" aria-label="Manchete do slide ${i + 1}"><button class="btn sm" data-ap="up" data-id="${E(s.id)}" ${i ? '' : 'disabled'} aria-label="Subir">↑</button><button class="btn sm" data-ap="down" data-id="${E(s.id)}" ${i < d.length - 1 ? '' : 'disabled'} aria-label="Descer">↓</button><button class="btn sm" data-ap="rm" data-id="${E(s.id)}" aria-label="Retirar slide">✕</button></figcaption></figure>`).join('')}</div>
    ${rem.length ? `<p class="mut" style="margin-top:14px">Retirados: ${rem.map(s => `<button class="btn sm" data-ap="back" data-id="${E(s.id)}">↺ ${E((AP.titles[s.id] || s).title.slice(0, 40))}</button>`).join(' ')}</p>` : ''}
    ${Object.keys(AP.titles).length || AP.order ? '<p><button class="btn sm" data-ap="reset">Desfazer edições</button></p>' : ''}
  </section></div>`;
}

/* ---------- modo apresentação ---------- */
function present(i = 0) {
  css(); const d = visibleDeck(); if (!d.length) return; AP.cur = Math.max(0, Math.min(i, d.length - 1));
  let o = document.getElementById('ap-show'); if (!o) { o = document.createElement('div'); o.id = 'ap-show'; o.tabIndex = -1; document.body.appendChild(o) }
  o.classList.toggle('light', light());
  const draw = () => { const s = Math.min(innerWidth / 1600, innerHeight / 900); o.innerHTML = `<div class="ap-stage" style="transform:translate(-50%,-50%) scale(${s})">${slideHtml(d[AP.cur], AP.cur, d.length)}</div><div class="ap-nav"><button data-apn="prev" aria-label="Anterior">‹</button><span>${AP.cur + 1} / ${d.length}</span><button data-apn="next" aria-label="Próximo">›</button><button data-apn="close" aria-label="Sair">✕</button></div>` };
  AP.draw = draw; AP.n = d.length; draw(); o.focus();
  try { o.requestFullscreen && o.requestFullscreen().catch(() => { }) } catch (e) { }
}
function closeShow() { const o = document.getElementById('ap-show'); if (o) o.remove(); AP.draw = null; try { document.fullscreenElement && document.exitFullscreen() } catch (e) { } }
function step(k) { if (!AP.draw) return; AP.cur = Math.max(0, Math.min(AP.n - 1, AP.cur + k)); AP.draw() }
addEventListener('keydown', ev => { if (!AP.draw) return; if (['ArrowRight', 'PageDown', ' ', 'Enter'].includes(ev.key)) { ev.preventDefault(); step(1) } else if (['ArrowLeft', 'PageUp', 'Backspace'].includes(ev.key)) { ev.preventDefault(); step(-1) } else if (ev.key === 'Escape') closeShow(); else if (ev.key === 'Home') { AP.cur = 0; AP.draw() } else if (ev.key === 'End') { AP.cur = AP.n - 1; AP.draw() } });
addEventListener('resize', () => AP.draw && AP.draw());
document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement && AP.draw && AP.fsWas) closeShow(); AP.fsWas = !!document.fullscreenElement });

/* ---------- PDF (impressão 16:9, uma página por slide) ---------- */
function pdf() {
  css(); const d = visibleDeck(); const box = document.createElement('div'); box.id = 'ap-print';
  box.innerHTML = d.map((s, i) => `<div class="ap-page">${slideHtml(s, i, d.length)}</div>`).join('');
  document.body.appendChild(box); const pg = document.createElement('style'); pg.id = 'ap-page'; pg.textContent = '@page{size:1600px 900px;margin:0}'; document.head.appendChild(pg);
  document.documentElement.classList.add('ap-printing'); document.documentElement.classList.toggle('ap-print-light', light());
  const t0 = document.title; document.title = 'Apresentação · ' + ctx().tname + ' · ' + AP.year;
  const done = () => { document.documentElement.classList.remove('ap-printing', 'ap-print-light'); box.remove(); pg.remove(); document.title = t0; removeEventListener('afterprint', done) };
  addEventListener('afterprint', done);
  const imgs = [...box.querySelectorAll('img')]; Promise.all(imgs.map(im => im.complete ? 0 : new Promise(r => { im.onload = im.onerror = r }))).then(() => setTimeout(() => window.print(), 150));
}

/* ---------- eventos ---------- */
function moveId(id, k) { const d = visibleDeck().map(s => s.id); const i = d.indexOf(id), j = i + k; if (i < 0 || j < 0 || j >= d.length) return; [d[i], d[j]] = [d[j], d[i]]; AP.order = d }
document.addEventListener('click', ev => {
  const n = ev.target.closest('[data-apn]'); if (n) { const a = n.dataset.apn; if (a === 'prev') step(-1); else if (a === 'next') step(1); else closeShow(); return }
  if (ev.target.closest('#ap-show')) { step(1); return }
  const b = ev.target.closest('[data-ap]'); if (!b || b.tagName === 'INPUT') return; const a = b.dataset.ap, A = api(); ev.preventDefault();
  if (a === 'aud') { AP.aud = b.dataset.v; AP.mods = null }
  else if (a === 'bg') { AP.bg = b.dataset.v; try { localStorage.setItem('inova.apres.bg', AP.bg) } catch (e) { } }
  else if (a === 'all') AP.mods = new Set(eligible());
  else if (a === 'none') AP.mods = new Set();
  else if (a === 'present') return present(0);
  else if (a === 'go') return present(+b.dataset.i);
  else if (a === 'pdf') return pdf();
  else if (a === 'up' || a === 'down') moveId(b.dataset.id, a === 'up' ? -1 : 1);
  else if (a === 'rm') AP.removed.add(b.dataset.id);
  else if (a === 'back') AP.removed.delete(b.dataset.id);
  else if (a === 'reset') { AP.titles = {}; AP.order = null; AP.removed = new Set() }
  else if (a === 'save') { const nm = (document.getElementById('ap-name')?.value || '').trim() || `${AUD[AP.aud].l} ${AP.year}`; AP.name = nm; const v = store().filter(x => x.name !== nm); v.unshift({ name: nm, at: A.today(), cfg: { bg: AP.bg, aud: AP.aud, unit: AP.unit, year: AP.year, mods: AP.mods ? [...AP.mods] : null, removed: [...AP.removed], titles: AP.titles, order: AP.order } }); storeSet(v.slice(0, 30)); A.toast('Apresentação salva neste navegador.') }
  else if (a === 'load') { const x = store()[+b.dataset.i]; if (!x) return; const c = x.cfg; Object.assign(AP, { bg: c.bg || AP.bg, aud: c.aud || 'diretoria', unit: c.unit || '', year: +c.year || AP.year, mods: c.mods ? new Set(c.mods) : null, removed: new Set(c.removed || []), titles: c.titles || {}, order: c.order || null, name: x.name }) }
  else if (a === 'del') { const v = store(); v.splice(+b.dataset.i, 1); storeSet(v) }
  else return;
  A.render();
});
document.addEventListener('change', ev => {
  const t = ev.target; const A = api(); if (!A) return;
  if (t.id === 'ap-unit') { AP.unit = t.value; A.render() }
  else if (t.id === 'ap-year') { AP.year = +t.value; A.render() }
  else if (t.dataset && t.dataset.ap === 'mod') { const s = new Set(selMods()); if (t.checked) s.add(t.dataset.m); else s.delete(t.dataset.m); AP.mods = s; A.render() }
  else if (t.dataset && t.dataset.apt) { const id = t.dataset.apt; const orig = build().find(s => s.id === id); const v = t.value.trim(); if (!orig) return; if (!v || v === orig.title) delete AP.titles[id]; else AP.titles[id] = { ...(AP.titles[id] || {}), title: v }; A.render() }
  else if (t.id === 'ap-name') AP.name = t.value;
});
document.addEventListener('keydown', ev => { if (ev.key === 'Enter' && ev.target.dataset && ev.target.dataset.apt) ev.target.blur() });

/* ---------- estilos (escopo ap-) ---------- */
function css() {
  if (document.getElementById('ap-css')) return;
  const f = document.createElement('link'); f.rel = 'stylesheet'; f.href = 'https://fonts.googleapis.com/css2?family=Poppins:wght@400;500;600;700;800&display=swap'; document.head.appendChild(f);
  const s = document.createElement('style'); s.id = 'ap-css'; s.textContent = `
.ap-ui{display:grid;grid-template-columns:300px 1fr;gap:18px;align-items:start}
@media(max-width:900px){.ap-ui{grid-template-columns:1fr}}
.ap-cfg h3{font-size:14px;margin:14px 0 8px}.ap-cfg h3:first-child{margin-top:0}
.ap-aud{display:flex;flex-wrap:wrap;gap:6px}.ap-cfg select{max-width:100%}
.ap-grp{margin:0 0 8px}.ap-grp b{display:block;font-size:12px;text-transform:uppercase;letter-spacing:.06em;opacity:.7;margin:8px 0 4px}
.ap-grp label{display:flex!important;gap:8px;align-items:center;justify-content:flex-start!important;font-size:14px;padding:2px 0;cursor:pointer;margin:0;text-align:left}.ap-grp input[type=checkbox]{width:16px!important;height:16px!important;min-width:0;margin:0;padding:0;flex:none;accent-color:#2bb3a6}
.ap-saved{margin-top:10px;display:flex;flex-direction:column;gap:6px}.ap-saved div{display:flex;gap:8px;align-items:center;font-size:14px}.ap-saved a{flex:1}
.ap-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(300px,1fr));gap:16px}
.ap-th{margin:0}.ap-mini{display:block;width:100%;aspect-ratio:16/9;position:relative;overflow:hidden;border-radius:10px;border:1px solid rgba(127,127,127,.3);padding:0;cursor:pointer;background:transparent;container-type:inline-size}
.ap-scale{position:absolute;left:0;top:0;width:1600px;height:900px;transform-origin:0 0;transform:scale(calc(100cqw / 1600px))}
@supports not (transform:scale(calc(100cqw / 1600px))){.ap-scale{transform:scale(.19)}}
.ap-th figcaption{display:flex;gap:4px;align-items:center;margin-top:6px}.ap-th figcaption .n{font-size:12px;opacity:.6;width:20px}.ap-th figcaption input{flex:1;min-width:0;font-size:13px;padding:4px 6px}
#ap-show{position:fixed;inset:0;background:#050c11;z-index:9999;outline:none;cursor:pointer}
#ap-show .ap-stage{position:absolute;left:50%;top:50%;width:1600px;height:900px;transform-origin:50% 50%}
.ap-nav{position:absolute;right:18px;bottom:14px;display:flex;gap:8px;align-items:center;color:#a9bec5;font:14px Poppins,system-ui,sans-serif;opacity:.35;transition:opacity .2s}.ap-nav:hover{opacity:1}
.ap-nav button{background:#132532;color:#eaf2f4;border:1px solid #24404f;border-radius:8px;width:36px;height:36px;font-size:18px;cursor:pointer}
#ap-print{display:none}
@media print{html.ap-printing body>*:not(#ap-print){display:none!important}html.ap-printing #ap-print{display:block}html.ap-printing,html.ap-printing body{background:#0b1720!important;margin:0!important;padding:0!important}
#ap-print .ap-page{width:1600px;height:900px;overflow:hidden;page-break-after:always;break-after:page}#ap-print .ap-page:last-child{page-break-after:auto;break-after:auto}
#ap-print *{-webkit-print-color-adjust:exact;print-color-adjust:exact}}
.ap-s{position:relative;width:1600px;height:900px;box-sizing:border-box;padding:84px 104px 110px;overflow:hidden;text-align:left;color:#eaf2f4;font-family:Poppins,"Segoe UI",system-ui,-apple-system,Roboto,Arial,sans-serif;
  background:radial-gradient(1200px 700px at 100% 0%,rgba(43,179,166,.16),transparent 60%),radial-gradient(900px 600px at 0% 100%,rgba(244,169,35,.07),transparent 60%),#0b1720;-webkit-font-smoothing:antialiased}
.ap-s *{box-sizing:border-box}
.ap-kick{font-size:18px;letter-spacing:.2em;text-transform:uppercase;font-weight:700;color:#2bb3a6;display:flex;align-items:center;gap:14px;margin-bottom:22px}
.ap-kick:before{content:"";width:34px;height:3px;background:#f4a923;border-radius:2px}
.ap-s h1{font-size:96px;line-height:1;letter-spacing:-.03em;font-weight:800;margin:0 0 26px;max-width:1300px}
.ap-s h2{font-size:58px;line-height:1.08;letter-spacing:-.02em;font-weight:800;margin:0 0 18px;max-width:1380px}
.ap-sub{font-size:26px;line-height:1.4;color:#a9bec5;margin:0 0 34px;max-width:1300px}
.ap-std{display:flex;flex-direction:column}.ap-body{position:relative;flex:1;min-height:0;display:flex;flex-direction:column;justify-content:center}
.ap-s footer{position:absolute;left:104px;right:104px;bottom:40px;display:flex;align-items:center;gap:22px;font-size:17px;color:#6f8a94}
.ap-s footer img{height:34px}.ap-s footer .pg{margin-left:auto}
.ap-cover{display:flex;flex-direction:column;justify-content:center}.ap-cover .lg{position:absolute;top:70px;left:104px;height:84px}
.ap-cover h1{font-size:110px}.ap-date{position:absolute;left:104px;bottom:60px;font-size:18px;color:#6f8a94;margin:0}
.ap-divider{display:flex;flex-direction:column;justify-content:center;background:radial-gradient(1000px 800px at 85% 50%,rgba(43,179,166,.22),transparent 65%),#0b1720}
.ap-closing{display:flex;flex-direction:column;justify-content:center;align-items:center;text-align:center}.ap-closing .lg{height:150px;margin-bottom:56px}.ap-closing h1{font-size:92px}.ap-closing .ap-sub{margin:0}
.ap-kpis{display:grid;gap:24px;grid-template-columns:repeat(4,1fr)}.ap-kpis.n3{grid-template-columns:repeat(3,1fr)}.ap-kpis.n2{grid-template-columns:repeat(2,1fr)}.ap-kpis.n1{grid-template-columns:1fr}
.ap-split .ap-kpis{grid-template-columns:1fr;gap:16px}
.ap-kpi{background:#132532;border:1px solid #24404f;border-radius:20px;padding:30px 30px 26px;display:flex;flex-direction:column;gap:8px;min-height:220px;justify-content:flex-end}
.ap-split .ap-kpi{min-height:0;padding:18px 26px;flex-direction:row;align-items:baseline;gap:18px;justify-content:flex-start}.ap-split .ap-kpi b{font-size:52px;min-width:150px}
.ap-kpi b{font-size:76px;line-height:1;font-weight:800;color:#2bb3a6;letter-spacing:-.02em;word-break:break-word}
.ap-kpi.warn b{color:#f4a923}.ap-kpi.bad b{color:#e2645a}
.ap-kpi span{font-size:22px;color:#eaf2f4;font-weight:600}.ap-kpi small{font-size:17px;color:#a9bec5}
.ap-split{display:grid;grid-template-columns:1.25fr 1fr;gap:56px;align-items:start}
.ap-bars{display:flex;flex-direction:column;gap:16px}
.ap-bar{display:grid;grid-template-columns:340px 1fr 110px;gap:20px;align-items:center;font-size:21px}
.ap-split .ap-bar{grid-template-columns:230px 1fr 80px}
.ap-bar .l{white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:#eaf2f4}.ap-bar .v{text-align:right;font-weight:700}
.ap-bar .tr{height:26px;background:#132532;border-radius:13px;overflow:hidden}.ap-bar .tr i{display:block;height:100%;background:#2bb3a6;border-radius:13px}
.ap-bar.warn .tr i{background:#f4a923}.ap-bar.bad .tr i{background:#e2645a}
.ap-cols{display:grid;grid-template-columns:repeat(12,1fr);gap:18px;flex:1;min-height:0;align-items:end}
.ap-cols .c{display:flex;flex-direction:column;align-items:center;height:100%;justify-content:flex-end;gap:8px}.ap-cols b{font-size:20px}
.ap-cols .st{width:100%;display:flex;flex-direction:column;border-radius:8px 8px 0 0;overflow:hidden;min-height:2px}.ap-cols i{display:block;width:100%}
.ap-cols i.a,.ap-leg i.a{background:#e2645a}.ap-cols i.o,.ap-leg i.o{background:#2bb3a6}.ap-cols em{font-style:normal;color:#a9bec5;font-size:18px}
.ap-leg{display:flex;gap:30px;margin-top:18px;font-size:18px;color:#a9bec5}.ap-leg i{display:inline-block;width:16px;height:16px;border-radius:4px;margin-right:8px;vertical-align:-2px}
.ap-mx{display:grid;grid-template-columns:50px repeat(5,1fr);gap:8px;max-width:640px}.ap-mx .ax{display:flex;align-items:center;justify-content:center;color:#a9bec5;font-size:18px}
.ap-mx .cell{height:68px;border-radius:10px;display:flex;align-items:center;justify-content:center;font-size:30px;font-weight:800;color:#0b1720}
.ap-mx .l1{background:#2bb3a6}.ap-mx .l2{background:#c9d36a}.ap-mx .l3{background:#f4a923}.ap-mx .l4{background:#e2645a}
.ap-t{width:100%;border-collapse:collapse;font-size:22px}.ap-t th{text-align:left;color:#a9bec5;font-weight:600;font-size:17px;text-transform:uppercase;letter-spacing:.08em;padding:0 16px 14px}
.ap-t td{padding:16px;border-top:1px solid #24404f}.ap-pill{display:inline-block;padding:4px 14px;border-radius:99px;font-weight:700;font-size:18px}.ap-pill.bad{background:rgba(226,100,90,.18);color:#ff8b80}.ap-pill.warn{background:rgba(244,169,35,.16);color:#f4a923}
.ap-sum{display:grid;grid-template-columns:repeat(3,1fr);gap:26px;margin-top:20px}
.ap-sc{background:#132532;border:1px solid #24404f;border-radius:20px;padding:34px;min-height:330px;display:flex;flex-direction:column;gap:18px;border-top:6px solid #2bb3a6}
.ap-sc.warn{border-top-color:#f4a923}.ap-sc em{font-style:normal;font-size:17px;letter-spacing:.16em;text-transform:uppercase;color:#2bb3a6;font-weight:700}.ap-sc.warn em{color:#f4a923}
.ap-sc b{font-size:40px;line-height:1.15;font-weight:700}.ap-sc span{margin-top:auto;color:#a9bec5;font-size:19px}
.ap-steps{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:1fr 1fr;gap:18px 40px}
.ap-steps li{display:flex;gap:24px;align-items:center;background:#132532;border:1px solid #24404f;border-radius:16px;padding:20px 26px;border-left:6px solid #f4a923}
.ap-steps li.bad{border-left-color:#e2645a}.ap-steps b{font-size:46px;font-weight:800;min-width:110px;color:#f4a923}.ap-steps li.bad b{color:#e2645a}.ap-steps span{font-size:22px;line-height:1.3}
/* fundo branco */
#ap-show.light{background:#e9eef0}
@media print{html.ap-printing.ap-print-light,html.ap-printing.ap-print-light body{background:#fff!important}}
.ap-s.ap-light{color:#0b1720;background:radial-gradient(1200px 700px at 100% 0%,rgba(43,179,166,.10),transparent 60%),radial-gradient(900px 600px at 0% 100%,rgba(244,169,35,.06),transparent 60%),#fff}
.ap-light .ap-kick{color:#1a8a80}.ap-light .ap-sub{color:#4a6470}.ap-light footer{color:#6f8a94}.ap-light .ap-date{color:#6f8a94}
.ap-light.ap-divider{background:radial-gradient(1000px 800px at 85% 50%,rgba(43,179,166,.16),transparent 65%),#fff}
.ap-light .ap-kpi,.ap-light .ap-sc,.ap-light .ap-steps li{background:#f3f7f8;border-color:#dbe5e8}
.ap-light .ap-kpi b{color:#1a8a80}.ap-light .ap-kpi.warn b,.ap-light .ap-steps b{color:#c9820a}.ap-light .ap-kpi.bad b,.ap-light .ap-steps li.bad b{color:#c8473d}
.ap-light .ap-kpi span,.ap-light .ap-bar .l{color:#0b1720}.ap-light .ap-kpi small,.ap-light .ap-sc span,.ap-light .ap-cols em,.ap-light .ap-leg,.ap-light .ap-mx .ax,.ap-light .ap-t th{color:#4a6470}
.ap-light .ap-sc em{color:#1a8a80}.ap-light .ap-sc.warn em{color:#c9820a}
.ap-light .ap-bar .tr{background:#e3ebee}.ap-light .ap-t td{border-top-color:#dbe5e8}
.ap-light .ap-pill.bad{background:rgba(200,71,61,.12);color:#c8473d}.ap-light .ap-pill.warn{background:rgba(244,169,35,.18);color:#a86b00}
`; document.head.appendChild(s);
}

try { const b = localStorage.getItem('inova.apres.bg'); if (b === 'claro' || b === 'escuro') AP.bg = b } catch (e) { }
window.__apres = { view, present, pdf, state: AP };
})();
