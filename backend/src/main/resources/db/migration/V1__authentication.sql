CREATE TABLE app_user (
    id uuid PRIMARY KEY,
    email varchar(254) NOT NULL UNIQUE CHECK (email = lower(trim(email))),
    full_name varchar(100) NOT NULL,
    password_hash varchar(255) NOT NULL,
    session_id uuid,
    refresh_hash varchar(64) UNIQUE,
    refresh_until timestamptz,
    reset_hash varchar(64) UNIQUE,
    reset_until timestamptz,
    CHECK ((refresh_hash IS NULL) = (refresh_until IS NULL)),
    CHECK ((session_id IS NULL) = (refresh_hash IS NULL)),
    CHECK ((reset_hash IS NULL) = (reset_until IS NULL))
);
