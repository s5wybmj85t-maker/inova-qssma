// Edge Function "enviar-emails" (Supabase) · iNOVA QSSMA
// Lê a fila public.email_outbox e envia os e-mails aos participantes pelo SMTP do Google Workspace.
// Publicar no Supabase com o nome "enviar-emails" e verify_jwt desligado (a chamada é protegida pelo cabeçalho x-inova-cron).
// Segredos da função (Supabase > Edge Functions > Secrets):
//   SMTP_PASS   = senha de app do Google da conta suporte@ (o David cria e cola; nunca vai para o GitHub)
//   SMTP_USER   = opcional (padrão suporte@inovaqssma.com.br)
//   MAIL_FROM   = opcional (padrão "iNOVA QSSMA <suporte@inovaqssma.com.br>")
// A chamada só é aceita com o cabeçalho x-inova-cron igual ao segredo "inova_mail_cron" do Vault (conferido por public.email_cron_ok).
// SUPABASE_URL e SUPABASE_SERVICE_ROLE_KEY já existem em toda Edge Function.

import { createClient } from 'npm:@supabase/supabase-js@2';
import nodemailer from 'npm:nodemailer@6.9.16';

const APP = 'https://inovaqssma.com.br/app';
const LOGO = 'https://inovaqssma.com.br/logo-dark.png';

const NOMES: Record<string, string> = {
  permits: 'Permissão de trabalho', inspections: 'Inspeção', dds: 'DDS', actions: 'Plano de ação',
  deviations: 'Desvio', investigations: 'Investigação', cmeetings: 'Reunião da comissão',
};

type Row = { id: string; entity: string; event: string; roles: string | null; to_email: string; to_name: string | null; info: Record<string, string>; attempts: number };

const esc = (s: unknown) => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]!));
const dt = (v?: string) => {
  if (!v) return '';
  // data/hora digitada no app vem sem fuso (horário local da unidade): mostra como está
  const m = /^(\d{4})-(\d{2})-(\d{2})(?:[T ](\d{2}):(\d{2}))?(?::\d{2}(?:\.\d+)?)?$/.exec(v);
  if (m) return `${m[3]}/${m[2]}/${m[1]}` + (m[4] ? ` ${m[4]}:${m[5]}` : '');
  const d = new Date(v.length <= 10 ? v + 'T12:00:00' : v);
  if (isNaN(+d)) return v;
  const o: Intl.DateTimeFormatOptions = { timeZone: 'America/Sao_Paulo', day: '2-digit', month: '2-digit', year: 'numeric' };
  if (v.length > 10) { o.hour = '2-digit'; o.minute = '2-digit'; }
  return d.toLocaleString('pt-BR', o);
};

function nomeTipo(r: Row) {
  if (r.entity === 'permits') {
    const k = r.info.kind || '';
    if (k.startsWith('APR')) return 'APR';
    const sigla = k.split(' · ')[0];
    return sigla && sigla.length <= 4 ? sigla : 'Permissão de trabalho';
  }
  return NOMES[r.entity] || 'Registro';
}

