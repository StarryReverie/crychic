-- v0.1.0-beta.3 and v0.1.1: the part removed from upgrades/00-latest-revision.sql.
CREATE VIRTUAL TABLE IF NOT EXISTS crychic_search USING fts5 (
	body,
	tokenize='porter unicode61 remove_diacritics 2',
	content='',
	contentless_delete=1,
	detail=full
);

CREATE TRIGGER crychic_search_insert
	AFTER INSERT
	ON event
	WHEN COALESCE(NEW.decrypted_type, NEW.type) IN ('m.room.message', 'm.sticker')
		AND NEW.state_key IS NULL
		AND (NEW.relation_type IS NULL OR NEW.relation_type <> 'm.replace')
BEGIN
	DELETE FROM crychic_search WHERE rowid = NEW.rowid;
	INSERT INTO crychic_search(rowid, body)
	SELECT NEW.rowid, b FROM (SELECT crychic_search_text(COALESCE((SELECT COALESCE(edit.decrypted, edit.content) ->> '$."m.new_content".body' FROM event edit WHERE edit.rowid = NEW.last_edit_rowid), COALESCE(NEW.decrypted, NEW.content) ->> '$.body')) AS b) WHERE b <> '';
END;

CREATE TRIGGER crychic_search_decrypted
	AFTER UPDATE
	ON event
	WHEN NEW.type = 'm.room.encrypted'
		AND OLD.decrypted IS NULL
		AND OLD.decrypted_type IS NULL
		AND NEW.decrypted_type IN ('m.room.message', 'm.sticker')
		AND NEW.state_key IS NULL
		AND (NEW.relation_type IS NULL OR NEW.relation_type <> 'm.replace')
BEGIN
	DELETE FROM crychic_search WHERE rowid = NEW.rowid;
	INSERT INTO crychic_search(rowid, body)
	SELECT NEW.rowid, b FROM (SELECT crychic_search_text(COALESCE((SELECT COALESCE(edit.decrypted, edit.content) ->> '$."m.new_content".body' FROM event edit WHERE edit.rowid = NEW.last_edit_rowid), COALESCE(NEW.decrypted, NEW.content) ->> '$.body')) AS b) WHERE b <> '';
END;

-- The index holds the body the timeline shows, so pre-edit text is unsearchable.
CREATE TRIGGER crychic_search_edit
	AFTER UPDATE OF last_edit_rowid
	ON event
	WHEN OLD.last_edit_rowid IS NOT NEW.last_edit_rowid
		AND COALESCE(NEW.decrypted_type, NEW.type) IN ('m.room.message', 'm.sticker')
		AND NEW.state_key IS NULL
		AND (NEW.relation_type IS NULL OR NEW.relation_type <> 'm.replace')
BEGIN
	DELETE FROM crychic_search WHERE rowid = NEW.rowid;
	INSERT INTO crychic_search(rowid, body)
	SELECT NEW.rowid, b FROM (SELECT crychic_search_text(COALESCE((SELECT COALESCE(edit.decrypted, edit.content) ->> '$."m.new_content".body' FROM event edit WHERE edit.rowid = NEW.last_edit_rowid), COALESCE(NEW.decrypted, NEW.content) ->> '$.body')) AS b) WHERE b <> '';
END;

CREATE TRIGGER crychic_search_edit_decrypted
	AFTER UPDATE
	ON event
	WHEN NEW.relation_type = 'm.replace'
		AND OLD.decrypted IS NULL
		AND NEW.decrypted IS NOT NULL
BEGIN
	DELETE FROM crychic_search WHERE rowid IN (
		SELECT rowid FROM event target
		WHERE target.room_id = NEW.room_id AND target.event_id = NEW.relates_to AND target.last_edit_rowid = NEW.rowid
	);
	INSERT INTO crychic_search(rowid, body)
	SELECT target.rowid, b FROM (
		SELECT target.rowid, target.sender, crychic_search_text(COALESCE(NEW.decrypted ->> '$."m.new_content".body', COALESCE(target.decrypted, target.content) ->> '$.body')) AS b
		FROM event target
		WHERE target.room_id = NEW.room_id AND target.event_id = NEW.relates_to AND target.last_edit_rowid = NEW.rowid
			AND COALESCE(target.decrypted_type, target.type) IN ('m.room.message', 'm.sticker')
			AND target.state_key IS NULL
	) target WHERE b <> '';
END;

CREATE TRIGGER IF NOT EXISTS crychic_search_delete
	AFTER DELETE ON event
	WHEN COALESCE(OLD.decrypted_type, OLD.type) IN ('m.room.message', 'm.sticker')
		AND OLD.state_key IS NULL
BEGIN
	DELETE FROM crychic_search WHERE rowid = OLD.rowid;
END;
