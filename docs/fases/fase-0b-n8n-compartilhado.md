# Fase 0.5: n8n como serviço compartilhado

> ⏱️ Tempo estimado: 30 minutos
> ⬅️ [Voltar ao roteiro](../roteiro.md) · Pré-requisito: [Fase 0](fase-0-ambiente.md)

## 🎯 Objetivo

Tirar o n8n de dentro do ZapFlow e deixá-lo como um **serviço do servidor**, que qualquer projeto futuro pode usar:

| Antes | Depois |
|---|---|
| Uma stack `zapflow` com **tudo**: n8n, Postgres e Evolution | Stack **`n8n`** (`D:\Server\n8n`): o n8n e o banco interno dele |
| O n8n "pertence" ao ZapFlow | Stack **`zapflow`** (`D:\Server\zapflow-n8n-ia`): só o que é do projeto (Postgres e Evolution) |
| | As duas se falam pela rede compartilhada **`nervos-net`** |

---

## 🧠 Conceitos

### Por que separar?

Pense no n8n como a **cozinha** e em cada projeto como uma **receita**. Não faz sentido construir uma cozinha nova para cada receita. Separando:

- **Ciclo de vida independente:** você pode desligar, atualizar ou apagar o ZapFlow sem derrubar o n8n e as automações de outros projetos, e vice-versa;
- **Uma só interface:** todos os seus workflows ficam num lugar só, em `http://192.168.1.17:5678`;
- **Responsabilidade única:** cada stack cuida de uma coisa só. É um princípio que vale para código, containers e arquitetura de sistemas.

### Redes externas

Até agora, cada stack tinha a **própria rede**, criada automaticamente (`zapflow_default`). Containers de stacks diferentes **não se enxergam**: é isolamento proposital.

Para que o n8n converse com o banco e a Evolution do ZapFlow, criamos uma rede **à parte**, a `nervos-net`, e "plugamos" nela só os containers que precisam conversar:

```
          nervos-net (rede compartilhada)
   ┌──────────────┬────────────────────┬─────────────────────┐
   │              │                    │                     │
  n8n      zapflow-postgres    zapflow-evolution     (próximos projetos)

  n8n-db  → fica SÓ na rede interna da stack n8n (ninguém de fora precisa dele)
```

No `docker-compose.yml`, isso aparece assim:

```yaml
networks:
  nervos-net:
    external: true    # "essa rede já existe, não crie; só conecte"
```

O `external: true` diz ao Compose que a rede é criada **fora** dele, com `docker network create`. Assim nenhuma stack é "dona" da rede, e apagar uma stack não derruba a rede das outras.

### Na rede compartilhada, use o `container_name`

Dentro de uma stack, chamamos o banco pelo nome do **serviço** (`postgres`). Mas imagine dois projetos, cada um com um serviço chamado `postgres`, os dois na `nervos-net`: quando o n8n pedir `postgres`, **qual dos dois** ele vai encontrar?

Por isso, na rede compartilhada, usamos sempre o **`container_name`**, que é único no servidor inteiro:

| Quem | Como acessa |
|---|---|
| n8n → banco do ZapFlow | `zapflow-postgres:5432` |
| n8n → Evolution | `http://zapflow-evolution:8080` |
| n8n → banco interno dele | `n8n-db:5432` (rede interna da stack n8n) |

### Um banco que não precisa de porta

Repare que o `n8n-db` **não tem `ports`**. Só o n8n acessa esse banco, e os dois estão na mesma rede interna. Sem porta publicada, **ninguém de fora do Docker consegue nem tentar** se conectar. É o princípio do **menor privilégio**: só abra o que for realmente necessário.

---

## 🛠️ Passo a passo

> Todos os comandos são no **SSH do servidor** (`cmd`).

### Passo 1: Criar a rede compartilhada

```
docker network create nervos-net
```

Confira:
```
docker network ls
```
Na lista devem aparecer `nervos-net` e `zapflow_default`.

**Por quê primeiro?** As duas stacks declaram a `nervos-net` como `external`. Se ela não existir, o Compose se recusa a subir: `network nervos-net declared as external, but could not be found`.

### Passo 2: Atualizar a stack do ZapFlow

