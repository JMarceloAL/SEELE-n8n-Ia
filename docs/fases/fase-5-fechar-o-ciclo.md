# Fase 5: Fechar o ciclo

> ⏱️ Tempo estimado: 60 a 90 minutos
> ⬅️ [Voltar ao roteiro](../roteiro.md) · Pré-requisito: [Fase 4](fase-4-responder-com-ia.md) (a IA responde dentro do n8n)

## 🎯 Objetivo

A resposta da IA chega ao WhatsApp, fica gravada no banco e só vai para **números autorizados**.

```
... → [Pode-responder] → [Atendente-IA] → [Enviar-resposta] → [Salvar-resposta]
```

---

## 🧠 Conceitos

### Agora o n8n é quem liga

Até aqui, a Evolution chamava o n8n (**webhook**). Para enviar, o caminho se inverte: o n8n chama a Evolution (**API REST**).

| | Webhook (Fase 2) | API REST (Fase 5) |
|---|---|---|
| Quem começa | Evolution | n8n |
| Node | Webhook | HTTP Request |
| Comparação | O telefone toca | Você disca |

### As partes de uma requisição

| Parte | Aqui | Para quê |
|---|---|---|
| **Método** | `POST` | Dizer a intenção: enviar algo |
| **URL** | `http://zapflow-evolution:8080/message/sendText/Zapflow` | Dizer para onde, e o quê |
| **Header** | `apikey` | Provar quem você é |
| **Body** | `number` e `text` | Os dados: para quem e qual texto |

### Lista de permissões

Um bot aberto responde a **qualquer pessoa** que escrever para o número. Isso gasta o seu limite do Gemini e envia conversas de estranhos para o Google. Por isso, a regra é: **ninguém é atendido, a não ser quem está na lista**. Essa ideia de negar por padrão aparece em firewalls, bancos e sistemas de login.

Quem está fora da lista continua tendo as mensagens **gravadas**, mas não recebe resposta.

### Migração de banco

A pasta `database/init` só roda quando o banco é criado. O seu já existe, com dados dentro. Mudar a estrutura de um banco em uso se chama **migração**: você aplica só a novidade, sem apagar nada.

### Por que o bot não responde a si mesmo

Quando o bot envia uma mensagem, a Evolution também avisa o n8n. Sem proteção, ele responderia à própria resposta, para sempre. Quem impede isso é o `So-Clientes`, com a condição `de_mim` é falso, que você criou na Fase 2.

---

## 🛠️ Passo a passo

### Passo 1: Criar a tabela de números autorizados

A tabela está em [`02-numeros-autorizados.sql`](../../database/init/02-numeros-autorizados.sql). No **SSH do servidor**:

```
docker exec zapflow-postgres psql -U zapflow -d atendimento -f /docker-entrypoint-initdb.d/02-numeros-autorizados.sql
```

O esperado é `CREATE TABLE` e `COMMENT`. O arquivo usa `IF NOT EXISTS`, então rodar duas vezes não causa problema.

### Passo 2: Autorizar o seu número

1. Veja os chats que já existem:
   ```
   docker exec zapflow-postgres psql -U zapflow -d atendimento -c "SELECT id, phone, contact_name FROM chats ORDER BY id;"
   ```
2. Ache o **seu celular**, o que você usa para escrever para o bot, e anote o `id` dele;
3. Autorize, trocando o `0` por esse `id`:
   ```
   docker exec zapflow-postgres psql -U zapflow -d atendimento -c "INSERT INTO allowed_numbers (phone, name) SELECT phone, contact_name FROM chats WHERE id = 0 ON CONFLICT (phone) DO NOTHING;"
   ```

O esperado é `INSERT 0 1`. Se aparecer `INSERT 0 0`, nenhum chat tem esse `id`, ou o número já estava na lista.

**Por que copiar da tabela, em vez de digitar?** Em muitos números brasileiros, o WhatsApp usa o formato antigo, **sem o 9** na frente. Digitado com o 9, ele não seria igual ao que chega, e a IA ignoraria você.

> ⚠️ **Nunca autorize a Maria (`5511999998888`).** Ela é fictícia, mas o número pode ser de alguém de verdade, que receberia os seus testes.

### Passo 3: Perguntar ao banco se o número está na lista

No **`Salvar-chat`**, troque a Query por esta. Só a última parte mudou:

```sql
INSERT INTO chats (phone, contact_name)
VALUES ($1, $2)
ON CONFLICT (phone) DO UPDATE
   SET contact_name = COALESCE(EXCLUDED.contact_name, chats.contact_name),
       updated_at   = NOW()
RETURNING id, phone, ai_enabled, status,
          EXISTS (SELECT 1 FROM allowed_numbers a WHERE a.phone = chats.phone) AS is_allowed;
```

