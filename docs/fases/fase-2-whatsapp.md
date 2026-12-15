# Fase 2: Conectar o WhatsApp

> ⏱️ Tempo estimado: 45 a 60 minutos
> ⬅️ [Voltar ao roteiro](../roteiro.md) · Pré-requisitos: [Fase 0.5](fase-0b-n8n-compartilhado.md) e [Fase 1](fase-1-primeiros-passos.md)

## 🎯 Objetivo

Mandar um "oi" de um celular e **ver a mensagem chegar dentro do n8n**, em JSON, pronta para ser processada nas próximas fases.

```
📱 outro celular ──"oi"──▶ 📱 número do ZapFlow ──▶ Evolution ──webhook──▶ n8n  ✅
```

Nesta fase o n8n **só recebe**. Salvar no banco é a Fase 3, e responder é a Fase 4/5.

---

## 🧠 Conceitos

### Relembrando a Fase 1

| Conceito | O que é |
|---|---|
| **Workflow** | O fluxo inteiro, desenhado na tela |
| **Node** | Cada caixinha do fluxo. Cada uma faz uma tarefa |
| **Trigger** | O node que **inicia** o workflow. Aqui será um **Webhook** |
| **Item** | Cada pacote de dados que passa de um node para o outro. Sempre em **JSON** |
| **Execution** | Cada vez que o workflow roda. Fica registrada, com os dados de entrada e saída de cada node |

### Webhook: "me avise quando acontecer"

Existem duas formas de saber se chegou mensagem nova:

| Forma | Como funciona | Comparação |
|---|---|---|
| **Polling** | O n8n pergunta à Evolution a cada X segundos: "chegou algo?" | Ficar olhando a caixa de correio toda hora |
| **Webhook** | A Evolution **avisa** o n8n no momento em que a mensagem chega | O carteiro tocar a campainha |

Usamos **webhook**: é instantâneo e não desperdiça recursos. Na prática, o node **Webhook** do n8n cria um **endereço HTTP**, e a Evolution faz um `POST` nesse endereço a cada mensagem.

### URL de teste x URL de produção

O node Webhook tem **dois** endereços:

| | URL de **teste** | URL de **produção** |
|---|---|---|
| **Caminho** | `/webhook-test/whatsapp` | `/webhook/whatsapp` |
| **Quando funciona** | Só enquanto você clica em **"Listen for test event"**, e para **uma** requisição | Sempre, depois que o workflow é **ativado/publicado** |
| **Os dados aparecem** | Na tela, na hora, dentro do node | Na aba **Executions** |
| **Para quê** | Construir e testar | Uso real, 24h |

### Qual endereço a Evolution deve usar?

O n8n mostra a URL como `http://192.168.1.17:5678/webhook-test/whatsapp`, porque usa o `N8N_WEBHOOK_URL` do `.env` dele. Mas a Evolution está **dentro** do Docker, na mesma rede `nervos-net` que o n8n. Então, como vimos na Fase 0.5, o caminho certo para ela é o **nome do container**:

```
http://n8n:5678/webhook-test/whatsapp
       └┬┘
        └── container_name do n8n, na nervos-net
```

> O endereço com IP até funcionaria, mas faria a requisição sair do Docker e voltar. Pelo nome é mais direto, e não quebra se o IP do servidor mudar.

### Instância = um número de WhatsApp

Na Evolution, cada número conectado é uma **instância**. A conexão funciona como o **WhatsApp Web**: a Evolution vira um "aparelho conectado" da conta, depois que você lê um QR code no celular.

> ⚠️ Use um **número secundário**. A Evolution é uma conexão não oficial, e existe risco de o número ser bloqueado pelo WhatsApp.

### O evento `messages.upsert`

A Evolution consegue avisar dezenas de tipos de evento: conexão caiu, mensagem lida, contato atualizado... O que nos interessa é o **`MESSAGES_UPSERT`**: **"uma mensagem nova entrou"**. ("Upsert" vem de *update + insert*.)

