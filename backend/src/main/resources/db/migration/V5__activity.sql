ALTER TABLE app_user ADD COLUMN push_enabled boolean NOT NULL DEFAULT false;
ALTER TABLE device_token ADD COLUMN binding uuid UNIQUE;
ALTER TABLE notification ADD COLUMN actor_id uuid REFERENCES app_user,
    ADD COLUMN event_key text,
    ADD COLUMN amount_paise bigint CHECK (amount_paise > 0),
    ADD COLUMN queued boolean NOT NULL DEFAULT false,
    ADD UNIQUE(user_id,event_key);
CREATE INDEX push_queue ON notification(created_at) WHERE queued;

CREATE VIEW ledger_event AS
SELECT g.id group_id,g.creator_id actor_id,'Group created' kind,'group:'||g.id event_key,
       g.created_at occurred,NULL::bigint amount,NULL::uuid peer FROM ledger_group g
UNION ALL
SELECT m.group_id,m.user_id,'Member joined','join:'||m.group_id||':'||m.user_id||':'||extract(epoch from m.joined_at),
       m.joined_at,NULL,NULL FROM group_member m JOIN ledger_group g ON g.id=m.group_id WHERE m.user_id<>g.creator_id
UNION ALL
SELECT b.group_id,r.actor_id,CASE WHEN r.snapshot->>'deletedAt' IS NOT NULL THEN 'Bill deleted'
    WHEN r.version=1 THEN 'Bill created' ELSE 'Bill edited' END,
    'bill:'||r.bill_id||':'||r.version,r.recorded_at,(r.snapshot->>'amountPaise')::bigint,NULL
FROM bill_revision r JOIN shared_bill b ON b.id=r.bill_id
UNION ALL
SELECT group_id,payer_id,'Settlement pending','pending:'||id,created_at,amount_paise,receiver_id FROM settlement_request
UNION ALL
SELECT group_id,CASE WHEN status='CANCELLED' THEN payer_id ELSE receiver_id END,
       'Settlement '||lower(status),'resolved:'||id,resolved_at,amount_paise,
       CASE WHEN status='CANCELLED' THEN receiver_id ELSE payer_id END
FROM settlement_request WHERE resolved_at IS NOT NULL;

CREATE FUNCTION publish_activity(source_key text) RETURNS void LANGUAGE sql AS $$
    INSERT INTO notification(id,user_id,group_id,event_type,created_at,read_at,actor_id,event_key,amount_paise,queued)
    SELECT gen_random_uuid(),m.user_id,e.group_id,e.kind,e.occurred,
           CASE WHEN m.user_id=e.actor_id OR source_key IS NULL THEN e.occurred END,
           e.actor_id,e.event_key,e.amount,source_key IS NOT NULL AND m.user_id<>e.actor_id AND u.push_enabled
    FROM ledger_event e JOIN group_member m ON m.group_id=e.group_id JOIN app_user u ON u.id=m.user_id
    WHERE m.left_at IS NULL AND m.joined_at<=e.occurred
      AND (e.peer IS NULL OR m.user_id IN (e.actor_id,e.peer))
      AND (source_key IS NULL OR e.event_key=source_key)
    ON CONFLICT (user_id,event_key) DO NOTHING;
$$;
SELECT publish_activity(NULL);

CREATE FUNCTION capture_activity() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_TABLE_NAME='group_member' THEN
        IF NEW.left_at IS NULL THEN
            PERFORM publish_activity('group:'||NEW.group_id);
            PERFORM publish_activity('join:'||NEW.group_id||':'||NEW.user_id||':'||extract(epoch from NEW.joined_at));
        END IF;
    ELSIF TG_TABLE_NAME='bill_revision' THEN
        PERFORM publish_activity('bill:'||NEW.bill_id||':'||NEW.version);
    ELSE
        PERFORM publish_activity((CASE WHEN NEW.status='PENDING' THEN 'pending:' ELSE 'resolved:' END)||NEW.id);
    END IF;
    RETURN NEW;
END;
$$;
CREATE TRIGGER membership_activity AFTER INSERT OR UPDATE ON group_member FOR EACH ROW EXECUTE FUNCTION capture_activity();
CREATE TRIGGER bill_activity AFTER INSERT ON bill_revision FOR EACH ROW EXECUTE FUNCTION capture_activity();
CREATE TRIGGER payment_activity AFTER INSERT OR UPDATE ON settlement_request FOR EACH ROW EXECUTE FUNCTION capture_activity();

CREATE FUNCTION revoke_push() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    DELETE FROM device_token WHERE user_id=NEW.id;
    UPDATE notification SET queued=false WHERE user_id=NEW.id AND queued;
    RETURN NEW;
END;
$$;
CREATE TRIGGER revoke_device AFTER UPDATE ON app_user FOR EACH ROW
WHEN (NEW.session_id IS NULL OR (OLD.push_enabled AND NOT NEW.push_enabled)) EXECUTE FUNCTION revoke_push();
