# Fase 0: Preparando o ambiente

> ⏱️ Tempo estimado: 30 a 45 minutos
> ⬅️ [Voltar ao roteiro](../roteiro.md)

> 🔀 **Nota de arquitetura:** esta aula foi feita com o n8n **dentro** da stack do ZapFlow. Logo depois, decidimos separá-lo para que ele sirva a vários projetos: veja a [Fase 0.5](fase-0b-n8n-compartilhado.md). Os conceitos daqui (imagem, container, volume, rede, portas, `.env`) continuam valendo. **Montando do zero?** Faça os passos desta aula para o ZapFlow (o `docker-compose.yml` atual já não tem o n8n) e depois a Fase 0.5 para subir o n8n.

## 🎯 Objetivo

No final desta fase você vai ter:

- O **n8n** aberto no navegador, com a sua conta de administrador criada;
- O **Postgres** rodando, já com as tabelas `chats` e `messages`;
- A **Evolution API** no ar, pronta para conectar o WhatsApp na Fase 2.

E, mais importante, vai **entender** o que cada peça está fazendo.

---

## 🧠 Conceitos

### Que problema o Docker resolve?

Sem Docker, você teria que instalar Node.js na versão certa, instalar e configurar o Postgres, instalar a Evolution API com as dependências dela... e torcer para que tudo funcionasse igual na máquina de quem clonar seu projeto.

Com Docker, cada programa vem **empacotado com tudo o que precisa** e roda isolado. Funciona igual no seu notebook, no servidor e na máquina de qualquer recrutador.

### Imagem x Container

| | O que é | Comparação |
|---|---|---|
| **Imagem** | O pacote pronto do programa, só leitura. Ex.: `postgres:16-alpine` | A **receita** do bolo |
| **Container** | Uma imagem **rodando**. Você pode ligar, desligar e apagar | O **bolo** feito com a receita |

Da mesma imagem dá para criar vários containers. Apagar um container **não** apaga a imagem.

### Volume: onde os dados sobrevivem

Um container é descartável: se você apagar o container do Postgres, tudo o que estava **dentro** dele some. Para não perder dados, guardamos o que importa num **volume**, uma pasta gerenciada pelo Docker que fica **fora** do container.

```
container zapflow-postgres  ──grava em──▶  volume zapflow_postgres_data   (sobrevive!)
```

### Rede: containers se chamam pelo nome

O Compose cria uma rede privada onde cada serviço é encontrado **pelo nome**. Por isso o n8n acessa o banco em `postgres:5432`, e não em `localhost:5432`.

> ⚠️ Dentro de um container, `localhost` é **o próprio container**, não a sua máquina. Esse é um dos erros mais comuns de quem está começando.

### Portas: a porta de entrada da sua máquina

`"5678:5678"` significa **porta da sua máquina : porta dentro do container**. É isso que permite abrir `http://localhost:5678` no navegador e chegar ao n8n.

### Docker Compose

Em vez de rodar um comando enorme para cada container, descrevemos **todos** num único arquivo, o `docker-compose.yml`, e subimos tudo com um comando só.

### `.env`: segredos fora do código

Senhas e chaves ficam no arquivo `.env`, que **não vai para o GitHub** (está no `.gitignore`). O `docker-compose.yml` só faz referência a elas com `${POSTGRES_PASSWORD}`. Assim o repositório pode ser público sem expor nada.

### Como fica o nosso ambiente

```mermaid
flowchart TB
    subgraph PC["Sua máquina"]
        B([Navegador])
        subgraph NET["Rede zapflow (interna do Docker)"]
            N["zapflow-n8n<br/>:5678"]
            E["zapflow-evolution<br/>:8080"]
            P[("zapflow-postgres<br/>:5432<br/>bancos: atendimento, n8n, evolution")]
        end
        V1[(volume n8n_data)]
        V2[(volume postgres_data)]
        V3[(volume evolution_instances)]
    end
    B -->|localhost:5678| N
    B -->|localhost:8080/manager| E
    N -->|postgres:5432| P
    E -->|postgres:5432| P
    N --- V1
    P --- V2
    E --- V3
```