---

## 🛠️ Passo a passo

### Passo 1: Criar o workflow com o node Webhook

1. No n8n (`http://192.168.1.17:5678`), crie um workflow novo. Dê o nome **`ZapFlow - Receber mensagens`**.
2. Clique em **"Add first step"** (ou no `+`) e procure por **Webhook**.
3. Configure:

| Campo | Valor | Por quê |
|---|---|---|
| **HTTP Method** | `POST` | A Evolution **envia** dados, e envio de dados é `POST` |
| **Path** | `whatsapp` | Vira o final da URL: `/webhook/whatsapp` |
| **Authentication** | `None` | Por enquanto. Na Fase 7 vamos proteger esse endereço |
| **Respond** | `Immediately` | Responde "recebi" à Evolution na hora, sem esperar o workflow terminar |

4. No topo do node, veja as abas **Test URL** e **Production URL**. Repare nos caminhos `/webhook-test/` e `/webhook/`.
5. **Salve** o workflow (Ctrl+S).

### Passo 2: Criar a instância na Evolution

No painel (`http://192.168.1.17:8095/manager`):

1. Clique para criar uma instância nova (botão **"+ Instance"** ou parecido).
2. Preencha:
   - **Name:** `zapflow`
   - **Channel / Integration:** `Baileys` (é a conexão por QR code)
   - **Token:** pode deixar o que for gerado
3. Confirme. A instância aparece com o status **desconectada** (*close*).

> Os nomes dos botões podem variar um pouco conforme a versão do painel. Se não achar algo, me mande um print.

### Passo 3: Conectar o número (QR code)

1. Abra a instância `zapflow` e peça o **QR code**.
2. No **celular secundário**: WhatsApp → **⋮ / Configurações → Aparelhos conectados → Conectar um aparelho**.
3. Leia o QR code.
4. O status da instância muda para **conectada** (*open*).

> ⏱️ O QR code **expira** em menos de um minuto. Se não deu tempo, gere outro.

### Passo 4: Configurar o webhook da instância

Na instância `zapflow`, procure a seção **Webhook** (geralmente em **Events / Eventos**):

| Campo | Valor | Por quê |
|---|---|---|
| **Enabled** | ✅ ligado | |
| **URL** | `http://n8n:5678/webhook-test/whatsapp` | URL de **teste**, pelo nome do container |
| **Webhook by Events** | ❌ desligado | Se ligado, a Evolution coloca o nome do evento no final da URL (`.../whatsapp/messages-upsert`) e o n8n não reconhece |
| **Webhook Base64** | ❌ desligado | Se ligado, mídias (fotos, áudios) viriam embutidas no JSON, deixando-o enorme |
| **Events** | ✅ só `MESSAGES_UPSERT` | Só nos interessa mensagem nova. Menos eventos = menos ruído |

Salve.

### Passo 5: A primeira mensagem 🎉

1. No n8n, abra o node **Webhook** e clique em **"Listen for test event"**. Agora o n8n está **esperando**.
2. De **outro** celular (o seu pessoal, por exemplo), mande **"Oi"** para o número conectado.
3. Em poucos segundos, os dados aparecem no painel **OUTPUT** do node.

> Se nada acontecer em uns 30 segundos, veja a tabela "Deu errado?" no fim da aula.

### Passo 6: Ler o JSON que chegou

No painel OUTPUT, alterne entre as visões **Table**, **JSON** e **Schema**. Procure estes campos (o caminho completo está entre parênteses):

