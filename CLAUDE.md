# CLAUDE.md · iNOVA QSSMA

Este arquivo junta o documento de referência (Parte 1) e o histórico de trabalho (Parte 2). Leia antes de qualquer tarefa.

# Parte 1 · Documento de referência do projeto

Atualizado em 03/12/2026. Leia este documento antes de qualquer tarefa da iNOVA QSSMA.

## 1. Quem é e como trabalhar

- **Dono:** David Wilker, Head de Inteligência da iNOVA QSSMA.
- **Idioma:** sempre responder em português.
- **Estilo:** direto, profissional, sem travessão longo (— ou –) nos materiais.
- **Regras fixas:**
  - Nunca digitar senhas, senhas de app ou códigos pelo David. Ele digita.
  - Dados clínicos (ASO, CID, notas médicas) ficam só na tabela `records_clinical`.
  - Usuários de demonstração nunca recebem acesso de administrador.
  - Termos e Privacidade continuam como "Minuta para revisão jurídica" até um advogado revisar.

## 2. Marca

- **Nome:** iNOVA QSSMA. Nunca usar "+ SST": QSSMA já inclui SST.
- **Slogan:** "Segurança que se prova."
- **Cores:**
  - fundo escuro #0b1720
  - verde-água #2bb3a6
  - âmbar #f4a923
  - texto claro #eaf2f4
  - texto secundário #a9bec5
- **Fonte dos materiais impressos:** Poppins.
- **Logo:** folha verde, seta azul, arco dourado e o nome "iNOVA QSSMA".
  - Arquivo `logo.png` (440×170, fundo transparente).
  - Versão com texto branco para fundo escuro: `logo-dark.png`.
  - Símbolo sozinho: `icon-512.png`.
- **Apresentação oficial (aprovada):** a do próprio David, publicada em inovaqssma.com.br/apresentacao. A apresentação feita no Claude Slides NÃO é a aprovada.

## 3. Empresa e contatos

- **Razão social:** 68.156.614 DAVID WILKER GOMES DA SILVA (MEI). O David quer mudar no futuro.
- **Nome fantasia:** iNOVA QSSMA
- **CNPJ:** 68.156.614/0001-09
- **Cidade:** Santo André/SP. O endereço completo não é divulgado.
- **E-mail:** suporte@inovaqssma.com.br (Google Workspace). Também é o contato do encarregado de dados (LGPD).
- **Endereço extra:** demo@inovaqssma.com.br, configurado como alias do suporte@.
- **WhatsApp:** (11) 99577-9973 (wa.me/5511995779973)
- **Site:** inovaqssma.com.br

## 4. Tabela de preços

| Plano | Base mensal | Por usuário | Módulos |
|---|---|---|---|
| Essencial | R$ 490 | R$ 19 | 6 |
| Business | R$ 1.290 | R$ 29 | 23 |
| Enterprise | R$ 2.990 | R$ 39 | 28 |

- **Mensalidade** = base + (número de usuários × valor por usuário).
- **Unidade extra:** R$ 90/mês. Uma unidade está incluída em todos os planos.
- **Módulo avulso:** R$ 190/mês (nível Business) ou R$ 390/mês (nível Enterprise).
- **Contrato anual:** 15% de desconto.
- **Implantação:** R$ 2.500, pagamento único, prazo de 10 dias úteis.
- **Cobrança:** só usuários com acesso. Colaboradores cadastrados não são cobrados.

## 5. Números usados no site e nos materiais (verificados)

- 806.011 acidentes de trabalho no Brasil em 2025.
- 3.644 mortes em 2025, ou seja, 1 a cada 2h24.
- Fonte: MTE, "Acidentes do trabalho no Brasil 2016 a 2025" (CAT/INSS e eSocial), divulgado via Fenacon/Contábeis.
- Contagens confirmadas no sistema: 28 módulos, 26 perfis de acesso, 38 NRs e 87 cadastros.

