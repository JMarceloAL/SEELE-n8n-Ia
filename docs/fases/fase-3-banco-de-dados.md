# Fase 3: Guardar as conversas no banco

> ⏱️ Tempo estimado: 60 a 90 minutos
> ⬅️ [Voltar ao roteiro](../roteiro.md) · Pré-requisito: [Fase 2](fase-2-whatsapp.md) (mensagens reais chegando no n8n)

## 🎯 Objetivo

Toda mensagem que um cliente mandar vai ficar gravada no PostgreSQL, ligada ao chat dele.

```
[Webhook] → [Extrair-dados] → [So-Clientes] → [Salvar-chat] → [Salvar-mensagem]
└──────────────── Fase 2 ────────────────┘   └──────────── Fase 3 ────────────┘
```

**Ponto de partida:** o workflow [`01-receber-mensagens.json`](../../workflows/01-receber-mensagens.json), com os três primeiros nodes.

---

## 🧠 Conceitos

### Duas tabelas, um relacionamento

| Tabela | Uma linha para cada... | Exemplo |
|---|---|---|
| `chats` | **cliente** (número de telefone) | Maria, 5511999998888 |
| `messages` | **mensagem** | "Olá, tudo bem?" |

A coluna `messages.chat_id` guarda o `id` do chat. Isso é uma **chave estrangeira**. Por causa dela, a ordem importa: primeiro o chat, depois a mensagem, porque a mensagem precisa do `id` do chat.

### UPSERT: criar ou atualizar

Na primeira mensagem da Maria, o chat dela não existe, e é preciso **criar**. Na segunda, ele já existe, e é preciso **usar o que está lá**. O UPSERT resolve os dois casos com um comando só:

```sql
INSERT INTO chats (phone, contact_name) VALUES (...)   -- tente criar
ON CONFLICT (phone) DO UPDATE SET ...                  -- já existe? então atualize
RETURNING id;                                          -- nos dois casos, devolva o id
```

Ele só funciona porque `phone` é `UNIQUE`: é assim que o banco percebe o conflito.

### Parâmetros: nunca cole o texto do cliente dentro do SQL

Quem escreve a mensagem é o cliente, então ela pode conter **qualquer coisa**. Veja o que acontece se você montar o SQL colando o texto:

```sql
INSERT INTO messages (content) VALUES ('Quero um copo d'água')
                                                     └── esta aspa fecha o texto cedo demais: erro!
```

Com más intenções, alguém poderia mandar um pedaço de SQL e mexer no seu banco. Esse ataque se chama **SQL Injection**.

A solução é usar **parâmetros**: no SQL ficam só os lugares marcados (`$1`, `$2`), e os valores vão separados. O banco trata os valores sempre como dados, nunca como comando.

### Idempotência: repetir sem estragar

Integrações às vezes entregam o mesmo aviso **duas vezes**. Uma operação é **idempotente** quando repetir dá o mesmo resultado que fazer uma vez só.

Toda mensagem do WhatsApp tem um identificador próprio, e a coluna `wa_message_id` é `UNIQUE`. Com `ON CONFLICT (wa_message_id) DO NOTHING`, a segunda tentativa é ignorada.

### Credenciais no n8n

Senhas não são digitadas no node. Elas ficam numa **credencial**, que o n8n guarda criptografada com a `N8N_ENCRYPTION_KEY` (aquela da Fase 0.5). O node só aponta para ela, e por isso a senha **não vai junto** quando você exporta o workflow.

---

## 🛠️ Passo a passo

### Passo 1: Colocar uma mensagem de teste no editor

A Evolution agora chama a URL de **produção**, então o *Listen* não recebe mais as mensagens do WhatsApp. Para construir, vamos usar a mensagem de exemplo do projeto, com uma cliente fictícia.

1. No n8n, abra o workflow e, no node **Webhook**, clique em **Listen for test event**;
2. No terminal do **notebook**, dentro da pasta do projeto:
   ```bash
   curl -X POST http://192.168.1.17:5678/webhook-test/whatsapp -H "Content-Type: application/json" -d @samples/messages-upsert.json
   ```
   O `@` manda o `curl` ler o conteúdo de um arquivo.
3. **Fixe os dados** 📌 no OUTPUT do Webhook.

> Como a cliente é inventada, não há risco de publicar o telefone de alguém se você esquecer de desafixar.

### Passo 2: Criar a credencial do banco

1. Clique no `+` depois do `So-Clientes`, procure **Postgres** e escolha a ação **Execute a SQL query**;
2. Renomeie o node para **`Salvar-chat`**;
3. Em **Credential to connect with**, crie uma credencial nova:

| Campo | Valor | Por quê |
|---|---|---|
| **Host** | `zapflow-postgres` | O nome do container na `nervos-net`, como fizemos com o `n8n` |
| **Database** | `atendimento` | O banco da aplicação |
| **User** | `zapflow` | O `POSTGRES_USER` do `.env` |
| **Password** | o `POSTGRES_PASSWORD` do `.env` | Digite você mesmo, e não cole em chats |
| **Port** | `5432` | A porta de dentro da rede Docker |
| **SSL** | `Disable` | Os dois containers conversam pela rede interna do mesmo servidor |