| Campo | Caminho | O que é |
|---|---|---|
| Evento | `body.event` | Deve ser `messages.upsert` |
| Instância | `body.instance` | `zapflow` |
| Quem mandou | `body.data.key.remoteJid` | O número + um sufixo, ex.: `5511999998888@s.whatsapp.net` |
| Fui eu? | `body.data.key.fromMe` | `false` = veio do cliente. `true` = foi enviada **pelo** número conectado |
| ID da mensagem | `body.data.key.id` | O ID único dado pelo WhatsApp. Vai para a coluna `wa_message_id` do banco |
| Nome | `body.data.pushName` | O nome que o cliente usa no WhatsApp |
| Texto | `body.data.message.conversation` | O texto da mensagem |
| Tipo | `body.data.messageType` | `conversation` para texto simples |

Repare que tudo está dentro de **`body`**: o node Webhook entrega a requisição inteira (`headers`, `params`, `query` e `body`), e o que a Evolution mandou fica no `body`.

> 🧠 **Os sufixos do `remoteJid`:**
> - `@s.whatsapp.net`: conversa individual. **É o que queremos**;
> - `@g.us`: mensagem de **grupo**. Vamos ignorar;
> - `@lid`: um identificador novo que o WhatsApp usa em alguns casos, no lugar do número. Nesse caso, o número real costuma vir em outro campo (`remoteJidAlt` ou `senderPn`). Vamos tratar isso na Fase 7.

### Passo 7: Fixar os dados (Pin)

No painel OUTPUT, clique no ícone de **alfinete** (*Pin data*).

**Por quê?** Assim o n8n guarda essa mensagem de exemplo. Na Fase 3, você vai construir os próximos nodes usando esses dados, **sem precisar mandar mensagem a cada teste**.

> Dados fixados só valem para **testes** no editor. Em produção, o workflow sempre usa os dados reais.

### Passo 8: Ir para produção

1. No n8n, **ative/publique** o workflow (botão no canto superior direito; dependendo da versão, chama **Active** ou **Publish**).
2. Na Evolution, troque a URL do webhook para a de **produção**:
   ```
   http://n8n:5678/webhook/whatsapp
   ```
3. Mande outra mensagem.
4. No n8n, abra a aba **Executions** do workflow: deve aparecer uma execução nova, com **sucesso**. Clique nela para ver os dados.

Agora toda mensagem que chegar no número gera uma execução, mesmo com o n8n fechado no navegador.

---

## 🔍 Como conferir

- [ ] A instância `zapflow` está **conectada** na Evolution
- [ ] O "Oi" apareceu no node Webhook pela URL de teste
- [ ] Você encontrou `remoteJid`, `fromMe`, `pushName` e `conversation` no JSON
- [ ] Os dados estão fixados (Pin)
- [ ] Com o workflow ativo, cada mensagem gera uma execução em **Executions**

---

## 🧯 Deu errado?

| Sintoma | Causa provável | Solução |
|---|---|---|
| Nada chega no n8n | O n8n não está "ouvindo", ou a URL está errada | Clique em **Listen for test event** de novo **antes** de mandar a mensagem. Confira a URL: `http://n8n:5678/webhook-test/whatsapp` |
| Nada chega, e a URL usa `localhost` | `localhost` dentro da Evolution é **a própria Evolution** | Use `n8n` (o nome do container) |
| Erro `404` / `webhook is not registered` nos logs da Evolution | URL de teste sem o n8n ouvindo, ou URL de produção com o workflow inativo | Teste: clique em Listen. Produção: ative o workflow |
| A URL termina em `/messages-upsert` | **Webhook by Events** está ligado | Desligue |
| O QR code não conecta | O código expirou | Gere outro e leia rápido |
| Status volta para *close* | O celular ficou sem internet por muito tempo, ou a sessão foi desconectada no celular | Gere um QR novo e conecte de novo |
| O **Path** do Webhook virou `http://n8n:5678/...` e a Test URL ficou duplicada | A URL completa foi colada no campo **Path** | No Path vai **só** `whatsapp`. A URL completa vai **na Evolution** |
| No painel, `MESSAGES_UPSERT` desmarca sozinho ao salvar | O painel (manager) não grava o evento | Configure pela API, com o comando abaixo |
| A API responde `The "zapflow" instance does not exist` | O nome da instância é diferente. **Maiúsculas importam**: `zapflow` ≠ `Zapflow` | Liste as instâncias com o comando abaixo e use o nome exato |