## 6. O que está no ar

| Endereço | O que é |
|---|---|
| inovaqssma.com.br | Página inicial em tela única, sem rolar (botões: Agendar demonstração, Montar proposta, Entrar) |
| inovaqssma.com.br/app | O sistema (login direto, tema claro por padrão) |
| inovaqssma.com.br/apresentacao | Apresentação comercial oficial, com calculadora de proposta |
| /termos e /privacidade | Minutas jurídicas com os dados da empresa |

## 7. Infraestrutura (sem senhas)

**Código**
- Repositório GitHub `s5wybmj85t-maker/inova-qssma` (repoId 1479803382).
- Todos os arquivos ficam soltos na raiz, sem pastas.
- Cópia local no computador do David: `C:\Users\ESSEL\Projetos\inova-qssmassma`, ligada ao GitHub (origin, branch main).
- Git instalado em 04/12/2026 (`C:\Program Files\Git\cmd\git.exe`). Se o comando `git` não for reconhecido, use esse caminho completo.

**Hospedagem (Vercel)**
- Projeto `prj_w8Jvzv5go6nF4BecmEs94TmVW2lQ`, time `team_72CeOHKYasRBMgQWApXxV1OH`.
- Desde 04/12/2026 o projeto está ligado ao GitHub (Settings → Git): cada push na branch main publica sozinho em produção. Antes disso o deploy era manual. Depois de cada alteração no GitHub é preciso criar o deploy manualmente: produção, a partir da branch main, forçando build novo.
- O `vercel.json` redireciona `/js/*` e `/assets/*` para a raiz e usa URLs limpas.

**Banco e login (Supabase)**
- Projeto `qxxvmeengxxltedwceko`.
- Os e-mails do sistema saem por SMTP do Google (smtp.gmail.com:465, remetente "iNOVA QSSMA" <suporte@>).
- Modelos de e-mail em português.

**Domínio**
- Registrado no registro.br.
- MX do Google Workspace, SPF, DKIM e DMARC configurados.

**Arquivos principais do sistema**
- `app.html`: o sistema todo.
- `supabase-adapter.js`: login e acesso aos dados.
- `theme.css`: visual.
- `config.js`, `sw.js`, `manifest.webmanifest`.

**Como publicar uma alteração (Claude Code, desde 04/12/2026)**
1. Editar os arquivos na cópia local.
2. Mostrar ao David o que mudou antes de enviar.
3. Fazer commit e push para a branch main. Na primeira vez, o GitHub abre o login no navegador e o David entra.
4. A Vercel publica sozinha a partir do push. Conferir no painel ou pelo conector que o deploy ficou READY (cerca de 1 minuto). Se não aparecer, criar manualmente (produção, branch main, build novo).
5. Conferir no site (por exemplo, `/CLAUDE.md` deve dar 404).

O método antigo (editar pelo site do GitHub e colar o conteúdo) continua possível como alternativa; veja a Parte 2, seção 4.

## 8. Demonstração para clientes

- **Empresa demo:** "[DEMO] Metalúrgica Alfa" (id `0cad5f95-e287-4537-8107-dd694aeba173`), plano Enterprise, 5 unidades.
- **Dados de exemplo:** todos os cadastros têm pelo menos 5 registros, ligados entre si.
- **Login de demonstração:** demo@inovaqssma.com.br.
  - Perfil Diretor: vê tudo e não altera nada.
  - Só acessa a empresa demo.
  - O David define e troca a senha pelo "Esqueci a senha".
- **Para cortar o acesso de quem recebeu o demo:** trocar a senha.

## 9. Materiais prontos

- **Cartão de visitas:**
  - Arquivo `cartao-visitas-grafica.pdf`, tamanho 9×5 cm, 3 mm de sangria, marcas de corte.
  - Frente escura com o logo; verso branco com contatos e QR code para o site.
  - Sugestão de impressão: couché 300 g, laminação fosca.