---

## 🛠️ Passo a passo

### Passo 1: Decidir onde rodar

| Opção | Vantagem | Desvantagem |
|---|---|---|
| **Servidor** (192.168.1.17) | Fica ligado 24h, como um bot de verdade precisa | Você acessa pelo IP, não por `localhost` |
| **Notebook** | Mais simples para começar | O bot para quando o notebook desliga |

> 💡 Rode o `docker compose` **na máquina onde a pasta está de verdade**. Se a pasta está no servidor, abra um terminal no servidor (por SSH, por exemplo) e rode lá, e não no notebook através da pasta compartilhada. Containers lendo arquivos por rede costumam dar problemas de permissão.

Se for usar o servidor, troque `localhost` pelo IP `192.168.1.17` nos endereços desta aula.

### Passo 2: Conferir se o Docker está instalado

```bash
docker --version
```

```bash
docker compose version
```

**Por quê?** O `docker compose` (com espaço) é a versão atual. Se aparecer "command not found", o Docker não está instalado, ou é uma instalação antiga que usa `docker-compose` (com hífen).

> **Usa Podman?** (padrão no Fedora) Os comandos são os mesmos, trocando `docker` por `podman`: `podman compose up -d`.

> 🪟 **Servidor Windows?** Funciona igual. O Docker Desktop roda os containers Linux dentro de uma máquina virtual leve (WSL2), então o `docker-compose.yml` não muda nada. Só os comandos do **terminal** mudam: no `cmd`, por exemplo, `cp` vira `copy`. Para descobrir em qual pasta do disco está um compartilhamento de rede, use `net share`.

### Passo 3: Ler o `docker-compose.yml` antes de rodar

Nunca rode algo que você não entende. Abra o [`docker-compose.yml`](../../docker-compose.yml) e encontre estes pontos:

**No serviço `postgres`:**
- `image: postgres:16-alpine`: qual imagem será baixada (versão 16, numa variante "alpine", que é bem leve);
- `POSTGRES_DB: atendimento`: o banco criado automaticamente, onde ficam **nossos** dados;
- `./database/init:/docker-entrypoint-initdb.d`: liga a nossa pasta `database/init` a uma pasta especial do Postgres. Todo `.sql` que estiver lá é executado **na primeira vez** que o banco é criado. É assim que as tabelas aparecem sozinhas;
- `healthcheck`: o Docker pergunta ao Postgres a cada 5 segundos se ele está pronto para receber conexões.

**No serviço `n8n`:**
- `depends_on: ... condition: service_healthy`: o n8n só liga **depois** que o Postgres responder ao healthcheck;
- `DB_POSTGRESDB_HOST: postgres`: o n8n guarda os próprios dados (workflows, credenciais) no banco `n8n`, acessado pelo **nome do serviço**;
- `N8N_ENCRYPTION_KEY`: a chave que criptografa as credenciais salvas no n8n.

**No serviço `evolution`:**
- `AUTHENTICATION_API_KEY`: a "senha" que qualquer um precisa mandar para usar a API. O n8n vai usar essa chave;
- `CACHE_REDIS_ENABLED: "false"`: desligamos o Redis para simplificar. O cache fica em memória.

**No serviço `adminer`:**
- `profiles: ["tools"]`: ele **só** sobe se você pedir. É uma ferramenta opcional para ver o banco pelo navegador.

### Passo 4: Criar o `.env`

```bash
cp .env.example .env
```

> 🪟 No `cmd` do Windows: `copy .env.example .env`

Agora gere valores aleatórios para as chaves. Rode cada comando e cole o resultado no `.env`:

```bash
openssl rand -hex 32
```
↳ use em `N8N_ENCRYPTION_KEY`

```bash
openssl rand -hex 24
```
↳ use em `EVOLUTION_API_KEY`, e invente uma senha forte para `POSTGRES_PASSWORD`.

**Por quê?** Valores aleatórios longos são impossíveis de adivinhar.

