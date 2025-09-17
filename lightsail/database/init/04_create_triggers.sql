-- ProspectForge Database Triggers
-- Automated data integrity and audit trail

-- Function to update the updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Function for audit logging
CREATE OR REPLACE FUNCTION audit_trigger_function()
RETURNS TRIGGER AS $$
DECLARE
    old_data JSONB;
    new_data JSONB;
    changed_by_id UUID;
BEGIN
    -- Get the user ID from application context if available
    BEGIN
        changed_by_id := NULLIF(current_setting('app.current_user_id'), '')::UUID;
    EXCEPTION WHEN OTHERS THEN
        changed_by_id := NULL;
    END;

    IF TG_OP = 'DELETE' THEN
        old_data := to_jsonb(OLD);
        new_data := NULL;
        INSERT INTO audit_log (
            table_name, record_id, action, old_values, new_values, changed_by
        ) VALUES (
            TG_TABLE_NAME, OLD.id, TG_OP, old_data, new_data, changed_by_id
        );
        RETURN OLD;
    ELSIF TG_OP = 'UPDATE' THEN
        old_data := to_jsonb(OLD);
        new_data := to_jsonb(NEW);
        INSERT INTO audit_log (
            table_name, record_id, action, old_values, new_values, changed_by
        ) VALUES (
            TG_TABLE_NAME, NEW.id, TG_OP, old_data, new_data, changed_by_id
        );
        RETURN NEW;
    ELSIF TG_OP = 'INSERT' THEN
        old_data := NULL;
        new_data := to_jsonb(NEW);
        INSERT INTO audit_log (
            table_name, record_id, action, old_values, new_values, changed_by
        ) VALUES (
            TG_TABLE_NAME, NEW.id, TG_OP, old_data, new_data, changed_by_id
        );
        RETURN NEW;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

-- Function to track application status changes
CREATE OR REPLACE FUNCTION track_application_status_change()
RETURNS TRIGGER AS $$
DECLARE
    app_type user_type;
    changed_by_id UUID;
BEGIN
    -- Determine application type based on table
    IF TG_TABLE_NAME = 'student_applications' THEN
        app_type := 'student';
    ELSIF TG_TABLE_NAME = 'mentor_applications' THEN
        app_type := 'mentor';
    END IF;

    -- Get the user ID from application context if available
    BEGIN
        changed_by_id := NULLIF(current_setting('app.current_user_id'), '')::UUID;
    EXCEPTION WHEN OTHERS THEN
        changed_by_id := NULL;
    END;

    -- Track status change only if status actually changed
    IF OLD.status IS DISTINCT FROM NEW.status THEN
        INSERT INTO application_status_history (
            application_id,
            application_type,
            old_status,
            new_status,
            changed_by,
            notes
        ) VALUES (
            NEW.id,
            app_type,
            OLD.status,
            NEW.status,
            changed_by_id,
            CASE
                WHEN NEW.admin_notes IS DISTINCT FROM OLD.admin_notes
                THEN NEW.admin_notes
                ELSE NULL
            END
        );

        -- Update reviewed timestamp if moving from pending
        IF OLD.status = 'pending' AND NEW.status != 'pending' THEN
            NEW.reviewed_at = CURRENT_TIMESTAMP;
            NEW.reviewed_by = changed_by_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Function to validate email format
CREATE OR REPLACE FUNCTION validate_email_format()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.email !~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' THEN
        RAISE EXCEPTION 'Invalid email format: %', NEW.email;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Function to validate LinkedIn profile URL
CREATE OR REPLACE FUNCTION validate_linkedin_url()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.linkedin_profile IS NOT NULL AND
       NEW.linkedin_profile !~ '^https?://(www\.)?linkedin\.com/in/[a-zA-Z0-9\-]+/?$' THEN
        RAISE EXCEPTION 'Invalid LinkedIn profile URL format: %', NEW.linkedin_profile;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Create triggers for updated_at timestamps
CREATE TRIGGER trigger_student_applications_updated_at
    BEFORE UPDATE ON student_applications
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_mentor_applications_updated_at
    BEFORE UPDATE ON mentor_applications
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_admin_users_updated_at
    BEFORE UPDATE ON admin_users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_mentorship_matches_updated_at
    BEFORE UPDATE ON mentorship_matches
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER trigger_system_config_updated_at
    BEFORE UPDATE ON system_config
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Create audit triggers
CREATE TRIGGER trigger_student_applications_audit
    AFTER INSERT OR UPDATE OR DELETE ON student_applications
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trigger_mentor_applications_audit
    AFTER INSERT OR UPDATE OR DELETE ON mentor_applications
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trigger_admin_users_audit
    AFTER INSERT OR UPDATE OR DELETE ON admin_users
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

CREATE TRIGGER trigger_mentorship_matches_audit
    AFTER INSERT OR UPDATE OR DELETE ON mentorship_matches
    FOR EACH ROW EXECUTE FUNCTION audit_trigger_function();

-- Create status change tracking triggers
CREATE TRIGGER trigger_student_applications_status_change
    BEFORE UPDATE ON student_applications
    FOR EACH ROW EXECUTE FUNCTION track_application_status_change();

CREATE TRIGGER trigger_mentor_applications_status_change
    BEFORE UPDATE ON mentor_applications
    FOR EACH ROW EXECUTE FUNCTION track_application_status_change();

-- Create validation triggers
CREATE TRIGGER trigger_student_applications_email_validation
    BEFORE INSERT OR UPDATE ON student_applications
    FOR EACH ROW EXECUTE FUNCTION validate_email_format();

CREATE TRIGGER trigger_mentor_applications_email_validation
    BEFORE INSERT OR UPDATE ON mentor_applications
    FOR EACH ROW EXECUTE FUNCTION validate_email_format();

CREATE TRIGGER trigger_admin_users_email_validation
    BEFORE INSERT OR UPDATE ON admin_users
    FOR EACH ROW EXECUTE FUNCTION validate_email_format();

CREATE TRIGGER trigger_student_applications_linkedin_validation
    BEFORE INSERT OR UPDATE ON student_applications
    FOR EACH ROW EXECUTE FUNCTION validate_linkedin_url();

CREATE TRIGGER trigger_mentor_applications_linkedin_validation
    BEFORE INSERT OR UPDATE ON mentor_applications
    FOR EACH ROW EXECUTE FUNCTION validate_linkedin_url();

COMMENT ON FUNCTION update_updated_at_column() IS 'Automatically updates updated_at timestamp on record changes';
COMMENT ON FUNCTION audit_trigger_function() IS 'Logs all data changes to audit_log table';
COMMENT ON FUNCTION track_application_status_change() IS 'Tracks application status changes in history table';
COMMENT ON FUNCTION validate_email_format() IS 'Validates email format using regex';
COMMENT ON FUNCTION validate_linkedin_url() IS 'Validates LinkedIn profile URL format';