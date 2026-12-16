-- Consultas para o dia a dia. Troque o 0 pelo id do chat (consulta 1).
-- Para abrir o banco: docker exec -it zapflow-postgres psql -U zapflow -d atendimento

-- 1) Ver as conversas, das mais recentes para as mais antigas
SELECT id, contact_name, phone, ai_enabled, total_messages, last_message_at
  FROM vw_chats_overview ORDER BY last_message_at DESC NULLS LAST;

-- 2) Ler uma conversa
SELECT created_at, sender, content FROM messages WHERE chat_id = 0 ORDER BY created_at;

-- 3) Pausar a IA em uma conversa (uma pessoa assume)
UPDATE chats SET ai_enabled = FALSE, status = 'waiting_human' WHERE id = 0;

-- 4) Devolver a conversa para a IA
UPDATE chats SET ai_enabled = TRUE, status = 'open' WHERE id = 0;

-- 5) Modo de teste: autorizar quem já mandou mensagem
INSERT INTO allowed_numbers (phone, name)
SELECT phone, contact_name FROM chats WHERE id = 0
ON CONFLICT (phone) DO NOTHING;

-- 6) Modo de teste: tirar a autorização
DELETE FROM allowed_numbers WHERE phone = (SELECT phone FROM chats WHERE id = 0);

-- 7) Apagar todos os dados de um cliente, a pedido dele (LGPD). Não dá para desfazer.
BEGIN;
DELETE FROM n8n_chat_histories WHERE session_id = '0';
DELETE FROM allowed_numbers WHERE phone = (SELECT phone FROM chats WHERE id = 0);
DELETE FROM chats WHERE id = 0;
COMMIT;