> 🪟 O Windows não tem `openssl`. Duas saídas: gere as chaves numa máquina Linux (ex.: o notebook) e cole no `.env`, ou use o PowerShell:
> ```powershell
> $b = New-Object byte[] 32; [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b); ($b | % { $_.ToString('x2') }) -join ''
> ```

> ⚠️ **Guarde a `N8N_ENCRYPTION_KEY`.** Se você trocar ou perder essa chave depois de criar credenciais no n8n, ele não consegue mais lê-las e você terá que cadastrar tudo de novo.

### Passo 5: Subir os containers

```bash
docker compose up -d
```

- `up`: cria e liga tudo o que está no `docker-compose.yml`;
- `-d` (*detached*): roda em segundo plano e devolve o terminal para você.

**O que acontece, em ordem:**
1. O Docker **baixa as imagens** (só na primeira vez, e pode demorar alguns minutos);
2. Cria a **rede** `zapflow_default` e os **volumes**;
3. Liga o **Postgres**, que, como o volume está vazio, roda `00-databases.sql` e `01-schema.sql`;
4. Espera o **healthcheck** do Postgres ficar verde;
5. Liga o **n8n** e a **Evolution**.

### Passo 6: Ver se está tudo de pé

```bash
docker compose ps
```

Os três serviços devem aparecer com status `running` (o Postgres com `healthy`).

Para ver o que um serviço está "falando":

```bash
docker compose logs -f n8n
```

O `-f` (*follow*) fica mostrando os logs ao vivo. Espere aparecer `Editor is now accessible via: http://localhost:5678`. Para sair, aperte **Ctrl+C**: isso só fecha os logs, **não** desliga o container.

### Passo 7: Entrar no banco e ver as tabelas

```bash
docker compose exec postgres psql -U zapflow -d atendimento
```

- `exec postgres`: executa um comando **dentro** do container `postgres`;
- `psql`: o cliente de linha de comando do Postgres;
- `-U zapflow -d atendimento`: entra com o usuário `zapflow` no banco `atendimento`.

Dentro do `psql`, experimente:

| Comando | O que mostra |
|---|---|
| `\l` | Todos os bancos. Devem existir `atendimento`, `n8n` e `evolution` |
| `\dt` | As tabelas do banco atual: `chats` e `messages` |
| `\d chats` | As colunas da tabela `chats` |
| `\dv` | As views: `vw_chats_overview` |
| `\q` | Sair |

### Passo 8: Abrir o n8n

Acesse **http://localhost:5678** e crie a conta de **owner** (administrador). Ela fica só no seu n8n, não é uma conta online.

Faça um tour pelo menu lateral e descubra para que serve cada área:
- **Overview / Workflows**: a lista das suas automações;
- **Credentials**: onde ficarão as chaves do Postgres e da IA;
- **Executions**: o histórico de tudo o que rodou. Vai ser sua principal ferramenta de depuração.

### Passo 9: Abrir a Evolution API

Acesse **http://localhost:8080/manager** e entre usando a `EVOLUTION_API_KEY` do seu `.env`.

**Ainda não conecte o WhatsApp.** Isso fica para a Fase 2. Por enquanto, basta ver que o painel abre.

---

## 🔍 Como conferir

- [ ] `docker compose ps` mostra 3 serviços rodando
- [ ] `\dt` no `psql` lista `chats` e `messages`
- [ ] O n8n abre em `:5678` e você está logado
- [ ] O painel da Evolution abre em `:8080/manager`

---

## 🧯 Deu errado?