- **Assinatura de e-mail:** `assinatura-email.html` (Gmail).
- **LinkedIn (página da empresa):**
  - Textos prontos: slogan, "Sobre" e especialidades.
  - Imagens: `capa-linkedin.png` e `logo-linkedin.png`.
  - A página ainda precisa ser criada.

## 10. Pendências

1. Criar a página da empresa no LinkedIn (o David pelo tablet, ou o Claude com o computador ligado).
2. Definir a senha do demo e testar o login.
3. Mandar o cartão para a gráfica.
4. Revisão jurídica dos Termos e da Privacidade.
5. Apagar 3 funções auxiliares antigas no banco (`app.dten`, `app.dref`, `app.demo_clone`). Não fazem mal nenhum, mas o pedido de confirmação do Supabase expirou sem resposta. Fazer de novo e aprovar.
6. Marcar "Permitir sempre" para o GitHub no próximo pedido de acesso do navegador.
7. Ideias futuras:
   - posts de lançamento no LinkedIn;
   - perfil pessoal do David no LinkedIn;
   - trocar a razão social.

---

# Parte 2 · Histórico de trabalho e detalhes técnicos

Este documento complementa o "iNOVA-QSSMA-referencia". Ele resume a conversa de construção da plataforma (até 03/12/2026): o que foi feito, o que foi decidido, como cada coisa funciona por dentro e os erros que já aconteceram. Leia junto com o arquivo de referência.

## 1. Linha do tempo

### Infraestrutura e e-mail

1. **Site no ar:** domínio inovaqssma.com.br registrado no registro.br e apontado para a Vercel.
2. **E-mail:** Google Workspace com a conta suporte@inovaqssma.com.br (não é david@). Registros MX, SPF, DKIM e DMARC configurados no registro.br.
3. **E-mails do sistema:** o Supabase envia pelo Gmail (SMTP smtp.gmail.com:465, remetente "iNOVA QSSMA"). O David criou a senha de app.
4. **Modelos de e-mail em português:**
   - "Confirme seu cadastro na iNOVA QSSMA"
   - "Redefinição de senha · iNOVA QSSMA"

### Dados legais e comerciais

5. **Termos e Privacidade:** preenchidos com CNPJ, razão social (MEI), Santo André/SP e o contato do encarregado de dados (suporte@). Continuam como minuta até revisão jurídica.
6. **Tabela de preços:** veio de um CSV do David e entrou na apresentação. A implantação foi definida em 10 dias úteis.
7. **Apresentação oficial:** é o HTML do próprio David.
   - Ajustes feitos:
     - sem travessões longos;
     - logo real;
     - cargo "Head de Inteligência";
     - sem "+ SST".
   - Publicada em /apresentacao.
   - Um deck feito no Claude Slides foi descartado: NÃO é o oficial.

### Site e sistema