O `docker-compose.yml` do ZapFlow já foi atualizado: ele não tem mais o n8n, e o Postgres e a Evolution agora entram na `nervos-net`. Aplique a mudança:

```
cd /d D:\Server\zapflow-n8n-ia
```

```
docker compose up -d --remove-orphans
```

- O `up -d` compara o que está rodando com o arquivo e **recria só o que mudou** (Postgres e Evolution ganharam uma rede nova);
- O `--remove-orphans` remove containers **órfãos**: os que existiam na stack, mas não estão mais no arquivo. É o caso do `zapflow-n8n`.

**O que esperar:** `Container zapflow-n8n Removed`, e Postgres e Evolution `Recreated` / `Started`.

> 🧠 **Os dados do banco sobrevivem à recriação?** Sim! Recriar um container não apaga o **volume**. É exatamente para isso que os volumes existem.

### Passo 3: Limpar os restos do n8n antigo

O n8n antigo deixou duas coisas para trás: o banco `n8n` dentro do Postgres do ZapFlow e o volume `zapflow_n8n_data`. Como o n8n novo terá **o próprio banco**, esses restos não servem mais.

> ⚠️ Os dois comandos abaixo **apagam dados de forma definitiva**. Aqui só se perde a conta de administrador que você criou no Passo 8 da Fase 0, e você vai criar outra no n8n novo.

```
docker compose exec postgres psql -U zapflow -d atendimento -c "DROP DATABASE n8n;"
```

```
docker volume rm zapflow_n8n_data
```

Confira que sobraram só os volumes certos:
```
docker volume ls
```

**Opcional:** o seu `.env` do ZapFlow ainda tem as variáveis `N8N_...`, que agora não são usadas. Elas não atrapalham, mas, para manter tudo limpo, você pode removê-las. Compare com o modelo: `fc .env.example .env`.

### Passo 4: Configurar a stack do n8n

```
cd /d D:\Server\n8n
```

```
copy .env.example .env
```

Agora, um jeito novo de preencher os segredos: o PowerShell **gera a chave e já grava no `.env`**, sem ela nunca aparecer na tela.

**Senha do banco interno** (16 bytes):
```
powershell -NoProfile -Command "$b = New-Object byte[] 16; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); $k = -join ($b | ForEach-Object { $_.ToString('x2') }); $f = (Resolve-Path .env).Path; [IO.File]::WriteAllText($f, ((Get-Content $f -Raw -Encoding UTF8) -replace 'troque-esta-senha', $k))"
```

**Chave de criptografia** (32 bytes):
```
powershell -NoProfile -Command "$b = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); $k = -join ($b | ForEach-Object { $_.ToString('x2') }); $f = (Resolve-Path .env).Path; [IO.File]::WriteAllText($f, ((Get-Content $f -Raw -Encoding UTF8) -replace 'troque-por-uma-chave-aleatoria', $k))"
```

**O que mudou em relação à Fase 0:**
1. As três primeiras partes são iguais: geram os bytes aleatórios e convertem para hexadecimal (`$k`);
2. `Get-Content ... -replace 'troque-esta-senha', $k`: lê o `.env` e troca o texto de exemplo pela chave gerada;
3. `[IO.File]::WriteAllText`: grava o arquivo de volta em UTF-8. Usamos isso em vez do `Set-Content` porque o `Set-Content` do Windows PowerShell gravaria uma "marca invisível" (BOM) no início do arquivo, que pode confundir o Docker Compose.

Confira que não sobrou nenhum valor de exemplo:
```
findstr /c:"troque" .env
```
Só devem aparecer linhas de **comentário** (começando com `#`).

> 🔒 **Faça uma cópia de segurança da `N8N_ENCRYPTION_KEY`** num lugar seguro, como um gerenciador de senhas. Se o servidor tiver problema e você precisar restaurar um backup do n8n, vai precisar dela.

### Passo 5: Subir o n8n

```
docker compose up -d
```

**Repare:** desta vez **não vai ter download** da imagem do n8n! A imagem `docker.n8n.io/n8nio/n8n:latest` já está no servidor desde a Fase 0. Mudamos o lugar onde o container roda, não o programa. O mesmo vale para o `postgres:16-alpine`.

**O que esperar:** `Network n8n_default Created`, os volumes `n8n_n8n_db_data` e `n8n_n8n_data` criados, `n8n-db Healthy` e `n8n Started`.

