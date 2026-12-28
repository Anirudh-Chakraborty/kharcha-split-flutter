CREATE TABLE ledger_group (
    id uuid PRIMARY KEY,
    name varchar(100) NOT NULL CHECK (btrim(name) <> ''),
    creator_id uuid NOT NULL REFERENCES app_user,
    created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE group_member (
    group_id uuid REFERENCES ledger_group,
    user_id uuid REFERENCES app_user,
    joined_at timestamptz NOT NULL DEFAULT now(),
    left_at timestamptz CHECK (left_at >= joined_at),
    PRIMARY KEY (group_id, user_id)
);
ALTER TABLE ledger_group ADD FOREIGN KEY (id, creator_id)
    REFERENCES group_member DEFERRABLE INITIALLY DEFERRED;
CREATE INDEX member_groups ON group_member(user_id, group_id) WHERE left_at IS NULL;

CREATE TABLE group_invitation (
    id uuid PRIMARY KEY,
    group_id uuid NOT NULL,
    issuer_id uuid NOT NULL,
    code_hash varchar(64) NOT NULL UNIQUE,
    created_at timestamptz NOT NULL DEFAULT now(),
    revoked_at timestamptz CHECK (revoked_at >= created_at),
    FOREIGN KEY (group_id, issuer_id) REFERENCES group_member
);
CREATE TABLE shared_bill (
    id uuid PRIMARY KEY,
    group_id uuid NOT NULL,
    creator_id uuid NOT NULL,
    payer_id uuid NOT NULL,
    amount_paise bigint NOT NULL CHECK (amount_paise > 0),
    description varchar(255) NOT NULL CHECK (btrim(description) <> ''),
    bill_date date NOT NULL,
    merchant varchar(150),
    payment_mode varchar(50),
    note text,
    split_method text NOT NULL CHECK (split_method IN ('EQUAL','PERCENTAGE')),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    deleted_at timestamptz,
    UNIQUE (group_id, id),
    FOREIGN KEY (group_id, creator_id) REFERENCES group_member,
    FOREIGN KEY (group_id, payer_id) REFERENCES group_member
);
CREATE INDEX bills_paid ON shared_bill(payer_id, group_id) WHERE deleted_at IS NULL;
CREATE TABLE bill_share (
    group_id uuid NOT NULL,
    bill_id uuid NOT NULL,
    user_id uuid NOT NULL,
    amount_paise bigint NOT NULL CHECK (amount_paise >= 0),
    percentage numeric CHECK (percentage BETWEEN 0 AND 100),
    PRIMARY KEY (bill_id, user_id),
    FOREIGN KEY (group_id, bill_id) REFERENCES shared_bill(group_id, id),
    FOREIGN KEY (group_id, user_id) REFERENCES group_member
);
CREATE INDEX participant_shares ON bill_share(user_id, group_id);
CREATE TABLE bill_revision (
    bill_id uuid REFERENCES shared_bill,
    version bigint CHECK (version > 0),
    actor_id uuid NOT NULL REFERENCES app_user,
    recorded_at timestamptz NOT NULL DEFAULT now(),
    snapshot jsonb NOT NULL,
    PRIMARY KEY (bill_id, version)
);
CREATE TABLE settlement_request (
    id uuid PRIMARY KEY,
    group_id uuid NOT NULL,
    payer_id uuid NOT NULL,
    receiver_id uuid NOT NULL CHECK (receiver_id <> payer_id),
    amount_paise bigint NOT NULL CHECK (amount_paise > 0),
    status text NOT NULL DEFAULT 'PENDING'
        CHECK (status IN ('PENDING','CONFIRMED','REJECTED','CANCELLED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    resolved_at timestamptz CHECK (resolved_at >= created_at),
    reason text,
    CHECK ((status = 'PENDING') = (resolved_at IS NULL)),
    FOREIGN KEY (group_id, payer_id) REFERENCES group_member,
    FOREIGN KEY (group_id, receiver_id) REFERENCES group_member
);
CREATE INDEX sent_payments ON settlement_request(payer_id, status, group_id);
CREATE INDEX received_payments ON settlement_request(receiver_id, status, group_id);

CREATE TABLE notification (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES app_user,
    group_id uuid NOT NULL,
    event_type text NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    read_at timestamptz,
    FOREIGN KEY (group_id, user_id) REFERENCES group_member
);
CREATE INDEX inbox ON notification(user_id, created_at DESC);
CREATE TABLE device_token (
    token text PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES app_user,
    updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX user_devices ON device_token(user_id);
CREATE TABLE idempotency_record (
    user_id uuid REFERENCES app_user,
    operation_key varchar(128),
    request_hash varchar(64) NOT NULL,
    resource_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, operation_key)
);
