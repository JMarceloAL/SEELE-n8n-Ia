-- Executado automaticamente pelo Postgres na primeira inicialização.
-- O banco "atendimento" já é criado pela variável POSTGRES_DB.
-- Aqui criamos o banco interno da Evolution API, separado dos nossos dados.
-- (O n8n tem o próprio banco, na stack compartilhada em ../n8n.)

CREATE DATABASE evolution;  -- sessão do WhatsApp e dados internos da Evolution API
