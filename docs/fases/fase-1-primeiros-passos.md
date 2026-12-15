# Fase 1: Primeiros passos no n8n

> ⏱️ Tempo estimado: 45 a 60 minutos
> ⬅️ [Voltar ao roteiro](../roteiro.md) · Pré-requisito: [Fase 0.5](fase-0b-n8n-compartilhado.md) (n8n no ar)

## 🎯 Objetivo

Construir um workflow **"Olá mundo"**: você manda um nome para o n8n e ele responde com uma saudação.

```
curl  ──{"nome":"Maria"}──▶  [Webhook] → [Edit Fields] → [Respond to Webhook]  ──▶  {"mensagem":"Olá, Maria!"}
```

Parece simples, e é de propósito: este é **exatamente o mesmo formato** do ZapFlow. Lá, quem manda os dados é a Evolution, e quem responde é a IA. Mas a mecânica é a mesma.

---

## 🧠 Conceitos

### As peças de um workflow

| Peça | O que é | No Olá mundo |
|---|---|---|
| **Workflow** | O fluxo inteiro | "Fase 1 - Olá mundo" |
| **Node** | Cada caixinha. Cada uma faz **uma** tarefa | Webhook, Edit Fields, Respond to Webhook |
| **Trigger** | O node que **inicia** o workflow. Todo workflow tem um | Webhook |
| **Conexão** | A linha entre os nodes: por onde os dados passam | Webhook → Edit Fields → Respond |

### Itens: o conceito mais importante do n8n

Os dados viajam entre os nodes como uma **lista de itens**. Cada item é um objeto **JSON**:

```json
[
  { "nome": "Ana" },
  { "nome": "Bruno" },
  { "nome": "Carla" }
]
```

**Regra de ouro:** a maioria dos nodes roda **uma vez para cada item**. Se chegam 3 itens no Edit Fields, ele trabalha 3 vezes e entrega 3 itens. Você não precisa escrever um "loop": o n8n faz isso sozinho.

### Expressões: usar dados de nodes anteriores

Dentro de qualquer campo, você pode escrever uma **expressão** entre `{{ }}`. Ela é código JavaScript que o n8n calcula na hora:

| Expressão | Resultado |
|---|---|
| `{{ $json.body.nome }}` | O campo `body.nome` do **item atual** |
| `{{ $json.body.nome.toUpperCase() }}` | O mesmo nome em MAIÚSCULAS (método do JavaScript) |
| `{{ $('Webhook').item.json.body.nome }}` | O campo de um node **específico**, pelo nome dele |
| `{{ $now.toFormat('dd/MM/yyyy HH:mm') }}` | Data e hora atual, formatada |

> `$json` é um atalho para "o JSON do item que está chegando neste node".

### Teste x produção

| | Modo **teste** | Modo **produção** |
|---|---|---|
| **Como roda** | Você clica em **Execute / Listen** no editor | Sozinho, quando o trigger dispara, com o workflow **ativo/publicado** |
| **URL do Webhook** | `/webhook-test/...` (vale para **uma** chamada) | `/webhook/...` (vale sempre) |
| **Onde ver os dados** | Na hora, dentro de cada node | Na aba **Executions** |

---

## 🛠️ Passo a passo

### Passo 1: Conhecer o editor

1. Em `http://192.168.1.17:5678`, crie um workflow novo e dê o nome **`Fase 1 - Olá mundo`** (clique no nome, no topo).
2. Identifique as áreas:
   - **Canvas:** a área quadriculada onde ficam os nodes;
   - **`+`** (ou "Add first step"): abre a lista de nodes;
   - **Botões de execução**, embaixo ou no topo: rodam o workflow em modo teste;
   - **Overview / Executions:** o histórico de execuções.
3. Ao abrir um node, a tela se divide em três: **INPUT** (o que chegou) · **parâmetros** (a configuração) · **OUTPUT** (o que saiu).

### Passo 2: O trigger, o node Webhook

1. Clique em **Add first step** e procure **Webhook**.
2. Configure:

| Campo | Valor | Por quê |
|---|---|---|
| **HTTP Method** | `POST` | Vamos **enviar** dados |
| **Path** | `ola` | O final da URL: `/webhook-test/ola` |
| **Authentication** | `None` | É só um teste |
| **Respond** | `Immediately` (por enquanto) | Responde "recebi" na hora. No Passo 5 trocamos para `Using 'Respond to Webhook' Node` |

3. No topo do node, veja a aba **Test URL**. Deve ser algo como:
   ```
   http://192.168.1.17:5678/webhook-test/ola
   ```

### Passo 3: Mandar o primeiro dado

