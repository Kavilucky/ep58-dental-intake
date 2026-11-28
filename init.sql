-- Приемка заявок стоматологии (эпизод 58, пример, не запускался на живом PostgreSQL). Голосовые файлы не хранятся.

CREATE TABLE IF NOT EXISTS leads (
    id          bigserial PRIMARY KEY,
    created_at  timestamptz NOT NULL DEFAULT now(),
    chat_id     bigint   NOT NULL,
    message_id  bigint   NOT NULL,
    name        text     NOT NULL DEFAULT '',
    username    text     NOT NULL DEFAULT '',
    source      text     NOT NULL CHECK (source IN ('text', 'voice')),
    text        text     NOT NULL DEFAULT '',          -- текст пациента или расшифровка
    urgent      boolean  NOT NULL DEFAULT false,
    service     text     NOT NULL DEFAULT '',
    offered     jsonb    NOT NULL DEFAULT '[]',
    phone       text     NOT NULL DEFAULT '',
    status      text     NOT NULL DEFAULT 'new' CHECK (status IN ('new', 'offered', 'booked', 'callback', 'cancelled')),
    slot_id     bigint,
    reminded_at timestamptz,
    UNIQUE (chat_id, message_id)                       -- повторная доставка того же сообщения не создает вторую заявку
);
CREATE INDEX IF NOT EXISTS leads_open_idx ON leads (created_at) WHERE status IN ('new', 'offered', 'callback');
CREATE INDEX IF NOT EXISTS leads_chat_idx ON leads (chat_id, created_at);

CREATE TABLE IF NOT EXISTS slots (
    id          bigserial PRIMARY KEY,
    starts_at   timestamptz NOT NULL,
    doctor      text     NOT NULL DEFAULT '',
    status      text     NOT NULL DEFAULT 'free' CHECK (status IN ('free', 'booked', 'blocked')),
    lead_id     bigint   REFERENCES leads (id),
    booked_at   timestamptz,
    UNIQUE (starts_at, doctor),                        -- одно окно врача заводится один раз
    CHECK ((status = 'booked') = (lead_id IS NOT NULL))
);
CREATE UNIQUE INDEX IF NOT EXISTS slots_one_per_lead ON slots (lead_id) WHERE status = 'booked';
CREATE INDEX IF NOT EXISTS slots_free_idx ON slots (starts_at) WHERE status = 'free';

-- Тестовые окна (выдуманные). Выполните вручную только на тестовой базе:
-- INSERT INTO slots (starts_at, doctor)
-- SELECT (d::date + t) AT TIME ZONE 'Europe/Moscow', 'Врач (пример)'
--   FROM generate_series(current_date + 1, current_date + 6, interval '1 day') d
--  CROSS JOIN (VALUES (time '10:00'), (time '14:00'), (time '18:30')) v(t)
-- ON CONFLICT DO NOTHING;

-- Отменить запись и освободить окно (подставьте номер заявки):
-- UPDATE slots SET status = 'free', lead_id = NULL, booked_at = NULL WHERE lead_id = 0;
-- UPDATE leads SET status = 'cancelled', slot_id = NULL WHERE id = 0;