### Passo 6: Conferir que as stacks se enxergam

**6.1** Quem está plugado na rede compartilhada?
```
docker network inspect nervos-net --format "{{range .Containers}}{{.Name}} {{end}}"
```
Devem aparecer três nomes: `n8n`, `zapflow-postgres` e `zapflow-evolution`. O `n8n-db` **não** deve aparecer.

**6.2** O n8n consegue falar com a Evolution **pelo nome**?
```
docker exec n8n node -e "fetch('http://zapflow-evolution:8080').then(r => r.text()).then(console.log)"
```
- `docker exec n8n`: roda um comando dentro do container do n8n;
- `node -e "..."`: executa um pequeno código JavaScript (o n8n é feito em Node.js, então o `node` está lá dentro);
- `fetch(...)`: faz uma requisição HTTP para a Evolution, usando o **nome do container**.

A resposta esperada é um JSON de boas-vindas da Evolution, com algo como `"Welcome to the Evolution API"`. Se aparecer, o DNS entre stacks está funcionando ✅.

### Passo 7: Criar a conta no n8n novo

Abra **http://192.168.1.17:5678** no notebook. Como é uma instalação nova, vai aparecer de novo a tela **"Set up owner account"**.

---

## 🔍 Como conferir

- [ ] `docker network ls` mostra a `nervos-net`
- [ ] Na pasta do ZapFlow, `docker compose ps` mostra **só** `zapflow-postgres` e `zapflow-evolution`
- [ ] Na pasta do n8n, `docker compose ps` mostra `n8n-db (healthy)` e `n8n`
- [ ] O `fetch` de dentro do n8n recebe a resposta da Evolution
- [ ] Você criou a conta no n8n novo

---

## 🧯 Deu errado?

| Sintoma | Causa provável | Solução |
|---|---|---|
| `network nervos-net declared as external, but could not be found` | A rede não foi criada | `docker network create nervos-net` |
| `port is already allocated` na 5678 | O `zapflow-n8n` antigo ainda está rodando | Na pasta do ZapFlow: `docker compose up -d --remove-orphans` |
| `database "n8n" does not exist` no `DROP` | Já foi apagado antes | Pode seguir |
| `volume is in use` no `docker volume rm` | O container antigo ainda existe | Confira com `docker ps -a`; remova com `docker rm -f zapflow-n8n` e tente de novo |
| `fetch failed` / `ENOTFOUND zapflow-evolution` | A Evolution não está na `nervos-net` | Confira o Passo 6.1; na pasta do ZapFlow, rode `docker compose up -d` de novo |
| `error getting credentials` | O mesmo problema do SSH da Fase 0 | Veja a tabela "Deu errado?" da [Fase 0](fase-0-ambiente.md) |

---

## 🧪 Desafio

1. **Independência:** na pasta do ZapFlow, rode `docker compose stop`. O n8n continua abrindo no navegador? Depois, `docker compose start`. Agora pense ao contrário: se o **n8n** cair, o que acontece com as mensagens que chegarem no WhatsApp? (Dica: quem avisa o n8n sobre mensagens novas é a Evolution, pelo webhook.)
2. **Isolamento:** tente acessar o banco interno do n8n de dentro da Evolution:
   ```
   docker exec zapflow-evolution node -e "require('dns').lookup('n8n-db', e => console.log(e ? 'nao encontrado' : 'encontrado'))"
   ```
   Por que ele **não** encontra o `n8n-db`?

---

## ❓ Perguntas para fixar

1. Quais são as vantagens de deixar o n8n numa stack separada?
2. O que significa `external: true` numa rede do Compose?
3. Por que usamos `zapflow-postgres` e não `postgres` para o n8n acessar o banco do ZapFlow?
4. Por que o `n8n-db` não tem a seção `ports`?
5. O que o `--remove-orphans` faz?
6. Por que a imagem do n8n não foi baixada de novo?

---

## 📝 Diário

Anote em [`docs/aprendizados.md`](../aprendizados.md) a decisão de separar o n8n e o **porquê**. Decisões de arquitetura com justificativa são ótimas para mostrar em entrevistas.

➡️ **Próxima fase:** [Fase 1: Primeiros passos no n8n](fase-1-primeiros-passos.md)
