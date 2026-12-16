# 🧭 Roteiro de aprendizado do ZapFlow

A ideia deste projeto é **construir e aprender ao mesmo tempo**. Por isso, cada fase é uma **aula**: primeiro você entende o conceito, depois faz, e por fim confere se aprendeu.

## O que vamos construir

Um **assistente de filmes no WhatsApp**, ligado ao nosso servidor **Jellyfin**. No final, uma pessoa autorizada poderá:

- perguntar **quais filmes tem** ("tem Interestelar?");
- pedir **sugestões** entre os filmes do catálogo ("me indica uma comédia");
- **pedir um filme** que ainda não está lá.

Os pedidos ficam no banco, e quem cuida do servidor vê a lista dos filmes mais pedidos.

**Fora do escopo:** baixar filmes automaticamente e deixar a IA alterar ou apagar algo no Jellyfin. Ela só consulta o catálogo.

As fases 0 a 5 montam a base, que serve para qualquer atendimento. Na Fase 6, ela vira o assistente do Jellyfin.

## Como cada aula funciona

Todas as aulas em [`docs/fases/`](fases/) seguem o mesmo formato:

| Seção | Para quê |
|---|---|
| 🎯 **Objetivo** | O que vai estar funcionando no final |
| 🧠 **Conceitos** | A teoria mínima, explicada em linguagem simples, antes de pôr a mão na massa |
| 🛠️ **Passo a passo** | Cada passo traz o **"por quê"**, não só o comando |
| 🔍 **Como conferir** | Como ter certeza de que deu certo |
| 🧯 **Deu errado?** | Erros comuns e como resolver |
| 🧪 **Desafio** | Um exercício pequeno para fixar, sem resposta pronta |
| ❓ **Perguntas para fixar** | Se você souber responder, entendeu a fase |
| 📝 **Diário** | O que anotar em [`docs/aprendizados.md`](aprendizados.md) |

> **Regra de ouro:** não copie e cole sem entender. Se um passo não fez sentido, pare e pergunte antes de seguir.

## As fases

Cada fase entrega um pedaço funcionando e ensina algo novo. Elas são escritas uma de cada vez, conforme o projeto avança.

| Fase | O que você constrói | O que você aprende | Aula |
|---|---|---|---|
| **0. Ambiente** | n8n, Postgres e Evolution rodando | Docker: imagem, container, volume, rede, Compose, `.env` | [fase-0-ambiente.md](fases/fase-0-ambiente.md) |
| **0.5. n8n compartilhado** | n8n numa stack própria, servindo vários projetos | Separar responsabilidades, redes externas, DNS por `container_name`, migração | [fase-0b-n8n-compartilhado.md](fases/fase-0b-n8n-compartilhado.md) |
| **1. Primeiros passos no n8n** | Workflow "Olá mundo" com webhook | Trigger, node, **itens**, expressões `{{ }}`, execuções, teste x produção | [fase-1-primeiros-passos.md](fases/fase-1-primeiros-passos.md) |
| **2. Conectar o WhatsApp** | Mensagem real chegando no n8n | Webhooks entre serviços, ler um payload JSON, rede interna do Docker | [fase-2-whatsapp.md](fases/fase-2-whatsapp.md) |
| **3. Guardar no banco** | Chats e mensagens salvos no Postgres | Credenciais, SQL com parâmetros, UPSERT, idempotência | [fase-3-banco-de-dados.md](fases/fase-3-banco-de-dados.md) |
| **4. Responder com IA** | IA gerando respostas com memória | Nodes de IA (Agent, Chat Model, Memory), prompt de sistema, custo por token | [fase-4-responder-com-ia.md](fases/fase-4-responder-com-ia.md) |
| **5. Fechar o ciclo** | Resposta chegando no WhatsApp, só para números autorizados | Consumir APIs REST com o node HTTP Request, autenticação por header, lista de permissões, migração de banco | [fase-5-fechar-o-ciclo.md](fases/fase-5-fechar-o-ciclo.md) |
| **6. Assistente do Jellyfin** | IA que consulta o catálogo, sugere filmes e registra pedidos | Ferramentas (tools) para agentes, API do Jellyfin, nova tabela no banco, menor privilégio | _em breve_ |
| **7. Robustez** | Bot que não quebra fácil e permite atendimento humano | Tratamento de erros, sub-workflows, autenticação do webhook | _em breve_ |
| **8. Portfólio** | README final, prints e demonstração | Documentar e apresentar um projeto técnico | _em breve_ |

## Ao terminar cada fase

1. Responda às **perguntas para fixar** da aula, sem consultar.
2. Anote no [diário de aprendizados](aprendizados.md) o que aprendeu e o que deu errado.
3. Exporte o workflow (a partir da Fase 1) para `workflows/`.
4. Tire um print e salve em `docs/imagens/`.
5. Marque a fase como concluída no README e faça um commit.
