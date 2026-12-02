# iNOVA QSSMA + SST

Plataforma de gestão QSSMA e SST (atividades críticas, permissões de trabalho, riscos, saúde ocupacional, conformidade).

## Estrutura
- `public/` – aplicativo web (PWA instalável no celular), publicado na Vercel
- `public/js/supabase-adapter.js` – login e acesso aos dados no Supabase
- `public/js/config.js` – endereço do projeto Supabase e chave publicável
- `supabase/migrations/` – banco: tabelas, regras de acesso (RLS), catálogo de perfis e módulos, armazenamento

## Publicar
1. Suba esta pasta para um repositório no GitHub.
2. Na Vercel: Add New → Project → importe o repositório (sem framework; diretório de saída `public`, já definido em `vercel.json`).
3. No Supabase: Authentication → URL Configuration → Site URL = endereço da Vercel; adicione o mesmo em Redirect URLs.
4. O primeiro e-mail que criar acesso vira administrador da plataforma.

## Segurança
- Cada cliente só enxerga os próprios dados; restrição por unidade quando definida.
- Valores comerciais só para a plataforma; dados clínicos só para médico e enfermeiro.
- Toda inclusão, alteração e exclusão exige assinatura recente; assinaturas e auditoria são imutáveis.