4. Salve. O n8n testa a conexão e deve mostrar **Connection tested successfully**.

> Dê à credencial o nome **`ZapFlow - Postgres`**. O n8n é compartilhado, e outros projetos vão ter os bancos deles.

### Passo 3: `Salvar-chat`, o UPSERT

**Query:**
```sql
INSERT INTO chats (phone, contact_name)
VALUES ($1, $2)
ON CONFLICT (phone) DO UPDATE
   SET contact_name = COALESCE(EXCLUDED.contact_name, chats.contact_name),
       updated_at   = NOW()
RETURNING id, phone, ai_enabled, status;
```

Em **Options → Add option → Query Parameters**, no modo **Expression**:
```
{{ [ $json.telefone, $json.nome ] }}
```

A ordem da lista define os números: o primeiro valor vira `$1`, e o segundo vira `$2`.

Lendo as partes novas:
- **`EXCLUDED`** é a linha que você *tentou* inserir;
- **`COALESCE(a, b)`** usa o primeiro valor que não for nulo: se o nome vier nulo, mantém o antigo.

Clique em **Execute step**. O OUTPUT traz o `id` do chat, o `ai_enabled` e o `status`.

> ⚠️ **Use sempre a lista entre colchetes `[ ]`.** Se você escrever os valores separados por vírgula, sem os colchetes, o n8n corta o texto **em cada vírgula**. Uma mensagem como "Olá, tudo bem?" viraria dois parâmetros.

### Passo 4: `Salvar-mensagem`

Adicione outro node **Postgres → Execute a SQL query**, com a mesma credencial, e o nome **`Salvar-mensagem`**.

**Query:**
```sql
INSERT INTO messages (chat_id, direction, sender, content, wa_message_id)
VALUES ($1, 'inbound', 'customer', $2, $3)
ON CONFLICT (wa_message_id) DO NOTHING
RETURNING id, chat_id, content;
```

**Query Parameters** (Expression):
```
{{ [ $json.id, $('So-Clientes').item.json.texto, $('So-Clientes').item.json.id_mensagem ] }}
```

> 🧠 **Por que `$('So-Clientes')`?** O `$json` é sempre o item que **chega neste node**. Quem está antes agora é o `Salvar-chat`, que só devolve dados do chat. O texto ficou para trás, e `$('Nome do node')` busca os dados de um node anterior pelo nome.

O `direction` e o `sender` estão fixos porque, neste ponto do fluxo, toda mensagem é de um cliente: o filtro já garantiu isso.

Execute o node. O OUTPUT deve trazer o `id` da mensagem.

### Passo 5: Ver no banco

No **SSH do servidor**:
```
docker exec zapflow-postgres psql -U zapflow -d atendimento -c "SELECT id, phone, contact_name, total_messages FROM vw_chats_overview;"
```
```
docker exec zapflow-postgres psql -U zapflow -d atendimento -c "SELECT id, chat_id, sender, content FROM messages ORDER BY id;"
```

Esse é o teste de verdade: o n8n dizer que deu certo é bom, e ver a linha no banco é melhor.

### Passo 6: Provar a idempotência

1. Com os dados ainda fixados, execute o **workflow inteiro** de novo, duas ou três vezes;
2. Repita as duas consultas do Passo 5.

Continua existindo **um chat e uma mensagem**. No `Salvar-mensagem`, o OUTPUT agora vem **sem o `id`**, porque nada foi inserido.

### Passo 7: Preparar para o mundo real

Clientes não mandam só texto simples. Vamos ajustar três pontos.

**1. O texto muda de lugar.** No `Extrair-dados`, troque a expressão do campo `texto`:
```
{{ $json.body.data.message?.conversation ?? $json.body.data.message?.extendedTextMessage?.text ?? $json.body.data.message?.imageMessage?.caption ?? '' }}
```
- `?.` significa "continue só se existir", e evita o erro quando o campo não vem;
- `??` significa "se não houver valor, tente o próximo".

**2. O tipo da mensagem.** Ainda no `Extrair-dados`, crie o campo `tipo` (String):
```
{{ ({ conversation: 'text', extendedTextMessage: 'text', imageMessage: 'image', audioMessage: 'audio', videoMessage: 'video', documentMessage: 'document', stickerMessage: 'sticker' })[$json.body.data.messageType] ?? 'other' }}
```
É uma tabela de tradução: ela transforma os nomes do WhatsApp em nomes curtos e nossos.

Depois, inclua o tipo no `Salvar-mensagem`:
```sql
INSERT INTO messages (chat_id, direction, sender, message_type, content, wa_message_id)
VALUES ($1, 'inbound', 'customer', $2, $3, $4)
ON CONFLICT (wa_message_id) DO NOTHING
RETURNING id, chat_id, message_type, content;
```
```
{{ [ $json.id, $('So-Clientes').item.json.tipo, $('So-Clientes').item.json.texto, $('So-Clientes').item.json.id_mensagem ] }}
```

