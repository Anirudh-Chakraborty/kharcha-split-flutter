-- Existing shared_bill primary key arbitrates collisions across groups.
ALTER TABLE shared_bill ADD COLUMN sync_request jsonb;