O `EXISTS` responde `true` ou `false`: "existe alguma linha com este telefone?". Os **Query Parameters** não mudam.

### Passo 4: Barrar quem não está na lista

No **`Pode-responder`**, adicione a quarta condição, em **AND**:

| Valor | Operação |
|---|---|
| `{{ $('Salvar-chat').item.json.is_allowed }}` | **Boolean → is true** |

**Teste agora, antes de existir envio.** Se a trava estiver errada, é melhor descobrir enquanto nada sai do n8n:

1. No **Webhook**, clique em **Listen for test event** e rode, no notebook, na pasta do projeto:
   ```bash
   curl -X POST http://192.168.1.17:5678/webhook-test/whatsapp -H "Content-Type: application/json" -d @samples/messages-upsert.json
   ```
2. **Fixe os dados** 📌 e troque o `id` por `F5-1`;
3. Clique em **Execute workflow**.

O esperado: o `Salvar-chat` mostra `is_allowed: false`, e a Maria cai em **Discarded** no `Pode-responder`. ✅

### Passo 5: `Enviar-resposta`, a chamada para a Evolution

Depois do `Atendente-IA`, adicione um node **HTTP Request** e renomeie para **`Enviar-resposta`**:

| Campo | Valor |
|---|---|
| **Method** | `POST` |
| **URL** | `http://zapflow-evolution:8080/message/sendText/Zapflow` |
| **Authentication** | `Generic Credential Type` |
| **Generic Auth Type** | `Header Auth` |
| **Send Body** | Ligado |
| **Body Content Type** | `JSON` |
| **Specify Body** | `Using Fields Below` |

Em **Header Auth**, crie a credencial **`ZapFlow - Evolution`**:

| Campo | Valor |
|---|---|
| **Name** | `apikey` |
| **Value** | O valor de `EVOLUTION_API_KEY`, do seu `.env` no servidor |

> 🔐 Copie a chave direto do `.env` para o n8n. Não coloque a chave em **Send Headers**: ali ela iria junto quando você exportasse o workflow.

Em **Body Parameters**, adicione dois campos, com os valores em modo Expression:

| Name | Value |
|---|---|
| `number` | `{{ $('So-Clientes').item.json.telefone }}` |
| `text` | `{{ $json.output }}` |

**Alguns porquês:**
- **`zapflow-evolution:8080`**, e não `localhost`: o n8n e a Evolution conversam pela `nervos-net`, e ali a porta é sempre a 8080;
- **`Zapflow`** no fim da URL é o nome da instância, com Z maiúsculo;
- **Using Fields Below**, e não um JSON escrito à mão: se a IA responder com aspas ou quebras de linha, o n8n cuida disso. Num JSON montado à mão, elas quebrariam o envio.

### Passo 6: `Salvar-resposta`, o outro lado da conversa

Depois do `Enviar-resposta`, adicione um node **Postgres → Execute a SQL query** e renomeie para **`Salvar-resposta`**. Use a mesma credencial dos outros nodes Postgres.

**Query:**
```sql
INSERT INTO messages (chat_id, direction, sender, message_type, content, wa_message_id)
VALUES ($1, 'outbound', 'ai', 'text', $2, $3)
ON CONFLICT (wa_message_id) DO NOTHING
RETURNING id, chat_id, direction, sender, content;
```

**Options → Query Parameters**, em modo Expression:
```
{{ [ $('Salvar-chat').item.json.id, $('Atendente-IA').item.json.output, $json.key.id ] }}
```

O `$json.key.id` vem da resposta da Evolution: é o `id` que o WhatsApp deu para a mensagem enviada. Por isso, gravamos **depois** de enviar. Assim, o banco só registra o que realmente saiu.

### Passo 7: O primeiro envio de verdade

Este teste **manda uma mensagem real**. Ela vai para o número que estiver no `remoteJid`.

1. Nos dados fixados do **Webhook** (✏️), troque três campos:

   | Campo | Valor |
   |---|---|
   | `remoteJid` | O **seu** número, igual ao da tabela `chats`, seguido de `@s.whatsapp.net` |
   | `id` | `F5-2` |
   | `conversation` | `Vocês abrem sábado?` |

2. Clique em **Execute workflow** e olhe o celular. 📱🎉

> 🔐 Agora os dados fixados têm o seu número real. Remova-os (**Unpin**) antes de exportar.

### Passo 8: Publicar e conversar

1. No **Webhook**, remova os dados fixados (**Unpin**);
2. Salve e clique em **Publish**. A partir daqui, o bot responde sozinho;
3. Teste pelo celular:

| Quem envia | Mensagem | O esperado |
|---|---|---|
| Você | `Oi, meu nome é ...` | Responde em alguns segundos |
| Você | `Qual é o meu nome?` | Lembra do nome |
| Você | Um áudio | Não responde, mas grava |
| Um número fora da lista | `Oi` | Não responde, mas grava |

Por enquanto, **autorize só você**. A IA ainda pensa que é uma cafeteria, e o plano gratuito do Gemini é só para testes. Os outros usuários entram depois que ela virar o assistente de filmes.

**Para parar o bot:**
- **Para uma pessoa:** tire o número da lista, trocando o `0` pelo `id` do chat:
  ```
  docker exec zapflow-postgres psql -U zapflow -d atendimento -c "DELETE FROM allowed_numbers WHERE phone = (SELECT phone FROM chats WHERE id = 0);"
  ```
- **Para todos:** despublique o workflow no n8n. Nesse caso, as mensagens também param de ser gravadas.

---

## 🔍 Como conferir

- [ ] A resposta chega ao WhatsApp
- [ ] A IA lembra o que você disse na mensagem anterior
- [ ] Um número fora da lista não recebe resposta
- [ ] O bot não responde às próprias mensagens
- [ ] Os dois lados da conversa estão no banco:

```
docker exec zapflow-postgres psql -U zapflow -d atendimento -c "SELECT id, chat_id, direction, sender, content FROM messages ORDER BY id DESC LIMIT 10;"
```

As suas mensagens aparecem como `inbound` / `customer`, e as da IA, como `outbound` / `ai`.

---

## 🧯 Deu errado?

| Sintoma | Causa provável | Solução |
|---|---|---|
| `relation "allowed_numbers" does not exist` | A tabela não foi criada | Volte ao Passo 1 |
| `No such file or directory` no Passo 1 | O container não enxerga o arquivo | Confira se ele está em `database/init` no servidor |
| `is_allowed` vem `false` para você | O número da lista é diferente do que chega | Compare `SELECT phone FROM allowed_numbers;` com a tabela `chats` e refaça o Passo 2 |
| `401 Unauthorized` no envio | Chave errada, ou o header não se chama `apikey` | Confira a credencial `ZapFlow - Evolution` |
| `404` no envio | Nome da instância ou URL errados | O final precisa ser `/message/sendText/Zapflow` |
| `400` com `"exists": false` | O número não tem WhatsApp | Confira o `remoteJid`. Ele deve começar com `55` e ter 12 ou 13 dígitos |
| `400` com `requires property "number"` (ou `"text"`) | O campo está vazio ou com outro nome. Um espaço no fim do **Name** já basta | Em **Error details → From HTTP Request**, veja no **Request** o que foi enviado de verdade. Apague o nome e digite de novo |
| `ECONNREFUSED` ou `ENOTFOUND` | A URL usa `localhost` ou outra porta | Use `http://zapflow-evolution:8080` |
| `Connection Closed` | O WhatsApp desconectou | Abra o painel da Evolution e conecte de novo |
| Funciona no editor, mas não pelo celular | A versão nova não foi publicada | Clique em **Publish** |
| Parou de responder depois de um tempo | Pode ser o limite do Gemini | Veja em **Executions** se há erro `429` |

---

## 🧪 Desafio

1. **Parecer humano:** a Evolution aceita um campo `delay`, em milissegundos, e mostra "digitando..." antes de enviar. Adicione 1,5 segundo. (Dica: ela exige um **número**, e não um texto. Use uma expressão.)
2. **Menos poder:** a `EVOLUTION_API_KEY` controla **todas** as instâncias. Cada instância também tem a própria chave, que aparece no painel da Evolution. Troque a credencial por ela. O que um invasor deixaria de conseguir fazer?
3. **Investigar:** mande três mensagens curtas bem rápido. Quantas respostas chegam? Como um atendente humano faria?

---

## ❓ Perguntas para fixar

1. Qual é a diferença entre um **webhook** e uma **chamada de API**?
2. Por que a chave fica na credencial, e não em **Send Headers**?
3. O que é **negar por padrão**? Onde mais você vê isso no dia a dia?
4. Por que não bastou colocar o arquivo novo em `database/init`?
5. O que aconteceria sem a condição `de_mim` no `So-Clientes`?
6. Por que o `Salvar-resposta` vem **depois** do `Enviar-resposta`?

---

## 📝 Diário

Anote em [`docs/aprendizados.md`](../aprendizados.md) como a mensagem faz o caminho completo, do celular até a resposta, com as suas palavras. Essa é a explicação que você vai dar numa entrevista.

Depois, com os dados desafixados, exporte o workflow por cima de `workflows/01-receber-mensagens.json`.

➡️ **Próxima fase:** Assistente do Jellyfin (em breve)