**3. Nem todo aviso é conversa.** Os *status* dos seus contatos (aquelas fotos que somem em 24h) também podem chegar como mensagem, com o endereço `status@broadcast`. Sem proteção, apareceria um "cliente" chamado `status` no banco. No `So-Clientes`, adicione uma terceira condição, também com **AND**:

| Valor | Operação | Comparar com |
|---|---|---|
| `{{ $json.telefone }}` | **String → matches regex** | `^\d{10,15}$` |

A expressão quer dizer "do começo ao fim, só números, de 10 a 15 deles".

### Passo 8: Publicar e testar com o WhatsApp

1. **Salve e publique de novo.** Enquanto você não publicar, a produção continua com a versão da Fase 2, que não grava nada;
2. Do seu celular pessoal, mande um **texto com vírgula e aspas**, e depois uma **foto com legenda**;
3. Confira em **Executions** e repita as consultas do Passo 5. Para ver também o tipo:
   ```
   docker exec zapflow-postgres psql -U zapflow -d atendimento -c "SELECT id, chat_id, message_type, content FROM messages ORDER BY id;"
   ```
4. Apague a cliente de teste:
   ```
   docker exec zapflow-postgres psql -U zapflow -d atendimento -c "DELETE FROM chats WHERE phone = '5511999998888';"
   ```
   As mensagens dela somem junto, por causa do `ON DELETE CASCADE` da tabela `messages`.

> ⚠️ Nunca rode um `DELETE` sem o `WHERE`: ele apagaria **todos** os chats, com todas as mensagens.

---

## 🔍 Como conferir

- [ ] A credencial mostra **Connection tested successfully**
- [ ] Executar várias vezes com os dados fixados não duplica nada
- [ ] Uma mensagem real aparece no banco, inteira, mesmo com vírgulas e aspas
- [ ] Uma foto é gravada com `message_type = image`, e o workflow não quebra
- [ ] O `last_message_at` do chat muda a cada mensagem, por causa do *trigger* do banco

---

## 🧯 Deu errado?

| Sintoma | Causa provável | Solução |
|---|---|---|
| `getaddrinfo ENOTFOUND zapflow-postgres` | O n8n não encontra o container | Confira se os dois estão na `nervos-net`: `docker network inspect nervos-net` |
| `ECONNREFUSED 127.0.0.1:5432` | O Host está como `localhost`, que para o n8n é o próprio container | Use `zapflow-postgres` |
| `password authentication failed` | Usuário ou senha diferentes dos usados quando o volume foi criado | Confira o `.env`. Mudar a senha no `.env` depois não muda a senha do banco |
| `relation "chats" does not exist` | Conectou no banco errado | O **Database** deve ser `atendimento` |
| `there is no parameter $1` | O campo Query Parameters está vazio | Preencha em **Options** |
| O texto foi gravado só até a primeira vírgula | Parâmetros sem colchetes | Use `{{ [ a, b, c ] }}` |
| `null value in column "chat_id"` | O `$json.id` não existe | O node anterior precisa ser o `Salvar-chat`, com o `RETURNING id` |
| Funciona no editor, mas a mensagem real não é gravada | A versão nova não foi publicada | Clique em **Publish** |
| Acentos estranhos no terminal do Windows | O `cmd` usa outra codificação. No banco está certo | Rode `chcp 65001` e repita a consulta |

---

## 🧪 Desafio

1. **Contar por cliente:** escreva uma consulta que mostre quantas mensagens cada cliente mandou **hoje**. (Dica: `CURRENT_DATE`.)
2. **Guardar o original:** a coluna `raw_payload` está vazia. Faça o `Salvar-mensagem` gravar nela o JSON completo da Evolution. (Dica: `JSON.stringify`.) Quando isso ajudaria? E que cuidado exige, pensando na privacidade do cliente?
3. **Investigar:** depois do Passo 6, mande uma mensagem nova e olhe o `id` dela. Por que os números pularam?

---

## ❓ Perguntas para fixar

1. Por que o `Salvar-chat` precisa vir **antes** do `Salvar-mensagem`?
2. O que o UPSERT faz que um `INSERT` comum não faria?
3. Por que usamos `$1` e `$2`, em vez de colar o texto no SQL?
4. O que é **idempotência**? Qual coluna garante isso aqui?
5. No `Salvar-mensagem`, por que `$json.texto` não funciona?
6. A senha do banco vai junto quando você exporta o workflow? Por quê?

---

## 📝 Diário

Anote em [`docs/aprendizados.md`](../aprendizados.md) o que você entendeu sobre **idempotência** e **SQL Injection**. São dois assuntos comuns em entrevistas.

Depois, desafixe os dados, exporte o workflow por cima de `workflows/01-receber-mensagens.json` e faça o commit da fase:

```bash
git add .
git commit -m "feat: salva chats e mensagens no PostgreSQL"
git push
```

➡️ **Próxima fase:** [Fase 4: Responder com IA](fase-4-responder-com-ia.md)
