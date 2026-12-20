-- Employee Greeting Application database schema.
-- Applied by the kubernetes db-init-v1 job via a ConfigMap.
CREATE TABLE IF NOT EXISTS greetings (
    id BIGSERIAL PRIMARY KEY,
    name VARCHAR(60) NOT NULL,
    message VARCHAR(160) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Support future queries that filter by creation time. 
CREATE INDEX IF NOT EXISTS idx_greetings_created_at
    ON greetings (created_at DESC);