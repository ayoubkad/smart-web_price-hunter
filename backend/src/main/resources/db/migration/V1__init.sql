
CREATE TABLE watches
(
    id                       BIGSERIAL PRIMARY KEY,
    name                     VARCHAR(150) NOT NULL,
    target_url               TEXT         NOT NULL,
    source_type              VARCHAR(16)  NOT NULL DEFAULT 'HTML',
    selector                 VARCHAR(255) NOT NULL,
    rule_type                VARCHAR(32)  NOT NULL,
    rule_config              JSONB        NOT NULL DEFAULT '{}'::jsonb,
    notification_channel     VARCHAR(20)  NOT NULL,
    status                   VARCHAR(24)  NOT NULL DEFAULT 'ACTIVE',
    check_interval_sec       INT          NOT NULL DEFAULT 300,
    cooldown_sec             INT          NOT NULL DEFAULT 3600,
    consecutive_failures     INT          NOT NULL DEFAULT 0,
    max_consecutive_failures INT          NOT NULL DEFAULT 5,
    last_etag                VARCHAR(255),
    baseline_reset_at        TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    last_checked_at          TIMESTAMPTZ,
    next_check_at            TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    last_alerted_at          TIMESTAMPTZ,
    created_at               TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at               TIMESTAMPTZ  NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_watches_source_type CHECK (
        source_type IN ('HTML', 'JSON')
        ),
    CONSTRAINT chk_watches_rule_type CHECK (
        rule_type IN ('PRICE_BELOW', 'PRICE_DROP_PERCENT', 'KEYWORD_APPEARED', 'TEXT_CHANGED')
        ),
    CONSTRAINT chk_watches_channel CHECK (
        notification_channel IN ('DISCORD', 'TELEGRAM')
        ),
    CONSTRAINT chk_watches_status CHECK (
        status IN ('ACTIVE', 'PAUSED', 'BACKOFF', 'AUTO_DISABLED')
        ),
    CONSTRAINT chk_watches_intervals CHECK (
        check_interval_sec BETWEEN 60 AND 86400
            AND cooldown_sec BETWEEN 0 AND 604800
            AND consecutive_failures >= 0
            AND max_consecutive_failures BETWEEN 1 AND 20
        )
);

CREATE TABLE snapshots
(
    id            BIGSERIAL PRIMARY KEY,
    watch_id      BIGINT      NOT NULL REFERENCES watches (id) ON DELETE CASCADE,
    fetch_status  VARCHAR(24) NOT NULL,
    http_status   INT,
    raw_value     VARCHAR(1000),
    numeric_value NUMERIC(12, 2),
    content_hash  CHAR(64),
    error_message TEXT,
    duration_ms   INT         NOT NULL DEFAULT 0,
    checked_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT chk_snapshots_fetch_status CHECK (
        fetch_status IN ('SUCCESS', 'NOT_MODIFIED', 'HTTP_ERROR', 'PARSE_ERROR', 'NETWORK_ERROR', 'SSRF_BLOCKED')
        ),
    CONSTRAINT chk_snapshots_duration CHECK (
        duration_ms >= 0
        ),
    CONSTRAINT chk_snapshots_numeric_non_negative CHECK (
        numeric_value IS NULL OR numeric_value >= 0
        )
);

CREATE TABLE alerts
(
    id              BIGSERIAL PRIMARY KEY,
    watch_id        BIGINT      NOT NULL REFERENCES watches (id) ON DELETE CASCADE,
    snapshot_id     BIGINT      NOT NULL REFERENCES snapshots (id) ON DELETE CASCADE,
    rule_type       VARCHAR(32) NOT NULL,
    channel         VARCHAR(20) NOT NULL,
    delivery_status VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    message         TEXT        NOT NULL,
    error_message   TEXT,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    sent_at         TIMESTAMPTZ,

    CONSTRAINT chk_alerts_rule_type CHECK (
        rule_type IN ('PRICE_BELOW', 'PRICE_DROP_PERCENT', 'KEYWORD_APPEARED', 'TEXT_CHANGED')
        ),
    CONSTRAINT chk_alerts_channel CHECK (
        channel IN ('DISCORD', 'TELEGRAM')
        ),
    CONSTRAINT chk_alerts_delivery_status CHECK (
        delivery_status IN ('PENDING', 'SENT', 'FAILED')
        ),
    CONSTRAINT chk_alerts_sent_consistency CHECK (
        (delivery_status = 'SENT' AND sent_at IS NOT NULL)
            OR (delivery_status <> 'SENT' AND sent_at IS NULL)
        )
);

-- Requête chaude du scheduler (filtre les watches PAUSED et AUTO_DISABLED)
CREATE INDEX idx_watches_due_poll
    ON watches (next_check_at ASC) WHERE status IN ('ACTIVE', 'BACKOFF');

-- Historique paginé des snapshots par watch
CREATE INDEX idx_snapshots_watch_checked_desc
    ON snapshots (watch_id, checked_at DESC);

-- Recherche ultra-rapide du dernier snapshot SUCCESS (filtré en requête par checked_at >= baseline_reset_at)
CREATE INDEX idx_snapshots_watch_last_success
    ON snapshots (watch_id, checked_at DESC) WHERE fetch_status = 'SUCCESS';

-- Historique paginé des alertes par watch
CREATE INDEX idx_alerts_watch_created_desc
    ON alerts (watch_id, created_at DESC);