| Sintoma | Causa provável | Solução |
|---|---|---|
| `port is already allocated` | Outro programa já usa essa porta (ex.: um Postgres instalado na máquina, na 5432) | Descubra antes com `netstat -ano` (Windows) ou `ss -tlnp` (Linux). Para a Evolution e o Adminer, troque `EVOLUTION_PORT` / `ADMINER_PORT` no `.env`; para os outros, troque **o número da esquerda** no `docker-compose.yml`, ex.: `"5433:5432"` |
| `variable is not set` | O `.env` não existe ou você está em outra pasta | Rode os comandos na pasta do projeto e confira se o `.env` existe |
| As tabelas não aparecem | Os scripts de `database/init` **só rodam quando o volume é criado**. Se o volume já existia, foram pulados | Para recomeçar do zero: `docker compose down -v` e depois `up -d` de novo. ⚠️ O `-v` **apaga todos os dados** |
| O n8n fica reiniciando | Senha do banco errada, ou a `N8N_ENCRYPTION_KEY` mudou depois da primeira subida | Leia `docker compose logs n8n`. A causa quase sempre está nas últimas linhas |
| `error getting credentials ... A sessão de logon especificada não existe` (Windows, via **SSH**) | O Docker Desktop tenta usar o Gerenciador de Credenciais do Windows, que só funciona numa sessão com tela. Mesmo sem `credsStore`, o Docker procura o cofre sozinho se o `config.json` não tiver nenhum login configurado | Em `%USERPROFILE%\.docker\config.json`: remova a linha `"credsStore"` **e** troque `"auths": {}` por `"auths": { "https://index.docker.io/v1/": {} }`. Ou rode `docker compose pull` uma vez pela tela do servidor |
| `timeout awaiting response headers` durante o download | Instabilidade na conexão ou no registro de imagens | Rode o `up -d` de novo: as camadas já baixadas são reaproveitadas. Se insistir, troque a imagem do n8n para `n8nio/n8n` (a mesma imagem, hospedada no Docker Hub) |
| `permission denied` em `/docker-entrypoint-initdb.d` (Fedora com Podman) | O SELinux bloqueia o container de ler a pasta | Adicione `,z` ao final da montagem: `./database/init:/docker-entrypoint-initdb.d:ro,z` |

---

## 🧪 Desafio

1. **Teste a persistência.** Rode `docker compose stop n8n`, atualize o navegador (vai dar erro) e depois `docker compose start n8n`. Sua conta continua lá? **Por quê?**
2. **Investigue os volumes.** Rode `docker volume ls` e encontre os volumes do ZapFlow. Qual é a diferença entre `docker compose down` e `docker compose down -v`? (Responda no diário. **Não** rode o `-v`, a menos que queira recomeçar.)
3. **Mexa no banco na mão.** Dentro do `psql`, crie um chat de teste:
   ```sql
   INSERT INTO chats (phone, contact_name) VALUES ('5511912345678', 'Teste');
   SELECT * FROM vw_chats_overview;
   ```
   Depois tente inserir o **mesmo telefone** de novo. O que acontece, e qual linha do `01-schema.sql` causou isso?

---

## ❓ Perguntas para fixar

1. Qual é a diferença entre **imagem** e **container**?
2. Por que o n8n acessa o banco por `postgres` e não por `localhost`?
3. O que significa `"5678:5678"`? E o que mudaria com `"9000:5678"`?
4. Se o container do n8n for apagado, seus workflows somem? Onde eles estão guardados?
5. Por que o `.env` não vai para o GitHub, mas o `.env.example` vai?
6. Por que os arquivos de `database/init` não rodam de novo quando você reinicia o Postgres?

---

## 📝 Diário

Anote em [`docs/aprendizados.md`](../aprendizados.md):
- As respostas do desafio;
- Qualquer erro que apareceu e como você resolveu (isso vale ouro na hora de contar o projeto numa entrevista!).

---

## 📌 Cola de comandos

| Comando | O que faz |
|---|---|
| `docker compose up -d` | Cria e liga tudo |
| `docker compose ps` | Mostra o status dos serviços |
| `docker compose logs -f <serviço>` | Mostra os logs ao vivo |
| `docker compose stop` / `start` | Desliga / liga, sem apagar nada |
| `docker compose down` | Apaga os containers (os volumes ficam) |
| `docker compose down -v` | Apaga containers **e volumes** (⚠️ perde os dados) |
| `docker compose exec <serviço> <comando>` | Roda um comando dentro do container |
| `docker compose pull` | Baixa versões novas das imagens |

➡️ **Próxima fase:** [Fase 0.5: n8n como serviço compartilhado](fase-0b-n8n-compartilhado.md)
