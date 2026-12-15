-- =====================================================================
-- Esquema da aplicação (banco: atendimento)
--
-- chats     -> uma linha por cliente (número de telefone)
-- messages  -> todas as mensagens de cada chat (recebidas e enviadas)
-- =====================================================================

-- ---------------------------------------------------------------------
-- CHATS: um registro por número de WhatsApp
-- ---------------------------------------------------------------------
CREATE TABLE chats (
    id               BIGSERIAL    PRIMARY KEY,
    phone            VARCHAR(20)  NOT NULL UNIQUE,      -- ex.: 5511999998888 (só dígitos, com DDI)
    contact_name     TEXT,                              -- nome que aparece no WhatsApp (pushName)
    ai_enabled       BOOLEAN      NOT NULL DEFAULT TRUE,-- FALSE = um humano assumiu, a IA não responde
    status           VARCHAR(20)  NOT NULL DEFAULT 'open'
                     CHECK (status IN ('open', 'waiting_human', 'closed')),
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    last_message_at  TIMESTAMPTZ
);

COMMENT ON TABLE  chats            IS 'Um chat por número de telefone do cliente';
COMMENT ON COLUMN chats.ai_enabled IS 'Se FALSE, o workflow salva a mensagem mas não chama a IA (atendimento humano)';

-- ---------------------------------------------------------------------
-- MESSAGES: histórico completo de cada chat
-- ---------------------------------------------------------------------
CREATE TABLE messages (
    id               BIGSERIAL    PRIMARY KEY,
    chat_id          BIGINT       NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
    direction        VARCHAR(10)  NOT NULL CHECK (direction IN ('inbound', 'outbound')),
    sender           VARCHAR(10)  NOT NULL CHECK (sender    IN ('customer', 'ai', 'human')),
    message_type     VARCHAR(20)  NOT NULL DEFAULT 'text',  -- text, image, audio, document...
    content          TEXT,                                   -- texto da mensagem (ou legenda)
    wa_message_id    VARCHAR(100) UNIQUE,                    -- id do WhatsApp: evita salvar duplicada
    raw_payload      JSONB,                                  -- payload original (útil para depurar)
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- Buscar o histórico de um chat em ordem é a consulta mais comum
CREATE INDEX idx_messages_chat_created ON messages (chat_id, created_at);

-- ---------------------------------------------------------------------
-- Trigger: mantém chats.last_message_at / updated_at sempre atualizados
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_touch_chat() RETURNS TRIGGER AS $$
BEGIN
    UPDATE chats
       SET last_message_at = NEW.created_at,
           updated_at      = NOW()
     WHERE id = NEW.chat_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_messages_touch_chat
AFTER INSERT ON messages
FOR EACH ROW EXECUTE FUNCTION fn_touch_chat();

-- ---------------------------------------------------------------------
-- View: visão geral das conversas (bom para dashboards e para o README)
-- ---------------------------------------------------------------------
CREATE VIEW vw_chats_overview AS
SELECT c.id,
       c.phone,
       c.contact_name,
       c.status,
       c.ai_enabled,
       COUNT(m.id)                                         AS total_messages,
       COUNT(m.id) FILTER (WHERE m.direction = 'inbound')  AS received,
       COUNT(m.id) FILTER (WHERE m.direction = 'outbound') AS sent,
       c.created_at,
       c.last_message_at
  FROM chats c
  LEFT JOIN messages m ON m.chat_id = c.id
 GROUP BY c.id;