### Falando direto com a API da Evolution

O painel é só um "controle remoto" da API. Quando ele falhar, chame a API de dentro do container. A chave vem da variável de ambiente, então **não aparece na tela** (troque `Zapflow` pelo nome da sua instância):

```
:: Listar instâncias (só nome e status)
docker exec zapflow-evolution node -e "fetch('http://localhost:8080/instance/fetchInstances',{headers:{apikey:process.env.AUTHENTICATION_API_KEY}}).then(r=>r.json()).then(l=>console.log(l.map(i=>({name:i.name,status:i.connectionStatus}))))"

:: Estado da conexão (precisa ser "open")
docker exec zapflow-evolution node -e "fetch('http://localhost:8080/instance/connectionState/Zapflow',{headers:{apikey:process.env.AUTHENTICATION_API_KEY}}).then(r=>r.text()).then(console.log)"

:: Configurar o webhook
docker exec zapflow-evolution node -e "fetch('http://localhost:8080/webhook/set/Zapflow',{method:'POST',headers:{'Content-Type':'application/json',apikey:process.env.AUTHENTICATION_API_KEY},body:JSON.stringify({webhook:{enabled:true,url:'http://n8n:5678/webhook-test/whatsapp',byEvents:false,base64:false,events:['MESSAGES_UPSERT']}})}).then(r=>r.text()).then(console.log)"

:: Conferir o webhook
docker exec zapflow-evolution node -e "fetch('http://localhost:8080/webhook/find/Zapflow',{headers:{apikey:process.env.AUTHENTICATION_API_KEY}}).then(r=>r.text()).then(console.log)"

:: Simular a Evolution chamando o n8n (com o n8n ouvindo)
docker exec zapflow-evolution node -e "fetch('http://n8n:5678/webhook-test/whatsapp',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({teste:'evolution'})}).then(r=>r.text()).then(console.log)"
```

Para ver o que a Evolution está fazendo:
```
docker logs --tail 30 zapflow-evolution
```

---

## 🧪 Desafio

1. **Outros tipos de mensagem:** mande uma **foto** e um **áudio**. Como muda o `messageType`? Onde está a legenda da foto?
2. **`fromMe`:** pelo **próprio** celular conectado, mande uma mensagem para alguém. Ela também gera uma execução? O que aparece em `fromMe`? Por que isso vai ser importante quando o bot começar a responder? (Dica: pense em um bot respondendo às próprias mensagens.)
3. **Grupo:** se o número estiver em algum grupo, veja como chega uma mensagem de grupo. Qual é o sufixo do `remoteJid`?

---

## ❓ Perguntas para fixar

1. Qual é a diferença entre **webhook** e **polling**?
2. Quando usar a URL de **teste** e quando usar a de **produção**?
3. Por que a Evolution chama `http://n8n:5678/...`, e não `http://192.168.1.17:5678/...` nem `http://localhost:5678/...`?
4. Para que serve o campo `fromMe`?
5. Por que desligamos o **Webhook by Events**?
6. Para que serve **fixar os dados** (Pin) de um node?

---

## 📝 Diário

Anote em [`docs/aprendizados.md`](../aprendizados.md) as respostas do desafio, principalmente o que você descobriu sobre `fromMe`. Isso vai ser usado na Fase 3.

**Exporte o workflow** (menu `...` → **Download**) e salve em `workflows/01-receber-mensagens.json`. Tire um print do workflow e do JSON recebido para `docs/imagens/`.

➡️ **Próxima fase:** [Fase 3: Guardar as conversas no banco](fase-3-banco-de-dados.md)
