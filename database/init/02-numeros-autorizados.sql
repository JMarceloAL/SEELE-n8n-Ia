-- =====================================================================
-- Números autorizados (Fase 5)
--
-- A IA só responde a quem está nesta tabela. Quem não está continua tendo
-- as mensagens gravadas, mas não recebe resposta.
--
-- Banco novo:         este arquivo roda sozinho, depois do 01-schema.sql.
-- Banco já existente: rode uma vez (a pasta init só roda na criação do volume):
--   docker exec zapflow-postgres psql -U zapflow -d atendimento -f /docker-entrypoint-initdb.d/02-numeros-autorizados.sql
-- =====================================================================

CREATE TABLE IF NOT EXISTS allowed_numbers (
    phone       VARCHAR(20)  PRIMARY KEY,               -- igual ao chats.phone (só dígitos, com DDI)
    name        TEXT,                                   -- para você saber de quem é o número
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE allowed_numbers IS 'Números para os quais a IA pode responder';
