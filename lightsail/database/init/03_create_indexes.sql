-- ProspectForge Database Indexes
-- Optimized for performance and query patterns

-- Student applications indexes
CREATE INDEX idx_student_applications_email ON student_applications(email);
CREATE INDEX idx_student_applications_status ON student_applications(status);
CREATE INDEX idx_student_applications_created_at ON student_applications(created_at DESC);
CREATE INDEX idx_student_applications_graduation_year ON student_applications(graduation_year);
CREATE INDEX idx_student_applications_university ON student_applications(university);
CREATE INDEX idx_student_applications_major ON student_applications(major);

-- Mentor applications indexes
CREATE INDEX idx_mentor_applications_email ON mentor_applications(email);
CREATE INDEX idx_mentor_applications_status ON mentor_applications(status);
CREATE INDEX idx_mentor_applications_created_at ON mentor_applications(created_at DESC);
CREATE INDEX idx_mentor_applications_industry ON mentor_applications(industry);
CREATE INDEX idx_mentor_applications_company ON mentor_applications(company);
CREATE INDEX idx_mentor_applications_years_experience ON mentor_applications(years_experience);

-- Expertise areas search (GIN index for array operations)
CREATE INDEX idx_mentor_applications_expertise_gin ON mentor_applications USING GIN(expertise_areas);

-- Admin users indexes
CREATE INDEX idx_admin_users_email ON admin_users(email);
CREATE INDEX idx_admin_users_is_active ON admin_users(is_active);
CREATE INDEX idx_admin_users_last_login ON admin_users(last_login DESC);

-- Problem submissions indexes
CREATE INDEX idx_problem_submissions_category ON problem_submissions(category);
CREATE INDEX idx_problem_submissions_user_email ON problem_submissions(user_email);
CREATE INDEX idx_problem_submissions_user_type ON problem_submissions(user_type);
CREATE INDEX idx_problem_submissions_created_at ON problem_submissions(created_at DESC);
CREATE INDEX idx_problem_submissions_session_id ON problem_submissions(session_id);

-- Mentorship matches indexes
CREATE INDEX idx_mentorship_matches_student_id ON mentorship_matches(student_id);
CREATE INDEX idx_mentorship_matches_mentor_id ON mentorship_matches(mentor_id);
CREATE INDEX idx_mentorship_matches_status ON mentorship_matches(status);
CREATE INDEX idx_mentorship_matches_match_score ON mentorship_matches(match_score DESC);
CREATE INDEX idx_mentorship_matches_created_at ON mentorship_matches(created_at DESC);

-- Application status history indexes
CREATE INDEX idx_application_status_history_application_id ON application_status_history(application_id);
CREATE INDEX idx_application_status_history_application_type ON application_status_history(application_type);
CREATE INDEX idx_application_status_history_created_at ON application_status_history(created_at DESC);
CREATE INDEX idx_application_status_history_changed_by ON application_status_history(changed_by);

-- System config indexes
CREATE INDEX idx_system_config_updated_at ON system_config(updated_at DESC);

-- Audit log indexes
CREATE INDEX idx_audit_log_table_name ON audit_log(table_name);
CREATE INDEX idx_audit_log_record_id ON audit_log(record_id);
CREATE INDEX idx_audit_log_action ON audit_log(action);
CREATE INDEX idx_audit_log_created_at ON audit_log(created_at DESC);
CREATE INDEX idx_audit_log_changed_by ON audit_log(changed_by);

-- Composite indexes for common query patterns
CREATE INDEX idx_student_applications_status_created ON student_applications(status, created_at DESC);
CREATE INDEX idx_mentor_applications_status_created ON mentor_applications(status, created_at DESC);
CREATE INDEX idx_problem_submissions_category_created ON problem_submissions(category, created_at DESC);

-- Full-text search indexes
CREATE INDEX idx_student_applications_search ON student_applications USING GIN(
    to_tsvector('english',
        COALESCE(first_name, '') || ' ' ||
        COALESCE(last_name, '') || ' ' ||
        COALESCE(university, '') || ' ' ||
        COALESCE(major, '') || ' ' ||
        COALESCE(current_situation, '') || ' ' ||
        COALESCE(career_goals, '')
    )
);

CREATE INDEX idx_mentor_applications_search ON mentor_applications USING GIN(
    to_tsvector('english',
        COALESCE(first_name, '') || ' ' ||
        COALESCE(last_name, '') || ' ' ||
        COALESCE(company, '') || ' ' ||
        COALESCE(job_title, '') || ' ' ||
        COALESCE(industry, '') || ' ' ||
        COALESCE(mentoring_experience, '')
    )
);

-- Partial indexes for active records only
CREATE INDEX idx_admin_users_active_email ON admin_users(email) WHERE is_active = true;
CREATE INDEX idx_mentorship_matches_active ON mentorship_matches(student_id, mentor_id) WHERE status = 'active';

COMMENT ON INDEX idx_student_applications_search IS 'Full-text search for student applications';
COMMENT ON INDEX idx_mentor_applications_search IS 'Full-text search for mentor applications';
COMMENT ON INDEX idx_mentor_applications_expertise_gin IS 'GIN index for expertise areas array searches';