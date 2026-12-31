<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * What Dental Consent, as a program of its own, has to be told about a doctor: one row per doctor with a version that
 * grows with every change of the facts it gets (name, phone, email, licence number, active or not).
 *
 * The database does the counting, in the same transaction as the change. So no code path can forget it: neither the raw
 * updates of the purge nor one that is written later. A row says "the newest facts are not sent yet" (version above
 * sent_version), never which change it was: every message carries all facts.
 *
 * The application empties a deleted account and keeps its row, which is told like any change. An account that is taken out
 * of the table by hand takes its line here along; Dental Consent finds it missing in the nightly comparison.
 */
return new class extends Migration
{
    public function up(): void
    {
        DB::unprepared(<<<'SQL'
            CREATE TABLE doctor_feed (
                user_id uuid PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
                version bigint NOT NULL DEFAULT 1,
                sent_version bigint NOT NULL DEFAULT 0,
                attempts integer NOT NULL DEFAULT 0,
                next_try_at timestamptz,
                changed_at timestamptz NOT NULL DEFAULT now()
            );
            CREATE INDEX doctor_feed_waiting ON doctor_feed (changed_at) WHERE version > sent_version;

            CREATE OR REPLACE FUNCTION doctor_feed_touch(doctor uuid) RETURNS void AS $$
            BEGIN
                UPDATE doctor_feed SET version = version + 1, attempts = 0, next_try_at = NULL, changed_at = now() WHERE user_id = doctor;
                -- Only a doctor gets a row. One who stops being a doctor keeps it, so that this is told too.
                IF NOT FOUND THEN
                    INSERT INTO doctor_feed (user_id)
                        SELECT doctor WHERE EXISTS (SELECT 1 FROM users u JOIN model_has_roles m ON m.model_id = u.id JOIN roles r ON r.id = m.role_id WHERE u.id = doctor AND r.name = 'dentist')
                        ON CONFLICT (user_id) DO UPDATE SET version = doctor_feed.version + 1, attempts = 0, next_try_at = NULL, changed_at = now();
                END IF;
            END;
            $$ LANGUAGE plpgsql;

            CREATE OR REPLACE FUNCTION doctor_feed_on_user() RETURNS trigger AS $$
            BEGIN PERFORM doctor_feed_touch(NEW.id); RETURN NULL; END;
            $$ LANGUAGE plpgsql;
            CREATE OR REPLACE FUNCTION doctor_feed_on_profile() RETURNS trigger AS $$
            BEGIN PERFORM doctor_feed_touch(CASE WHEN TG_OP = 'DELETE' THEN OLD.user_id ELSE NEW.user_id END); RETURN NULL; END;
            $$ LANGUAGE plpgsql;
            CREATE OR REPLACE FUNCTION doctor_feed_on_role() RETURNS trigger AS $$
            BEGIN PERFORM doctor_feed_touch(CASE WHEN TG_OP = 'DELETE' THEN OLD.model_id ELSE NEW.model_id END); RETURN NULL; END;
            $$ LANGUAGE plpgsql;

            CREATE TRIGGER doctor_feed_user AFTER UPDATE ON users FOR EACH ROW
                WHEN ((OLD.name, OLD.phone_e164, OLD.email, OLD.status, OLD.deleted_at) IS DISTINCT FROM (NEW.name, NEW.phone_e164, NEW.email, NEW.status, NEW.deleted_at))
                EXECUTE FUNCTION doctor_feed_on_user();
            CREATE TRIGGER doctor_feed_profile_changed AFTER UPDATE ON dentist_profiles FOR EACH ROW
                WHEN (OLD.scfhs_license_no IS DISTINCT FROM NEW.scfhs_license_no) EXECUTE FUNCTION doctor_feed_on_profile();
            CREATE TRIGGER doctor_feed_profile_added_or_gone AFTER INSERT OR DELETE ON dentist_profiles FOR EACH ROW
                EXECUTE FUNCTION doctor_feed_on_profile();
            CREATE TRIGGER doctor_feed_role AFTER INSERT OR DELETE ON model_has_roles FOR EACH ROW
                EXECUTE FUNCTION doctor_feed_on_role();

            INSERT INTO doctor_feed (user_id)
                SELECT DISTINCT m.model_id FROM model_has_roles m JOIN roles r ON r.id = m.role_id JOIN users u ON u.id = m.model_id WHERE r.name = 'dentist';
        SQL);
    }

    public function down(): void
    {
        DB::unprepared(<<<'SQL'
            DROP TRIGGER doctor_feed_role ON model_has_roles;
            DROP TRIGGER doctor_feed_profile_added_or_gone ON dentist_profiles;
            DROP TRIGGER doctor_feed_profile_changed ON dentist_profiles;
            DROP TRIGGER doctor_feed_user ON users;
            DROP FUNCTION doctor_feed_on_role();
            DROP FUNCTION doctor_feed_on_profile();
            DROP FUNCTION doctor_feed_on_user();
            DROP FUNCTION doctor_feed_touch(uuid);
            DROP TABLE doctor_feed;
        SQL);
    }
};