function montar(r: Row) {
  const i = r.info || {};
  const tipo = nomeTipo(r);
  const titulo = i.title || tipo;
  let assunto: string, frase: string;
  const demo = !!i.demo;
  if (r.event === 'inclusao') {
    if (r.entity === 'cmeetings') {
      assunto = `Convocação: reunião da ${titulo}${i.date ? ' em ' + dt(i.date) : ''}`;
      frase = `Você foi convocado(a) para a reunião da <b>${esc(titulo)}</b>.`;
    } else {
      assunto = `Você foi incluído(a) em ${tipo}: ${titulo}`;
      frase = `Você foi incluído(a) em <b>${esc(tipo)}</b>${r.roles ? ` como <b>${esc(r.roles)}</b>` : ''}.`;
    }
  } else {
    assunto = `${tipo} ${i.status ? i.status.toLowerCase() : 'atualizada'}: ${titulo}`;
    frase = `A situação de <b>${esc(tipo)}</b> em que você participa mudou para <b>${esc(i.status || '')}</b>.`;
    if (i.status === 'Aguardando liberação') frase = `Há uma <b>${esc(tipo)}</b> aguardando a sua liberação.`;
  }
  if (demo) {
    assunto = '[Demonstração] ' + assunto;
    frase = `Ambiente de demonstração: este aviso iria para os participantes listados abaixo e foi redirecionado ao suporte.<br>${frase}`;
  }
  const linhas: [string, string | undefined][] = [
    ['Registro', titulo], ['Tipo', i.kind], ['Empresa', i.tenant], ['Unidade', i.unit],
    ['Local', i.place], [r.entity === 'permits' ? 'Início' : 'Data', dt(i.date) + (i.time ? ' ' + i.time : '')],
    ['Término', dt(i.to)], ['Prazo', dt(i.due)], ['Prioridade', i.priority], ['Situação', i.status],
    ['Seu papel', r.roles || undefined], ['Pauta', i.agenda], ['Registrado por', i.by],
    ['Destinatários (demonstração)', i.demo],
  ];
  const tabela = linhas.filter(([, v]) => v && String(v).trim())
    .map(([k, v]) => `<tr><td style="padding:6px 12px 6px 0;color:#5b6b72;white-space:nowrap;vertical-align:top">${esc(k)}</td><td style="padding:6px 0;color:#0b1720">${esc(v)}</td></tr>`).join('');
  const ola = r.to_name ? `Olá, ${esc(r.to_name.split(' ')[0])}.` : 'Olá.';
  const html = `<!doctype html><html lang="pt-BR"><body style="margin:0;background:#eef3f4;font-family:Poppins,Arial,Helvetica,sans-serif">
<table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#eef3f4;padding:24px 0"><tr><td align="center">
<table role="presentation" width="560" cellpadding="0" cellspacing="0" style="max-width:560px;width:100%;background:#ffffff;border-radius:12px;overflow:hidden">
<tr><td style="background:#0b1720;padding:20px 24px"><img src="${LOGO}" alt="iNOVA QSSMA" height="44" style="display:block;height:44px"></td></tr>
<tr><td style="padding:24px">
<p style="margin:0 0 12px;font-size:16px;color:#0b1720">${ola}</p>
<p style="margin:0 0 18px;font-size:15px;line-height:1.5;color:#0b1720">${frase}</p>
<table role="presentation" cellpadding="0" cellspacing="0" style="font-size:14px;border-top:1px solid #e3eaec;width:100%">${tabela}</table>
<p style="margin:24px 0 8px"><a href="${APP}" style="background:#2bb3a6;color:#ffffff;text-decoration:none;padding:12px 20px;border-radius:8px;font-weight:600;display:inline-block">Abrir na plataforma</a></p>
</td></tr>
<tr><td style="background:#f6f9fa;padding:16px 24px;font-size:12px;line-height:1.5;color:#5b6b72">
Mensagem automática da plataforma iNOVA QSSMA${i.tenant ? ', enviada em nome de ' + esc(i.tenant) : ''}. Você recebe este aviso porque participa deste registro. Dúvidas: fale com a equipe de SST da sua empresa.<br><b style="color:#2bb3a6">Segurança que se prova.</b>
</td></tr></table></td></tr></table></body></html>`;
  const texto = [ola.replace(/<[^>]+>/g, ''), frase.replace(/<br>/g, '\n').replace(/<[^>]+>/g, ''), '',
    ...linhas.filter(([, v]) => v && String(v).trim()).map(([k, v]) => `${k}: ${v}`), '', `Abrir na plataforma: ${APP}`, '', 'iNOVA QSSMA · Segurança que se prova.'].join('\n');
  return { assunto, html, texto };
}

Deno.serve(async (req) => {
  const sb = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const chave = req.headers.get('x-inova-cron') || '';
  const { data: okChave } = await sb.rpc('email_cron_ok', { k: chave });
  if (!chave || okChave !== true) return new Response('forbidden', { status: 403 });
  const user = Deno.env.get('SMTP_USER') || 'suporte@inovaqssma.com.br', pass = Deno.env.get('SMTP_PASS');
  if (!pass) return new Response('SMTP não configurado', { status: 503 });
  const { data, error } = await sb.rpc('email_claim', { n: 40 });
  if (error) return new Response(error.message, { status: 500 });
  const rows = (data || []) as Row[];
  if (!rows.length) return Response.json({ enviados: 0 });

  const smtp = nodemailer.createTransport({ host: 'smtp.gmail.com', port: 465, secure: true, auth: { user, pass } });
  const from = Deno.env.get('MAIL_FROM') || `iNOVA QSSMA <${user}>`;
  let ok = 0, falha = 0;
  for (const r of rows) {
    try {
      const m = montar(r);
      await smtp.sendMail({ from, to: r.to_name ? { name: r.to_name, address: r.to_email } : r.to_email, replyTo: user, subject: m.assunto, html: m.html, text: m.texto });
      await sb.from('email_outbox').update({ status: 'Enviado', sent_at: new Date().toISOString(), last_error: null }).eq('id', r.id);
      ok++;
    } catch (e) {
      falha++;
      await sb.from('email_outbox').update({ status: r.attempts >= 5 ? 'Falhou' : 'Pendente', last_error: String((e as Error)?.message || e).slice(0, 500) }).eq('id', r.id);
    }
  }
  smtp.close();
  return Response.json({ enviados: ok, falhas: falha });
});