8. **Organização do site:** página inicial na raiz e o sistema movido para /app.
9. **Página inicial:**
   - Refeita como página única, sem rolar.
   - Números verificados do MTE.
   - Botões: Agendar demonstração (WhatsApp), Montar proposta (/apresentacao#12) e Entrar (/app).
   - Os links do Supabase que chegam na raiz (com #, code= ou error=) são redirecionados para /app.
10. **Visual do sistema:** igual ao da apresentação (arquivo theme.css).
    - Tema claro como padrão.
    - Vídeo de abertura removido: o sistema vai direto para o login.
11. **Correções no sistema:**
    - "Inventário de riscos" aparecia duplicado. Foi renomeado para "Riscos identificados" e "Inventário do PGR (versões)".
    - "+ SST" retirado de todo o material, inclusive do logo.

### Demonstração

12. **Empresa demo** "[DEMO] Metalúrgica Alfa": todos os cadastros têm pelo menos 5 registros ligados entre si. São 147 registros clonados, cerca de 55 escritos à mão e 3 unidades novas: Planta Sorocaba, CD Guarulhos e Escritório São Paulo.
13. **Login demo@inovaqssma.com.br:** alias do suporte@ no Google, perfil Diretor (só leitura). O e-mail foi confirmado manualmente.
14. **"Esqueci a senha" corrigido:**
    - O botão trava por 60 segundos para evitar envio duplo.
    - A tela "Nova senha" não some mais.
    - Aparece um aviso quando o link está vencido.
    - O problema original: dois pedidos seguidos, e o primeiro link deixava de valer.

### Preços e materiais

15. **Preços do sistema:** o simulador, o PDF de proposta, a mensalidade e o cadastro de cliente novo passaram para a tabela nova. A empresa demo foi para os valores Enterprise.
16. **Materiais:**
    - assinatura de e-mail;
    - cartão de visitas (frente escura com logo, verso branco com QR);
    - textos e imagens da página da empresa no LinkedIn;
    - documento de referência;
    - passo a passo do Projeto e do Code.

## 2. Decisões tomadas pelo David

- A marca é "iNOVA QSSMA". "+ SST" não aparece em lugar nenhum.
- O cargo é "Head de Inteligência".
- O e-mail oficial é suporte@, não david@.
- O endereço completo não é divulgado; só Santo André/SP.
- A apresentação oficial é a dele, não a do Claude Slides.
- A página inicial é uma tela única, sem rolar, simples e sedutora.
- O sistema usa tema claro por padrão.
- O cartão tem a frente com o fundo da capa da apresentação e o logo direto no fundo escuro (sem quadro branco). O verso tem fundo branco.
- O demo é só leitura e só enxerga a empresa demo.
- A ordem de uso daqui em diante: Projeto para o comercial, Claude Code para o sistema.

## 3. Como o sistema funciona por dentro

### Arquivos (repositório GitHub, tudo na raiz)

| Arquivo | Função |
|---|---|
| index.html | Página inicial (tela única) |
| app.html | O sistema inteiro (cerca de 370 KB): telas, cadastros, perfis, módulos, NRs, simulador de proposta |
| supabase-adapter.js | Login, tela de senha e leitura e gravação no Supabase. Imita a interface antiga `claude.use('db' / 'user' / 'downloads')` |
| config.js | URL e chave pública do Supabase |
| theme.css | Camada visual igual à apresentação |
| sw.js | Cache offline (versão inova-v2) |
| manifest.webmanifest | Instalação como app (start_url /app) |
| apresentacao.html | Apresentação comercial com calculadora |
| termos.html, privacidade.html, legal.css | Páginas jurídicas |
| logo.png, icon-*.png | Logo e ícones (logo-old.png é a versão antiga com "+ SST") |
| vercel.json | Reescreve /js/* e /assets/* para a raiz e usa URLs limpas |
| 0001 a 0007_*.sql | Migrações do banco (só referência; não rodam sozinhas) |

### Dentro do app.html

- **ES:** textos que definem as entidades (87 cadastros).
- **MODS:** os 28 módulos, por nível. Essencial (E) = 6, Business (B) = 17, Enterprise (X) = 5. O plano Business inclui E + B, e o Enterprise inclui tudo.
- **ROLES:** os 26 perfis. O perfil "diretor" lê tudo e não grava nada.
- **38 NRs** cadastradas.
- **Tema:** atributo `data-theme`, guardado em localStorage na chave `inova.theme`.
- **Preços:**
  - constante `PRICE` por plano;
  - `IMPL = 2500`;
  - função `pp(plano)`;
  - mensalidade = base + usuários × valor por usuário.

### Banco de dados (Supabase, projeto qxxvmeengxxltedwceko)

**Tabelas principais (esquema public)**

| Tabela | Conteúdo |
|---|---|
| tenants | As empresas clientes: plano, situação, usuários contratados, módulos, demo |
| tenant_billing | Contrato: base, valor por usuário, implantação, datas, cobrança |
| tenant_settings | Nome de exibição, cor e fuso de cada cliente |
| memberships | Quem acessa qual cliente, com quais perfis e unidades |
| records | Todos os cadastros (campo `entity` = tipo, `data` = conteúdo em JSON) |
| records_clinical | Só os dados clínicos (exames, notas, CID), separados e protegidos |
| signatures | Assinaturas eletrônicas (imagem, nome, horário do aparelho) |
| audit_log | Trilha de auditoria de cada alteração |
| access_requests | Pedidos de acesso feitos pela tela "Solicitar acesso" |

**Regras importantes**

- O gatilho `app.records_guard` exige assinatura nas gravações feitas pelo sistema. Inserções diretas por SQL (sem usuário logado) passam.
- A função `claim_platform_admin` define quem é administrador da plataforma (o David).
- A função `unfit_employees` informa quem está inapto, sem expor dados clínicos.
- Três funções auxiliares antigas (`app.dten`, `app.dref`, `app.demo_clone`) ainda existem e estão bloqueadas para todo mundo. Podem ser apagadas: o Supabase pede confirmação do David antes de apagar.

## 4. Como publicar uma alteração (método antigo, pelo navegador)

Desde 04/12/2026 o caminho normal é o Claude Code com Git (Parte 1, seção 7). Este método fica como alternativa.

1. Editar o arquivo no GitHub. Pelo navegador, abra a página de edição, selecione tudo, cole o conteúdo novo e faça o commit. Para arquivos grandes como o app.html, buscar o arquivo atual, aplicar só as trocas necessárias e colar o resultado.
2. Na Vercel, criar um deploy de produção a partir do GitHub, branch main, forçando build novo.
   - Projeto: prj_w8Jvzv5go6nF4BecmEs94TmVW2lQ
   - Time: team_72CeOHKYasRBMgQWApXxV1OH
   - repoId: 1479803382
3. Esperar o status READY (cerca de 1 minuto) e conferir no site.

Ligando a Vercel ao GitHub (Settings → Git), o passo 2 deixa de existir.

## 5. Erros que já aconteceram (para não repetir)

- O repositório se chama **inova-qssma** (com hífen). Sem o hífen, a Vercel não acha.
- O upload pelo site do GitHub achata as pastas. Por isso tudo fica na raiz e o vercel.json reescreve os caminhos.
- O MX do e-mail não funcionou da primeira vez porque a zona não foi salva no registro.br.
- O SMTP falhou até o David criar uma senha de app do Gmail.
- No editor do GitHub, o select-all por comando não substitui o texto. Use ctrl+a no teclado e depois cole.
- Pedir "Esqueci a senha" duas vezes invalida o primeiro link. O sistema agora trava o botão.
- Ao criar a apresentação no Claude Slides, ela foi tomada como oficial por engano. A oficial é a do David.
- O pedido de confirmação do Supabase expira em cerca de 3 minutos sem resposta.
- O navegador do app do Claude e a extensão do Chrome só funcionam com o computador ligado e conectado. Pelo iPad não há navegador para o Claude usar.

## 6. Ferramentas que esta conversa usava

| Ferramenta | Para quê |
|---|---|
| Supabase (conector) | Consultar e alterar o banco, ver logs de login, e-mail |
| Vercel (conector) | Publicar o site, ver deploys |
| Navegador do app do Claude (no computador) | Editar arquivos no GitHub, configurar registro.br, Google Admin e Supabase |
| Claude in Chrome (extensão) | Alternativa ao navegador do app |
| Claude Code (desde 04/12/2026) | Editar o sistema na cópia local, commit e push com Git |
| Gmail e Google Drive (conectores) | Disponíveis, pouco usados |
| Memória do Claude | Guarda preferências (ex.: responder em português) |
