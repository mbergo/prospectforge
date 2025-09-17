-- ProspectForge Core Tables
-- PostgreSQL 15.14 compatible

-- Create ENUM types
CREATE TYPE application_status AS ENUM (
    'pending',
    'under_review',
    'approved',
    'rejected',
    'waitlisted'
);

CREATE TYPE user_type AS ENUM (
    'student',
    'mentor',
    'admin'
);

CREATE TYPE problem_category AS ENUM (
    'career_direction',
    'job_search',
    'networking',
    'skill_development',
    'interview_prep',
    'salary_negotiation',
    'work_life_balance',
    'entrepreneurship',
    'industry_transition',
    'remote_work'
);

-- Student applications table
CREATE TABLE student_applications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) NOT NULL UNIQUE,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    university VARCHAR(200),
    graduation_year INTEGER,
    major VARCHAR(150),
    current_situation TEXT,
    career_goals TEXT,
    specific_challenges TEXT,
    preferred_mentor_background TEXT,
    availability TEXT,
    linkedin_profile VARCHAR(255),
    github_profile VARCHAR(255),
    portfolio_url VARCHAR(255),
    additional_info TEXT,
    status application_status DEFAULT 'pending',
    admin_notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    reviewed_at TIMESTAMP WITH TIME ZONE,
    reviewed_by UUID
);

-- Mentor applications table
CREATE TABLE mentor_applications (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) NOT NULL UNIQUE,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    phone VARCHAR(20),
    company VARCHAR(200),
    job_title VARCHAR(150),
    years_experience INTEGER,
    industry VARCHAR(100),
    expertise_areas TEXT[],
    mentoring_experience TEXT,
    motivation TEXT,
    time_commitment VARCHAR(100),
    preferred_student_profile TEXT,
    linkedin_profile VARCHAR(255) NOT NULL,
    company_website VARCHAR(255),
    achievements TEXT,
    mentoring_approach TEXT,
    status application_status DEFAULT 'pending',
    admin_notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    reviewed_at TIMESTAMP WITH TIME ZONE,
    reviewed_by UUID
);

-- Admin users table
CREATE TABLE admin_users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email VARCHAR(255) NOT NULL UNIQUE,
    first_name VARCHAR(100) NOT NULL,
    last_name VARCHAR(100) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(50) DEFAULT 'admin',
    is_active BOOLEAN DEFAULT true,
    last_login TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Problem categories tracking
CREATE TABLE problem_submissions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    category problem_category NOT NULL,
    specific_problem VARCHAR(500),
    user_email VARCHAR(255),
    user_type user_type,
    session_id VARCHAR(100),
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Mentorship matches (future use)
CREATE TABLE mentorship_matches (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    student_id UUID REFERENCES student_applications(id),
    mentor_id UUID REFERENCES mentor_applications(id),
    status VARCHAR(50) DEFAULT 'pending',
    match_score DECIMAL(3,2),
    matched_by UUID REFERENCES admin_users(id),
    started_at TIMESTAMP WITH TIME ZONE,
    ended_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Application status history
CREATE TABLE application_status_history (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    application_id UUID NOT NULL,
    application_type user_type NOT NULL,
    old_status application_status,
    new_status application_status NOT NULL,
    changed_by UUID REFERENCES admin_users(id),
    notes TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- System configuration
CREATE TABLE system_config (
    key VARCHAR(100) PRIMARY KEY,
    value TEXT NOT NULL,
    description TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Audit log
CREATE TABLE audit_log (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    table_name VARCHAR(100) NOT NULL,
    record_id UUID NOT NULL,
    action VARCHAR(20) NOT NULL, -- INSERT, UPDATE, DELETE
    old_values JSONB,
    new_values JSONB,
    changed_by UUID,
    ip_address INET,
    user_agent TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Grant permissions to application user
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO prospectforge_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO prospectforge_app;

-- Grant readonly permissions
GRANT SELECT ON ALL TABLES IN SCHEMA public TO prospectforge_readonly;