1. No node Webhook, clique em **"Listen for test event"**. O n8n fica esperando **uma** chamada.
2. No **terminal do notebook** (Linux), rode:
   ```bash
   curl -X POST http://192.168.1.17:5678/webhook-test/ola \
        -H "Content-Type: application/json" \
        -d '{"nome":"Maria"}'
   ```
   - `-X POST`: o método HTTP;
   - `-H "Content-Type: application/json"`: avisa que o corpo é JSON. Sem isso, o n8n não entende os dados;
   - `-d '{"nome":"Maria"}'`: o corpo (*body*) da requisição.

   > Rodar do **notebook** também prova que o n8n é acessível pela rede.

3. O `curl` recebe na hora algo como `{"message":"Workflow was started"}`: é a resposta automática do modo `Immediately`.

   > 🧠 **Por que não começamos com `Using 'Respond to Webhook' Node`?** Se o Webhook estiver configurado assim e o node Respond to Webhook ainda **não existir**, o n8n recusa a chamada com `No Respond to Webhook node found in the workflow`. Ele confere a configuração **antes** de rodar.
4. No n8n, o OUTPUT do Webhook mostra o que chegou. Abra a visão **JSON**:
   ```json
   {
     "headers": { "...": "..." },
     "params": {},
     "query": {},
     "body": { "nome": "Maria" }
   }
   ```
   O node Webhook entrega **a requisição inteira**. O que você mandou está dentro de **`body`**.

5. Clique no ícone de **alfinete** (📌 *Pin data*) no OUTPUT. Assim esse exemplo fica guardado e você pode continuar construindo **sem precisar mandar o `curl` de novo**.

### Passo 4: Transformar os dados, com o node Edit Fields (Set)

1. Clique no `+` à direita do Webhook e adicione o node **Edit Fields (Set)**.
2. Em **Fields to Set**, adicione um campo:
   - **Name:** `mensagem`
   - **Type:** `String`
   - **Value:** escreva `Olá, ` e depois **arraste** o campo `nome` do painel INPUT para dentro do valor.

   O n8n escreve a expressão sozinho. O valor fica assim:
   ```
   Olá, {{ $json.body.nome }}! Bem-vindo ao ZapFlow.
   ```
3. Abaixo do campo, o n8n mostra o **resultado** da expressão: `Olá, Maria! Bem-vindo ao ZapFlow.`
4. Adicione mais dois campos para praticar expressões:

| Name | Value |
|---|---|
| `nome_maiusculo` | `{{ $json.body.nome.toUpperCase() }}` |
| `recebido_em` | `{{ $now.toFormat('dd/MM/yyyy HH:mm') }}` |

5. Clique em **Execute step**. O OUTPUT deve mostrar **um item** com os três campos.

> 🧠 **E o `body.nome` original?** Por padrão, o Edit Fields entrega **só os campos que você criou**. Para manter também os que chegaram, existe a opção **Include Other Input Fields**. Teste ligar e desligar para ver a diferença.

### Passo 5: Responder, com o node Respond to Webhook

1. Adicione o node **Respond to Webhook** depois do Edit Fields.
2. **Respond With:** `First Incoming Item`. Ele devolve o JSON do primeiro item que chegar.
3. Volte ao node **Webhook** e troque **Respond** para `Using 'Respond to Webhook' Node`. Agora quem responde é o último node, com os dados processados.

O workflow completo:
```
[Webhook] → [Edit Fields] → [Respond to Webhook]
```

### Passo 6: Testar o workflow inteiro

Para ver a resposta chegando **no `curl`**, precisamos de uma chamada de verdade. Os dados fixados não servem aqui, porque não existe um `curl` real esperando por eles.

1. No Webhook, **desafixe** os dados (clique no alfinete de novo);
2. Clique em **Execute workflow** / **Test workflow**. O n8n fica ouvindo;
3. Rode o `curl` do Passo 3 de novo, com outro nome.

**Resultado esperado, no terminal:**
```json
{"mensagem":"Olá, João! Bem-vindo ao ZapFlow.","nome_maiusculo":"JOÃO","recebido_em":"14/12/2026 15:30"}
```

🎉 **Você fez uma API!** Alguém manda dados, o n8n processa e devolve uma resposta. O ZapFlow inteiro é uma versão mais elaborada disso.

### Passo 7: Entender itens na prática

Vamos ver o n8n processando **vários itens** sozinho.

1. Entre o **Webhook** e o **Edit Fields**, adicione o node **Split Out**:
   - **Fields To Split Out:** `body.nomes`
   - **Destination Field Name:** `nome`

   Ele transforma **uma lista** num **item para cada elemento**.
2. No **Edit Fields**, troque a expressão para `Olá, {{ $json.nome }}!` (o nome agora vem do Split Out, não do `body`).
3. No **Respond to Webhook**, troque **Respond With** para `All Incoming Items`.
4. Execute o workflow e mande uma **lista**:
   ```bash
   curl -X POST http://192.168.1.17:5678/webhook-test/ola \
        -H "Content-Type: application/json" \
        -d '{"nomes":["Ana","Bruno","Carla"]}'
   ```
