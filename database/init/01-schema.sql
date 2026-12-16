-- Esquema do ZapFlow (banco: atendimento). Roda sozinho na criação do banco.

-- Um chat por número de WhatsApp
CREATE TABLE chats (
    id               BIGSERIAL    PRIMARY KEY,
    phone            VARCHAR(20)  NOT NULL UNIQUE,         -- só dígitos, com DDI
    contact_name     TEXT,
    ai_enabled       BOOLEAN      NOT NULL DEFAULT TRUE,   -- FALSE = a IA não responde
    status           VARCHAR(20)  NOT NULL DEFAULT 'open'
                     CHECK (status IN ('open', 'waiting_human', 'closed')),
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    last_message_at  TIMESTAMPTZ
);

-- Todas as mensagens, recebidas e enviadas
CREATE TABLE messages (
    id               BIGSERIAL    PRIMARY KEY,
    chat_id          BIGINT       NOT NULL REFERENCES chats(id) ON DELETE CASCADE,
    direction        VARCHAR(10)  NOT NULL CHECK (direction IN ('inbound', 'outbound')),
    sender           VARCHAR(10)  NOT NULL CHECK (sender    IN ('customer', 'ai', 'human')),
    message_type     VARCHAR(20)  NOT NULL DEFAULT 'text',
    content          TEXT,
    wa_message_id    VARCHAR(100) UNIQUE,                  -- impede gravar a mesma mensagem duas vezes
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_messages_chat_created ON messages (chat_id, created_at);

-- Números atendidos no modo de teste (Configuracao > somente_autorizados)
CREATE TABLE allowed_numbers (
    phone            VARCHAR(20)  PRIMARY KEY,             -- igual ao chats.phone
    name             TEXT,
    created_at       TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- Mantém chats.last_message_at atualizado
CREATE FUNCTION fn_touch_chat() RETURNS TRIGGER AS $$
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

-- Resumo das conversas
CREATE VIEW vw_chats_overview AS
SELECT c.id, c.phone, c.contact_name, c.status, c.ai_enabled,
       COUNT(m.id)                                         AS total_messages,
       COUNT(m.id) FILTER (WHERE m.direction = 'inbound')  AS received,
       COUNT(m.id) FILTER (WHERE m.direction = 'outbound') AS sent,
       c.created_at, c.last_message_at
  FROM chats c
  LEFT JOIN messages m ON m.chat_id = c.id
 GROUP BY c.id;
