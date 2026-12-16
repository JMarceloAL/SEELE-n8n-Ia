# ⚡ ZapFlow

**Assistente de filmes no WhatsApp com n8n + IA, conectado a um servidor Jellyfin**

> 🚧 **Em construção**: projeto de estudo para aprender **n8n** na prática, integrando WhatsApp, banco de dados e Inteligência Artificial.
>
> 📚 O projeto é construído em **aulas**: cada fase explica os conceitos, o passo a passo com o porquê, como conferir e um desafio. Veja o [roteiro de aprendizado](docs/roteiro.md).

Um assistente virtual que:

1. **Recebe** mensagens pelo WhatsApp;
2. **Guarda** cada conversa no PostgreSQL (número da pessoa e todas as mensagens);
3. **Responde** automaticamente usando IA, lembrando o que já foi conversado;
4. **Consulta o Jellyfin** para dizer quais filmes existem no servidor e sugerir o que assistir;
5. **Registra pedidos** de filmes que ainda não estão no catálogo, formando uma lista dos mais pedidos;
6. **Para a IA** quando um humano assume a conversa.

O que já funciona e o que ainda está planejado aparece em [Progresso](#-progresso).

Toda a lógica é feita em **workflows visuais do n8n**, sem backend próprio.

---

## 🧱 Stack

| Ferramenta | Papel no projeto |
|---|---|
| [n8n](https://n8n.io) | Orquestra todo o fluxo (webhooks, regras, IA, banco). Roda como **serviço compartilhado** do servidor, numa stack própria |
| [Evolution API](https://doc.evolution-api.com) | Conecta um número de WhatsApp (via QR code) e envia/recebe mensagens por HTTP |
| PostgreSQL 16 | Armazena chats, mensagens e pedidos de filmes |
| [Jellyfin](https://jellyfin.org) | Servidor de filmes. A IA consulta o catálogo pela API dele |
| Google Gemini | Modelo de IA que gera as respostas (dá para trocar por Claude ou OpenAI no n8n) |
| Docker Compose | Sobe tudo com um comando |

## 🗺️ Arquitetura

```mermaid
flowchart LR
    C([📱 Usuário]) <-->|WhatsApp| E[Evolution API]
    E -->|webhook<br/>messages.upsert| N[n8n]
    N -->|salva chat e mensagens| DB[(PostgreSQL)]
    N -->|histórico + pergunta| IA[IA / LLM]
    IA -->|resposta| N
    N -->|busca filmes| J[Jellyfin]
    N -->|registra pedidos| DB
    N -->|POST /message/sendText| E
```

### Fluxo de uma mensagem

```mermaid
sequenceDiagram
    participant Cliente
    participant Evolution as Evolution API
    participant n8n
    participant DB as PostgreSQL
    participant IA

    Cliente->>Evolution: "Oi, qual o horário de vocês?"
    Evolution->>n8n: Webhook (messages.upsert)
    n8n->>n8n: Filtra (ignora grupos e mensagens enviadas por nós)
    n8n->>DB: UPSERT chat (telefone)
    n8n->>DB: INSERT mensagem (inbound)
    alt número autorizado e IA ativa
        n8n->>DB: Busca últimas mensagens
        n8n->>IA: Prompt + histórico
        IA-->>n8n: Resposta
        n8n->>Evolution: Envia resposta
        Evolution-->>Cliente: "Funcionamos das 8h às 18h!"
        n8n->>DB: INSERT mensagem (outbound)
    else número não autorizado ou humano assumiu
        n8n-->>n8n: Só registra, não responde
    end
```

## 🗃️ Modelo de dados

```mermaid
erDiagram
    CHATS ||--o{ MESSAGES : possui
    CHATS {
        bigint id PK
        varchar phone UK "5511999998888"
        text contact_name
        boolean ai_enabled
        varchar status "open | waiting_human | closed"
        timestamptz created_at
        timestamptz last_message_at
    }
    MESSAGES {
        bigint id PK
        bigint chat_id FK
        varchar direction "inbound | outbound"
        varchar sender "customer | ai | human"
        varchar message_type
        text content
        varchar wa_message_id UK
        jsonb raw_payload
        timestamptz created_at
    }
    ALLOWED_NUMBERS {
        varchar phone PK "a IA só responde a estes"
        text name
        timestamptz created_at
    }
```

O esquema completo está em [`database/init/01-schema.sql`](database/init/01-schema.sql) e as consultas usadas nos workflows em [`database/queries/consultas-uteis.sql`](database/queries/consultas-uteis.sql).

## 📁 Estrutura do repositório

```
zapflow-n8n-ia/
├── docker-compose.yml          # Postgres + Evolution API (+ Adminer opcional)
├── .env.example                # variáveis de ambiente (copie para .env)
├── database/
│   ├── init/                   # rodam sozinhos na 1ª vez que o Postgres sobe
│   │   ├── 00-databases.sql    # cria o banco interno da Evolution
│   │   ├── 01-schema.sql       # tabelas chats e messages, trigger e view
│   │   └── 02-numeros-autorizados.sql  # quem a IA pode responder
│   └── queries/
│       └── consultas-uteis.sql # SQL usado nos nodes Postgres do n8n
├── workflows/                  # workflows do n8n exportados em JSON
├── samples/                    # payloads de exemplo para testar sem celular
└── docs/
    ├── roteiro.md              # trilha de aprendizado: índice das aulas
    ├── fases/                  # uma aula por fase (conceitos, passo a passo, desafios)
    ├── aprendizados.md         # diário: o que aprendi e os erros que resolvi
    └── imagens/                # prints para o README
```

## 🚀 Como rodar

**Pré-requisitos:**
- Docker com Docker Compose (ou Podman com `podman compose`);
- Um **n8n rodando na rede `nervos-net`**. O n8n é compartilhado entre projetos e tem a própria stack: veja a pasta [`../n8n`](../n8n/README.md);
- Um número de WhatsApp para testes (de preferência um chip secundário).

```mermaid
flowchart LR
    subgraph S1["stack n8n (compartilhada)"]
        N[n8n] --- ND[(n8n-db)]
    end
    subgraph S2["stack zapflow (este projeto)"]
        P[(zapflow-postgres)]
        E[zapflow-evolution] --- P
    end
    N -- "rede nervos-net" --> P
    N -- "rede nervos-net" --> E
```

```bash
# 1. Configurar as variáveis
cp .env.example .env
# edite o .env e troque as senhas/chaves

# 2. Subir os serviços (a rede nervos-net já precisa existir)
docker compose up -d

# 3. Conferir se está tudo rodando
docker compose ps
```

| Serviço | Endereço |
|---|---|
| n8n (stack compartilhada) | http://localhost:5678 |
| Evolution API (painel) | http://localhost:8080/manager (porta configurável em `EVOLUTION_PORT`) |
| Adminer (opcional) | http://localhost:8081 (suba com `docker compose --profile tools up -d`) |

Dentro do n8n, os serviços deste projeto são acessados pelos nomes `zapflow-postgres:5432` e `http://zapflow-evolution:8080`.

Primeira vez? Siga a [**aula da Fase 0**](docs/fases/fase-0-ambiente.md), que explica cada um desses passos. As fases seguintes (conectar o WhatsApp, criar os workflows, configurar a IA) estão no [**roteiro de aprendizado**](docs/roteiro.md).

## ✅ Progresso

- [x] Estrutura do projeto e infraestrutura (Docker)
- [x] Modelo de dados
- [x] Fase 0: ambiente no ar
- [x] Fase 0.5: n8n como serviço compartilhado (rede `nervos-net`)
- [x] Fase 1: primeiros passos no n8n
- [x] Fase 2: conectar o WhatsApp
- [x] Fase 3: guardar chats e mensagens no banco
- [x] Fase 4: responder com IA
- [x] Fase 5: fechar o ciclo (enviar a resposta pelo WhatsApp, só para números autorizados)
- [ ] Fase 6: assistente do Jellyfin (catálogo, sugestões e pedidos de filmes)
- [ ] Fase 7: robustez (duplicadas, erros, atendimento humano)
- [ ] Fase 8: documentação final e demonstração

## ⚠️ Aviso

A Evolution API usa uma conexão **não oficial** com o WhatsApp (mesmo mecanismo do WhatsApp Web). Serve bem para estudos, mas existe risco de bloqueio do número. Para produção, o caminho é a **WhatsApp Business Cloud API** oficial da Meta, e o n8n tem node nativo para ela.

## 📝 Licença

MIT