5. Abra cada node e veja o contador de itens: o Webhook mostra **1 item**; o Split Out, **3 itens**; o Edit Fields, **3 itens**.

**O Edit Fields rodou 3 vezes, e você não escreveu nenhum loop.** É isso que "o n8n trabalha com itens" significa.

> No ZapFlow, cada mensagem do WhatsApp é **um item**. Na Fase 3, quando buscarmos o histórico de um chat no banco, cada mensagem antiga também vira um item.

### Passo 8: Produção e Executions

1. Volte o workflow ao formato do Passo 6, se quiser, ou deixe com o Split Out.
2. **Ative/publique** o workflow (botão no canto superior direito; dependendo da versão, chama **Active** ou **Publish**).
3. Chame a URL de **produção**, sem o `-test`:
   ```bash
   curl -X POST http://192.168.1.17:5678/webhook/ola \
        -H "Content-Type: application/json" \
        -d '{"nomes":["Produção"]}'
   ```
4. Abra a aba **Executions** do workflow. Lá está a execução, com o horário e o status. Clique nela: dá para ver **os dados de cada node**, exatamente como estavam naquela execução.

> 🧠 Agora o workflow responde **sempre**, mesmo com o n8n fechado no navegador. É assim que o ZapFlow vai funcionar: a Evolution chama a URL de produção a cada mensagem, e você acompanha tudo em Executions.

---

## 🔍 Como conferir

- [ ] O `curl` recebeu a resposta com `mensagem`, `nome_maiusculo` e `recebido_em`
- [ ] Com a lista de nomes, o Edit Fields mostrou **3 itens**
- [ ] A URL de produção funciona com o workflow ativo
- [ ] A execução de produção aparece em **Executions**

---

## 🧯 Deu errado?

| Sintoma | Causa provável | Solução |
|---|---|---|
| `{"code":404,"message":"The requested webhook \"POST ola\" is not registered."}` na URL de **teste** | O n8n não estava ouvindo | Clique em **Listen for test event** / **Execute workflow** **antes** do `curl`. Cada clique vale para **uma** chamada |
| O mesmo 404 na URL de **produção** | O workflow não está ativo | Ative/publique o workflow |
| `No Respond to Webhook node found in the workflow` | O Webhook está em `Using 'Respond to Webhook' Node`, mas esse node não existe no workflow | Adicione o Respond to Webhook, ou troque o Respond do Webhook para `Immediately` |
| O `curl` fica parado, sem resposta | O workflow parou antes de chegar ao Respond to Webhook | Veja no editor qual node deu erro |
| A expressão mostra `undefined` ou fica vermelha | O caminho do campo está errado | Lembre que o dado vem dentro de `body`. Prefira **arrastar** o campo do INPUT |
| `body` chega vazio | Faltou o `-H "Content-Type: application/json"` | Inclua o header no `curl` |
| No `cmd` do Windows, o `curl` dá erro de JSON | Aspas simples não funcionam no `cmd` | Rode do notebook, ou use `-d "{\"nome\":\"Maria\"}"` |

---

## 🧪 Desafio

1. **Query string:** chame a URL com `?idioma=en` no final. Onde esse valor aparece no OUTPUT do Webhook? Faça a mensagem sair em inglês quando `idioma` for `en`. (Dica: expressões aceitam o operador ternário do JavaScript: `condição ? "sim" : "não"`.)
2. **Validação:** adicione um node **IF** que verifica se o `nome` está vazio. Se estiver, responda `{"erro": "Mande seu nome"}`. Você vai precisar de **dois** Respond to Webhook, um em cada saída do IF.
3. **Investigar:** mande um `curl` **sem** o campo `nome`. O que acontece com a expressão `toUpperCase()`? Por quê? (Esse tipo de erro vai aparecer no ZapFlow, quando chegar uma mensagem sem texto, como uma foto.)

---

## ❓ Perguntas para fixar

1. O que é um **item** no n8n? O que acontece quando chegam 3 itens num node?
2. O que significa `$json` numa expressão?
3. Por que o nome está em `$json.body.nome`, e não em `$json.nome`?
4. Qual é a diferença entre a URL de **teste** e a de **produção**?
5. Para que serve **fixar os dados** (Pin)?
6. Onde você investiga uma execução de produção que deu erro?

---

## 📝 Diário

Anote em [`docs/aprendizados.md`](../aprendizados.md) o que você descobriu no desafio 3. É uma prévia dos problemas reais do ZapFlow.

Este workflow é de **treino**: não precisa exportar para o repositório. Mas tire um print do workflow com os 3 itens para `docs/imagens/`, porque mostra bem o conceito de itens no README.

➡️ **Próxima fase:** [Fase 2: Conectar o WhatsApp](fase-2-whatsapp.md)
