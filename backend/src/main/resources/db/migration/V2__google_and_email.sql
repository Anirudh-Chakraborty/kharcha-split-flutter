ALTER TABLE app_user
    ALTER COLUMN password_hash DROP NOT NULL,
    ADD COLUMN google_subject varchar(255) UNIQUE,
    ADD COLUMN email_verified boolean NOT NULL DEFAULT false,
    ADD COLUMN verification_hash varchar(64) UNIQUE,
    ADD COLUMN verification_until timestamptz,
    ADD CHECK (password_hash IS NOT NULL OR google_subject IS NOT NULL),
    ADD CHECK ((verification_hash IS NULL) = (verification_until IS NULL)),
    ADD CHECK (google_subject IS NULL OR email_verified);
