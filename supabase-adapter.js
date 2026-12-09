/* iNOVA · camada de dados sobre o Supabase.
   Oferece ao app a mesma interface que ele usava (claude.use('db'|'user'|'downloads')),
   mas lendo e gravando no Supabase com login, regras de acesso no banco e tempo real. */
(() => {
  const CFG = window.INOVA_CONFIG || {};
  const sb = window.supabase.createClient(CFG.supabaseUrl, CFG.supabaseKey, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
  });
  window.__sb = sb;

  const CLIN = { exams: ['fitness', 'clinicalNotes'], appointments: ['notes'], leaves: ['cid'] };
  const META = ['id', 'createdAt', 'createdBy', 'updatedAt', 'updatedBy'];
  let user = null, isAdmin = false, myName = '';
  let readyRes; const ready = new Promise(r => (readyRes = r));

  /* ---------- utilidades ---------- */
  const nz = v => (v === '' || v === undefined ? null : v);
  const snap = rows => ({ docs: rows.map(r => ({ id: r.id, data: () => r })), empty: !rows.length, size: rows.length });
  const fail = (e, ctx) => { const err = new Error((e && e.message) || String(e)); err.code = e && e.code; err.ctx = ctx; throw err; };
  const blobToDataURL = b => new Promise((ok, no) => { const fr = new FileReader(); fr.onload = () => ok(fr.result); fr.onerror = no; fr.readAsDataURL(b); });
  const dataURLToBlob = d => { const [h, b] = d.split(','); const mime = h.match(/data:([^;]+)/)[1]; const bin = atob(b); const a = new Uint8Array(bin.length); for (let i = 0; i < bin.length; i++) a[i] = bin.charCodeAt(i); return new Blob([a], { type: mime }); };
  function parse(path) {
    const p = path.split('/');
    if (p[0] === 'tenants') return { kind: 'tenants', id: p[1] };
    if (p[0] === 'paudit') return { kind: 'noop' };
    if (p[0] === 'accessreq') return { kind: 'areq', id: p[1] };
    if (p[0] === 't') {
      const t = p[1], c = p[2], id = p[3];
      if (c === 'settings') return { kind: 'settings', t };
      if (c === 'audit') return { kind: 'audit', t, id };
      if (c === 'signatures') return { kind: 'signature', t, id };
      if (c === 'photos') return { kind: 'photo', t, id };
      if (c === 'users') return { kind: 'users', t, id };
      return { kind: 'rec', t, ent: c, id };
    }
    return { kind: 'noop' };
  }

  /* ---------- ouvintes e tempo real ---------- */
  const listeners = new Set();
  const timers = {};
  function emit(key) { clearTimeout(timers[key]); timers[key] = setTimeout(() => listeners.forEach(l => { if (l.key === key) l.run(); }), 120); }
  function listen(key, fetcher, cb, err) {
    const l = { key, run: async () => { try { cb(snap(await fetcher())); } catch (e) { err && err(e); } } };
    listeners.add(l); l.run();
    return () => listeners.delete(l);
  }
  function startRealtime() {
    sb.channel('inova')
      .on('postgres_changes', { event: '*', schema: 'public', table: 'records' }, p => {
        const r = p.new && p.new.tenant_id ? p.new : p.old; if (!r || !r.tenant_id) return;
        cacheDrop(r.tenant_id, r.entity); emit(`rec|${r.tenant_id}|${r.entity}`); emit(`audit|${r.tenant_id}`);
      })
      .on('postgres_changes', { event: '*', schema: 'public', table: 'tenants' }, () => emit('tenants'))
      .on('postgres_changes', { event: '*', schema: 'public', table: 'memberships' }, p => { const r = p.new || p.old; r && r.tenant_id && emit(`users|${r.tenant_id}`); })
      .on('postgres_changes', { event: '*', schema: 'public', table: 'tenant_settings' }, p => { const r = p.new || p.old; r && r.tenant_id && emit(`settings|${r.tenant_id}`); })
      .subscribe();
  }

  /* ---------- leitura ---------- */
  async function fetchTenants() {
    const { data, error } = await sb.from('tenants').select('*, tenant_billing(*)').order('created_at');
    if (error) fail(error, 'tenants');
    return data.map(t => {
      const b = Array.isArray(t.tenant_billing) ? t.tenant_billing[0] : t.tenant_billing;
      const o = { id: t.id, name: t.name, cnpj: t.cnpj || '', plan: t.plan, status: t.status, seats: t.seats, modules: t.modules || [], demo: t.demo };
      if (b) Object.assign(o, { seatsInitial: b.seats_initial, base: +b.base_fee, extra: +b.extra_fee, implFee: +b.impl_fee, implPaid: b.impl_paid, implStage: b.impl_stage || '', start: b.contract_start || '', renewal: b.renewal || '', billing: b.billing_status || '', endDate: b.end_date || '', retention: b.retention_until || '', notes: b.notes || '' });
      return o;
    });
  }
  const recCache = new Map(); // tenant -> Promise<Map<entity, rows[]>>
  function cacheDrop(t, ent) { const c = recCache.get(t); if (c) c.then(m => m.delete(ent)).catch(() => {}); if (CLIN[ent]) clinCache.delete(t); }
  function mapRec(r) { return { ...r.data, id: r.id, createdAt: r.created_at, createdBy: r.created_by, updatedAt: r.updated_at, updatedBy: r.updated_by }; }
  const COLS = 'id,entity,data,created_at,created_by,updated_at,updated_by';
  /* lê uma consulta inteira em páginas de 1000 (limite do servidor), com até 6 pedidos em paralelo */
  async function pages(mk, ctx) {
    const page = 1000;
    const first = await mk(COLS, { count: 'exact' }).order('id').range(0, page - 1);
    if (first.error) fail(first.error, ctx);
    let out = first.data || []; const total = first.count;
    if (total == null) {
      for (let from = page; out.length === from; from += page) { const r = await mk(COLS).order('id').range(from, from + page - 1); if (r.error) fail(r.error, ctx); out = out.concat(r.data || []); }
      return out;
    }
    const starts = []; for (let from = page; from < total; from += page) starts.push(from);
    const parts = new Array(starts.length); let k = 0;
    await Promise.all(Array.from({ length: Math.min(6, starts.length) }, async () => {
      while (k < starts.length) { const i = k++; const r = await mk(COLS).order('id').range(starts[i], starts[i] + page - 1); if (r.error) fail(r.error, ctx); parts[i] = r.data || []; }
    }));
    return out.concat(...parts);
  }
  async function loadAll(t) {
    const out = new Map();
    const data = await pages((c, o) => sb.from('records').select(c, o).eq('tenant_id', t).is('deleted_at', null), 'records');
    data.forEach(r => { if (!out.has(r.entity)) out.set(r.entity, []); out.get(r.entity).push(mapRec(r)); });
    return out;
  }
  /* dados clínicos do cliente inteiro, numa leitura só (o banco só devolve para perfis de saúde) */
  const clinCache = new Map();
  function loadClin(t) {
    if (!clinCache.has(t)) clinCache.set(t, (async () => {
      const ix = new Map(); const page = 1000;
      for (let from = 0; ; from += page) {
        const { data, error } = await sb.from('records_clinical').select('record_id,data').eq('tenant_id', t).order('record_id').range(from, from + page - 1);
        if (error || !data) break; data.forEach(c => ix.set(c.record_id, c.data)); if (data.length < page) break;
      }
      return ix;
    })());
    return clinCache.get(t);
  }
  async function fetchEntity(t, ent) {
    if (!recCache.has(t)) recCache.set(t, loadAll(t));
    const m = await recCache.get(t);
    let rows = m.get(ent);
    if (!rows) {
      const data = await pages((c, o) => sb.from('records').select(c, o).eq('tenant_id', t).eq('entity', ent).is('deleted_at', null), ent);
      rows = data.map(mapRec); m.set(ent, rows);
    }
    rows = rows.map(r => ({ ...r }));
    if (CLIN[ent] && rows.length) {
      const ix = await loadClin(t);
      if (ix.size) rows.forEach(r => Object.assign(r, ix.get(r.id) || {}));
      else if (ent === 'exams') {
        const { data: unfit } = await sb.rpc('unfit_employees', { t });
        const set = new Set(unfit || []); const latest = {};
        rows.filter(r => r.status === 'Realizado' && set.has(r.employee)).forEach(r => { if (!latest[r.employee] || (r.date || '') > (latest[r.employee].date || '')) latest[r.employee] = r; });
        Object.values(latest).forEach(r => { r.fitness = 'Inapto'; });
      }
    }
    return rows;
  }
  async function fetchUsers(t, filters = []) {
    let q = sb.from('memberships').select('*').eq('tenant_id', t);
    filters.forEach(([k, , v]) => { if (k === 'uid') q = q.eq('user_id', v); });
    const { data, error } = await q; if (error) fail(error, 'users');
    return data.map(m => ({ id: m.id, name: m.name, email: m.email, profiles: m.profiles || [], units: m.units || [], employee: m.employee_id || '', active: m.active, uid: m.user_id || '' }));
  }
  async function fetchAudit(t) {
    const { data, error } = await sb.from('audit_log').select('id,at,actor,action,entity,record_id,changed,info,signatures(signer_name,image_data,device_time,device_tz)').eq('tenant_id', t).order('at', { ascending: false }).limit(300);
    if (error) return [];
    return data.map(a => ({ id: String(a.id), at: a.at, by: a.actor, action: a.action, ent: a.entity || '', rid: a.record_id || '', title: '', info: [(a.changed || []).join(', '), a.info].filter(Boolean).join(' · '), sig: a.signatures?.image_data || '', signer: a.signatures?.signer_name || '', signedAt: a.at, signedLocal: a.signatures?.device_time || '' }));
  }
  async function fetchAreq() {
    const { data, error } = await sb.from('access_requests').select('*').order('created_at', { ascending: false }).limit(200);
    if (error) return [];
    return data.map(r => ({ id: r.id, uid: r.user_id, name: r.name, email: r.email, phone: r.phone || '', company: r.company, role: r.job || '', profile: r.profile || '', msg: r.message || '', status: r.status, at: r.created_at, tenant: r.tenant_id, granted: r.granted_profile, reason: r.reason || '', decidedAt: r.decided_at }));
  }
  async function writeAreq(id, o) {
    if (o.status === 'Pendente') { const { error } = await sb.from('access_requests').insert({ id, name: o.name, email: o.email, phone: nz(o.phone), company: o.company, job: nz(o.role), profile: nz(o.profile), message: nz(o.msg) }); if (error) fail(error, 'accessreq'); }
    else { const { error } = await sb.from('access_requests').update({ status: o.status, tenant_id: nz(o.tenant), granted_profile: nz(o.granted), reason: nz(o.reason), decided_by: user.id, decided_at: new Date().toISOString() }).eq('id', id); if (error) fail(error, 'accessreq'); }
    emit('areq');
  }
  async function fetchSettings(t) {
    const { data } = await sb.from('tenant_settings').select('*').eq('tenant_id', t).maybeSingle();
    return data ? { displayName: data.display_name || '', color: data.brand_color || '', tz: data.timezone, digest: data.daily_digest, mail: !!data.notify_email } : null;
  }

  /* ---------- escrita ---------- */
  const PR = p => ({ Essencial: { base: 490, seat: 19 }, Business: { base: 1290, seat: 29 }, Enterprise: { base: 2990, seat: 39 } })[p] || { base: 1290, seat: 29 };
  async function writeTenant(id, o) {
    const t = { id, name: o.name, cnpj: nz(o.cnpj), plan: o.plan || 'Business', status: o.status || 'Implantação', seats: +o.seats || 1, modules: o.modules || [], demo: !!o.demo };
    let { error } = await sb.from('tenants').upsert(t); if (error) fail(error, 'tenant');
    const b = { tenant_id: id, base_fee: +o.base || PR(t.plan).base, extra_fee: o.extra == null ? PR(t.plan).seat : +o.extra, impl_fee: o.implFee == null ? 2500 : +o.implFee, impl_paid: !!o.implPaid, impl_stage: nz(o.implStage), contract_start: nz(o.start), renewal: nz(o.renewal), billing_status: nz(o.billing), seats_initial: nz(o.seatsInitial), end_date: nz(o.endDate), retention_until: nz(o.retention), notes: nz(o.notes), updated_at: new Date().toISOString() };
    ({ error } = await sb.from('tenant_billing').upsert(b)); if (error) fail(error, 'billing');
    emit('tenants');
  }
  async function writeRecord(t, ent, id, o, opts = {}) {
    const data = {}; const clin = {};
    Object.keys(o).forEach(k => { if (META.includes(k)) return; if (CLIN[ent] && CLIN[ent].includes(k)) clin[k] = o[k]; else data[k] = o[k]; });
    const row = { id, tenant_id: t, entity: ent, unit_id: ent === 'units' ? id : (nz(o.unit) || null), data, last_signature_id: opts.sig || null };
    const { error } = await sb.from('records').upsert(row); if (error) fail(error, ent);
    if (Object.keys(clin).length) { await sb.from('records_clinical').upsert({ record_id: id, tenant_id: t, data: clin }); const ci = clinCache.get(t); if (ci) ci.then(ix => ix.set(id, { ...(ix.get(id) || {}), ...clin })).catch(() => {}); }
    const c = recCache.get(t);
    if (c) { const m = await c; const rows = m.get(ent) || []; const i = rows.findIndex(r => r.id === id); const full = { ...data, id, updatedAt: new Date().toISOString(), createdAt: i >= 0 ? rows[i].createdAt : new Date().toISOString(), createdBy: i >= 0 ? rows[i].createdBy : user.id, updatedBy: user.id }; if (i >= 0) rows[i] = full; else rows.push(full); m.set(ent, rows); }
    emit(`rec|${t}|${ent}`); emit(`audit|${t}`);
  }
  async function deleteRecord(t, ent, id, opts = {}) {
    const { error } = await sb.from('records').update({ deleted_at: new Date().toISOString(), last_signature_id: opts.sig || null }).eq('id', id).eq('tenant_id', t);
    if (error) fail(error, ent);
    const c = recCache.get(t); if (c) { const m = await c; m.set(ent, (m.get(ent) || []).filter(r => r.id !== id)); }
    emit(`rec|${t}|${ent}`); emit(`audit|${t}`);
  }
  async function writeUser(t, id, o) {
    const row = { id, tenant_id: t, email: (o.email || '').trim().toLowerCase(), name: o.name, profiles: o.profiles || [], units: o.units || [], employee_id: nz(o.employee), active: !!o.active };
    const { error } = await sb.from('memberships').upsert(row); if (error) fail(error, 'users');
    emit(`users|${t}`); emit(`rec|${t}|users`);
  }

  /* ---------- API no formato que o app usa ---------- */
  function query(path, filters = [], lim = null) {
    const P = parse(path);
    const fetcher = () => {
      if (P.kind === 'tenants') return fetchTenants();
      if (P.kind === 'users') return fetchUsers(P.t, filters);
      if (P.kind === 'audit') return fetchAudit(P.t);
      if (P.kind === 'areq') return fetchAreq();
      if (P.kind === 'rec') return fetchEntity(P.t, P.ent).then(r => (lim ? r.slice(0, lim) : r));
      return Promise.resolve([]);
    };
    const key = P.kind === 'areq' ? 'areq' : P.kind === 'tenants' ? 'tenants' : P.kind === 'users' ? `users|${P.t}` : P.kind === 'audit' ? `audit|${P.t}` : `rec|${P.t}|${P.ent}`;
    const q = {
      where: (k, op, v) => query(path, filters.concat([[k, op, v]]), lim),
      limit: n => query(path, filters, n),
      orderBy: () => q,
      get: async () => snap(await fetcher()),
      onSnapshot: (cb, err) => listen(key, fetcher, cb, err)
    };
    return q;
  }
  // a app pede a lista de usuários como coleção "users"; reaproveita o mesmo ouvinte
  function doc(path) {
    const P = parse(path);
    return {
      async get() {
        if (P.kind === 'signature' || P.kind === 'audit') {
          const { data } = await sb.from('signatures').select('id,action,signer_name,image_data,device_time').eq('id', P.id).maybeSingle();
          return { exists: !!data, data: () => data ? { id: data.id, action: data.action, sig: data.image_data, signer: data.signer_name, signedLocal: data.device_time } : undefined };
        }
        if (P.kind === 'settings') { const s = await fetchSettings(P.t); return { exists: !!s, data: () => s || undefined }; }
        return { exists: false, data: () => undefined };
      },
      async set(o, opts = {}) {
        if (P.kind === 'noop' || P.kind === 'audit') return;
        if (P.kind === 'tenants') return writeTenant(P.id, o);
        if (P.kind === 'areq') return writeAreq(P.id, o);
        if (P.kind === 'settings') { const { error } = await sb.from('tenant_settings').upsert({ tenant_id: P.t, display_name: nz(o.displayName), brand_color: /^#[0-9a-f]{6}$/i.test(o.color || '') ? o.color : null, timezone: o.tz || 'America/Sao_Paulo', daily_digest: !!o.digest, notify_email: !!o.mail, updated_at: new Date().toISOString() }); if (error) fail(error, 'settings'); emit(`settings|${P.t}`); return; }
        if (P.kind === 'photo') { const { error } = await sb.storage.from('photos').upload(`${P.t}/${P.id}.jpg`, dataURLToBlob(o.data), { contentType: 'image/jpeg', upsert: true }); if (error) fail(error, 'photo'); return; }
        if (P.kind === 'users') return writeUser(P.t, P.id, o);
        if (P.kind === 'rec') return writeRecord(P.t, P.ent, P.id, o, opts);
      },
      async delete(opts = {}) {
        if (P.kind === 'photo') { await sb.storage.from('photos').remove([`${P.t}/${P.id}.jpg`]); return; }
        if (P.kind === 'users') { const { error } = await sb.from('memberships').delete().eq('id', P.id); if (error) fail(error, 'users'); emit(`users|${P.t}`); return; }
        if (P.kind === 'rec') return deleteRecord(P.t, P.ent, P.id, opts);
      },
      onSnapshot(cb, err) {
        if (P.kind === 'settings') {
          const l = { key: `settings|${P.t}`, run: () => fetchSettings(P.t).then(s => cb({ data: () => s || undefined })).catch(e => err && err(e)) };
          listeners.add(l); l.run(); return () => listeners.delete(l);
        }
        return () => {};
      }
    };
  }
  // fotos: get() precisa devolver o dataURL já pronto
  const photoDoc = path => ({ ...doc(path), async get() { const P = parse(path); const { data, error } = await sb.storage.from('photos').download(`${P.t}/${P.id}.jpg`); if (error) return { exists: false, data: () => undefined }; const d = await blobToDataURL(data); return { exists: true, data: () => ({ id: P.id, data: d }) }; } });

  const DB = {
    collection: p => query(p),
    doc: p => (parse(p).kind === 'photo' ? photoDoc(p) : doc(p)),
    /* registra a assinatura no banco (uma por cliente e ação) e devolve o id */
    async sign(sg, t, ent, rid) {
      if (!sg || !t) return null;
      sg._sids = sg._sids || {};
      if (sg._sids[t]) return sg._sids[t];
      const { data, error } = await sb.from('signatures').insert({ tenant_id: t, entity: ent || null, record_id: rid || null, action: sg.what || '', signer_name: sg.name, image_data: sg.img, device_time: sg.local, device_tz: sg.tz }).select('id').single();
      if (error) fail(error, 'signature');
      sg._sids[t] = data.id; sg._sid = data.id; return data.id;
    }
  };
  const USER = {
    async me() { return { id: user.id, name: myName || user.email, canEdit: isAdmin }; },
    async id() { return user.id; },
    async profiles(ids) {
      const out = {}; ids.forEach(i => { if (i === user.id) out[i] = { name: myName || user.email }; });
      const rest = ids.filter(i => !out[i]);
      if (rest.length) { const { data } = await sb.from('memberships').select('user_id,name').in('user_id', rest); (data || []).forEach(m => { out[m.user_id] = { name: m.name }; }); }
      return out;
    },
    async search() { return []; }
  };
  const DL = {
    async save({ filename, data }) {
      const blob = data instanceof Blob ? data : new Blob([data], { type: /\.csv$/i.test(filename) ? 'text/csv;charset=utf-8' : 'application/octet-stream' });
      const a = document.createElement('a'); a.href = URL.createObjectURL(blob); a.download = filename; document.body.appendChild(a); a.click();
      setTimeout(() => { URL.revokeObjectURL(a.href); a.remove(); }, 1500);
    }
  };
  window.claude = { use: async n => { await ready; return n === 'db' ? DB : n === 'user' ? USER : n === 'downloads' ? DL : null; } };
  window.__inovaLogout = async () => { await sb.auth.signOut(); location.reload(); };

  /* ---------- login ---------- */
  const LOGO = CFG.logo || '';
  const bodyReady = () => document.body ? Promise.resolve() : new Promise(r => addEventListener('DOMContentLoaded', r, { once: true }));
  async function loginUI(msg = '', mode = 'in') {
    await bodyReady();
    let el = document.getElementById('auth');
    if (!el) { el = document.createElement('div'); el.id = 'auth'; document.body.appendChild(el); }
    el.className = 'auth';
    el.innerHTML = `<form class="authbox" id="authf" novalidate>
      ${LOGO ? `<img src="${LOGO}" alt="iNOVA QSSMA" class="authlogo">` : ''}
      <h1>${mode === 'up' ? 'Solicitar acesso' : mode === 'reset' ? 'Recuperar senha' : mode === 'new' ? 'Nova senha' : 'Entrar'}</h1>
      <p class="mut">${mode === 'up' ? 'Crie sua senha com o e-mail corporativo. O acesso aos dados só é liberado depois da aprovação do proprietário da plataforma.' : mode === 'reset' ? 'Enviaremos um link para você criar uma nova senha.' : mode === 'new' ? 'Defina a nova senha de acesso.' : 'Plataforma de gestão QSSMA.'}</p>
      ${mode === 'new' ? '' : '<label>E-mail<input type="email" id="au_email" autocomplete="email" autocapitalize="off" autocorrect="off" spellcheck="false" required></label>'}
      ${mode === 'reset' ? '' : `<label>Senha<input type="password" id="au_pass" autocomplete="${mode === 'in' ? 'current-password' : 'new-password'}" autocapitalize="off" autocorrect="off" spellcheck="false" minlength="8" required></label>
      <label style="flex-direction:row;align-items:center;gap:8px;font-weight:500;cursor:pointer"><input type="checkbox" id="au_show" style="width:auto;margin:0"> Mostrar senha</label>`}
      <div id="au_msg" class="${msg ? 'note' : ''}">${msg}</div>
      <button class="btn pri" type="submit">${mode === 'up' ? 'Continuar' : mode === 'reset' ? 'Enviar link' : mode === 'new' ? 'Salvar senha' : 'Entrar'}</button>
      <div class="row" style="justify-content:space-between">
        ${mode === 'in' ? '<a href="#" data-au="up">Solicitar acesso</a><a href="#" data-au="reset">Esqueci a senha</a>' : mode === 'new' ? '' : '<a href="#" data-au="in">Voltar para entrar</a>'}
      </div><p class="mut" style="font-size:12px;text-align:center;margin:4px 0 0">Ao entrar você concorda com os <a href="termos.html" target="_blank">Termos de Uso</a> e a <a href="privacidade.html" target="_blank">Política de Privacidade</a>.</p></form>`;
    el.querySelectorAll('[data-au]').forEach(a => a.addEventListener('click', e => { e.preventDefault(); loginUI('', a.dataset.au); }));
    el.querySelector('#au_show')?.addEventListener('change', e => { const p = el.querySelector('#au_pass'); if (p) p.type = e.target.checked ? 'text' : 'password'; });
    el.querySelector('#authf').addEventListener('submit', async e => {
      e.preventDefault(); const m = el.querySelector('#au_msg'); const show = (t, bad) => { m.className = bad ? 'err' : 'note'; m.textContent = t; };
      const bt = el.querySelector('button[type=submit]'); if (bt.disabled) return; bt.disabled = true; let hold = 0;
      try {
      const email = el.querySelector('#au_email')?.value.trim(), pass = el.querySelector('#au_pass')?.value;
      try {
        if (mode === 'in') { const { error } = await sb.auth.signInWithPassword({ email, password: pass }); if (error) return show(error.message === 'Invalid login credentials' ? 'E-mail ou senha incorretos.' : error.message, 1); }
        else if (mode === 'up') { if ((pass || '').length < 8) return show('A senha precisa ter ao menos 8 caracteres.', 1); const { data, error } = await sb.auth.signUp({ email, password: pass, options: { emailRedirectTo: location.origin } }); if (error) return show(error.message, 1); if (!data.session) return show('Enviamos um e-mail de confirmação. Abra o link e depois entre com sua senha.'); }
        else if (mode === 'reset') { if (!email) return show('Informe o e-mail.', 1); const { error } = await sb.auth.resetPasswordForEmail(email, { redirectTo: location.origin + '/app' }); if (error) return show(/rate|seconds/i.test(error.message) ? 'Aguarde um minuto antes de pedir outro link.' : error.message, 1); hold = 60000; return show('Link enviado. Abra somente o e-mail mais recente: cada novo pedido invalida o link anterior.'); }
        else if (mode === 'new') { if ((pass || '').length < 8) return show('A senha precisa ter ao menos 8 caracteres.', 1); const { error } = await sb.auth.updateUser({ password: pass }); if (error) return show(/different from the old/i.test(error.message) ? 'A nova senha precisa ser diferente da anterior.' : error.message, 1); recovering = false; history.replaceState(null, '', location.pathname); location.reload(); }
      } catch (x) { show('Sem conexão com o servidor. Tente novamente.', 1); }
      } finally { if (hold) setTimeout(() => { bt.disabled = false; }, hold); else bt.disabled = false; }
    });
    setTimeout(() => el.querySelector('input')?.focus(), 50);
  }
  async function onSignedIn(session) {
    user = session.user;
    try { const { data } = await sb.rpc('claim_platform_admin'); isAdmin = !!data; } catch { isAdmin = false; }
    const { data: m } = await sb.from('memberships').select('name').eq('user_id', user.id).limit(1);
    myName = (m && m[0] && m[0].name) || user.user_metadata?.name || user.email;
    await bodyReady(); document.getElementById('auth')?.remove();
    startRealtime();
    readyRes();
  }
  let started = false;
  const H = new URLSearchParams((location.hash || '').replace(/^#/, '') + '&' + location.search.replace(/^\?/, ''));
  let recovering = H.get('type') === 'recovery';
  const linkErr = H.get('error_code') || H.get('error');
  sb.auth.onAuthStateChange((ev, session) => {
    if (ev === 'PASSWORD_RECOVERY') { recovering = true; loginUI('', 'new'); return; }
    if (session && !started && !recovering) { started = true; onSignedIn(session); }
    if (ev === 'SIGNED_OUT') location.reload();
  });
  sb.auth.getSession().then(({ data }) => {
    if (recovering && data.session) return loginUI('', 'new');
    if (!data.session) {
      if (linkErr) { history.replaceState(null, '', location.pathname); return loginUI('Este link expirou ou já foi usado. Clique em "Esqueci a senha" e abra apenas o e-mail mais recente.'); }
      loginUI();
    }
  });
})();
