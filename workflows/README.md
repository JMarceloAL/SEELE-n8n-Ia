# Workflows

Os workflows do n8n exportados em JSON ficam aqui, um arquivo por workflow.

| Arquivo | Descrição | Fase |
|---|---|---|
| [01-receber-mensagens.json](01-receber-mensagens.json) | Recebe as mensagens da Evolution, extrai os dados importantes, descarta grupos e mensagens do próprio número, grava o chat e a mensagem no PostgreSQL, gera a resposta com o Gemini (com memória por conversa), envia pelo WhatsApp só para números autorizados e grava a resposta | 2 a 5 |

## Exportar

**Pela interface:** abra o workflow → menu `...` → **Download**.

**Pela linha de comando:** o n8n roda na stack compartilhada (`../n8n`), que tem a pasta `backup` montada em `/backup`. Exporte para lá e copie os arquivos do ZapFlow para esta pasta:

```bash
docker exec n8n n8n export:workflow --all --separate --pretty --output=/backup/workflows/
```

> ⚠️ **Antes de exportar, remova os dados fixados (Pin data).** Eles vão junto no arquivo e podem conter telefones e mensagens reais.

## Importar

**Pela interface:** em um workflow vazio → menu `...` → **Import from File**.

**Pela linha de comando:** copie os arquivos para `../n8n/backup/import/` e rode:

```bash
docker exec n8n n8n import:workflow --separate --input=/backup/import/
```

> As credenciais **não** são exportadas junto com o workflow. Depois de importar, selecione as credenciais em cada node (Postgres, Gemini etc.).
