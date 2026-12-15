-- Consultas que vamos usar nos nodes "Postgres" do n8n.
-- No n8n, os $1, $2... são preenchidos em "Options > Query Parameters", sempre como lista:
-- {{ [ valor1, valor2 ] }}. Sem os colchetes, o n8n corta os textos em cada vírgula.

-- 1) Criar o chat se não existir, ou atualizar o nome se já existir (UPSERT)
--    Parâmetros: $1 = phone, $2 = contact_name
INSERT INTO chats (phone, contact_name)
VALUES ($1, $2)
ON CONFLICT (phone) DO UPDATE
   SET contact_name = COALESCE(EXCLUDED.contact_name, chats.contact_name),
       updated_at   = NOW()
RETURNING id, phone, ai_enabled, status;

-- 2) Salvar uma mensagem (ignora se o WhatsApp reenviar o mesmo evento)
--    Parâmetros: $1 = chat_id, $2 = direction, $3 = sender, $4 = message_type, $5 = content, $6 = wa_message_id
INSERT INTO messages (chat_id, direction, sender, message_type, content, wa_message_id)
VALUES ($1, $2, $3, $4, $5, $6)
ON CONFLICT (wa_message_id) DO NOTHING
RETURNING id;

-- 3) Últimas 20 mensagens de um chat (contexto para a IA)
--    Parâmetro: $1 = chat_id
SELECT sender, content, created_at
  FROM (SELECT * FROM messages WHERE chat_id = $1 ORDER BY created_at DESC LIMIT 20) t
 ORDER BY created_at;

-- 4) Passar um chat para atendimento humano (a IA para de responder)
UPDATE chats SET ai_enabled = FALSE, status = 'waiting_human' WHERE phone = '5511999998888';

-- 5) Visão geral das conversas
SELECT * FROM vw_chats_overview ORDER BY last_message_at DESC NULLS LAST;
