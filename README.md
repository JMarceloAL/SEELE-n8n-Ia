# ⚡ ZapFlow

**Atendimento automático no WhatsApp com IA, para instalar na sua empresa.**

O ZapFlow recebe as mensagens dos seus clientes, responde com base nas informações da sua empresa e guarda todas as conversas num banco que é seu. É feito com [n8n](https://n8n.io): você adapta tudo visualmente, sem programar.

- 💬 Responde na hora, 24 horas por dia, em português
- 🔌 Funciona com a IA que você preferir: Google Gemini, OpenAI ou Claude
- 🧠 Lembra do que o cliente já disse
- 🎯 Usa só as informações que você cadastrou, e é instruído a não inventar preços nem prazos
- 🗃️ Guarda todas as mensagens no PostgreSQL
- 🧪 Tem modo de teste: só responde aos números que você autorizar
- ⏸️ Permite pausar a IA em uma conversa para uma pessoa assumir

## Como funciona

```mermaid
flowchart LR
    C([📱 Cliente]) <-->|WhatsApp| E[Evolution API]
    E -->|mensagem recebida| N[n8n]
    N <-->|conversas| DB[(PostgreSQL)]
    N <-->|pergunta e resposta| IA[IA de sua escolha]
    N -->|envia a resposta| E
```

## Instalação

Você precisa de [Docker](https://docs.docker.com/get-docker/) com Docker Compose, um número de WhatsApp (de preferência só para isso) e uma chave de API da IA que preferir: [Google Gemini](https://aistudio.google.com) (tem plano gratuito), [OpenAI](https://platform.openai.com) ou [Claude](https://platform.claude.com).

### 1. Baixe e configure

```bash
git clone https://github.com/JMarceloAL/Zapflow-n8n-ia.git
cd Zapflow-n8n-ia
cp .env.example .env
```

Abra o `.env` e preencha os três segredos obrigatórios. Gere um valor diferente para cada um com `openssl rand -hex 24` (no Windows, use o Git Bash).

> ⚠️ Guarde uma cópia do `.env`. Sem a `N8N_ENCRYPTION_KEY`, as credenciais salvas no n8n não podem ser recuperadas.

### 2. Suba os serviços

```bash
docker compose up -d
```

### 3. Conecte o WhatsApp

1. Abra http://localhost:8080/manager e entre com a `EVOLUTION_API_KEY` do seu `.env`.
2. Crie uma instância do tipo **Baileys**, com o nome que quiser.
3. Leia o QR code pelo celular, em **Aparelhos conectados**.

### 4. Importe o workflow

1. Abra http://localhost:5678 e crie o seu usuário do n8n.
2. Crie um workflow vazio e escolha **⋯ → Import JSON**. Selecione `workflows/zapflow.json`.
3. **Escolha a sua IA:** ligue o node `Gemini`, `OpenAI` ou `Claude` à entrada **Chat Model** do `Atendente-IA`. Você pode apagar os outros dois.
4. Crie as suas credenciais e selecione cada uma nos nodes correspondentes:

| Credencial | Nodes | Dados |
|---|---|---|
| **Postgres** | `Salvar-chat`, `Salvar-mensagem`, `Salvar-resposta`, `Memoria` | Host `zapflow-postgres`, Database `atendimento`, User `zapflow`, Password: a `POSTGRES_PASSWORD` |
| **A sua IA** | `Gemini`, `OpenAI` ou `Claude` | A sua chave de API |
| **Header Auth** | `Enviar-resposta` | Name `apikey`, Value: a `EVOLUTION_API_KEY` |

As chaves ficam criptografadas no seu n8n. O projeto não traz nenhuma chave, e elas não vão junto se você exportar o workflow.

### 5. Cadastre a sua empresa

Abra o node **`Configuracao`**:

| Campo | O que colocar |
|---|---|
| `empresa` | O nome da empresa |
| `informacoes` | Horários, endereço, produtos, preços, formas de pagamento, dúvidas comuns |
| `somente_autorizados` | `true` para testar, `false` para atender todos os clientes |

### 6. Teste e coloque no ar

1. Clique em **Publish** e mande uma mensagem de outro celular. Ela é gravada, mas ainda sem resposta.
2. Autorize esse número:
   ```bash
   docker exec zapflow-postgres psql -U zapflow -d atendimento -c "INSERT INTO allowed_numbers (phone, name) SELECT phone, contact_name FROM chats ON CONFLICT DO NOTHING;"
   ```
   Este comando autoriza **todos** que já mandaram mensagem.
3. Mande outra mensagem e converse com o bot. Ajuste as `informacoes` até gostar das respostas.
4. Quando estiver pronto, mude `somente_autorizados` para `false` e publique de novo.

## No dia a dia

Em [`database/consultas.sql`](database/consultas.sql) estão os comandos para ler conversas, pausar a IA quando uma pessoa assumir, devolver a conversa para a IA e apagar os dados de um cliente.

Para trocar de IA ou de modelo, mude só o node ligado em **Chat Model**. O n8n também aceita outras, como Groq, Mistral e Ollama (que roda no seu próprio servidor).

## Antes de usar com clientes reais

- **WhatsApp não oficial:** a Evolution API conecta pelo mesmo mecanismo do WhatsApp Web, e **o número pode ser bloqueado**. Não use o número principal da empresa nem faça disparos em massa. Para operações críticas, prefira a API oficial da Meta.
- **Privacidade (LGPD):** as mensagens são gravadas no seu banco e enviadas ao provedor de IA. Informe isso aos clientes. Confira como o provedor escolhido usa esses dados. No plano gratuito do Gemini, por exemplo, o Google pode usar o conteúdo para melhorar os produtos dele: **para clientes reais, use um plano pago**.
- **Acesso:** os painéis só abrem no próprio computador. Para acessar pela internet, use um proxy com HTTPS e nunca exponha as portas diretamente.
- **Backup:** as conversas ficam no volume do PostgreSQL. `docker compose down -v` **apaga tudo**.

## Próximos passos

- [ ] Chamar uma pessoa da equipe automaticamente quando o cliente pedir
- [ ] Pausar a IA quando alguém responder pelo celular
- [ ] Avisar quando uma resposta falhar
- [ ] Entender áudios

## Licença

[MIT](LICENSE). O n8n e a Evolution API têm licenças próprias: confira os termos antes de oferecer o ZapFlow como serviço a terceiros.
