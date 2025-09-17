-- ProspectForge Initial Seed Data
-- PostgreSQL 15.14 compatible

-- Insert system configuration
INSERT INTO system_config (key, value, description) VALUES
('app_version', '1.0.0', 'Current application version'),
('maintenance_mode', 'false', 'Enable/disable maintenance mode'),
('max_student_applications_per_day', '100', 'Maximum student applications per day'),
('max_mentor_applications_per_day', '50', 'Maximum mentor applications per day'),
('application_auto_review_enabled', 'false', 'Enable automatic application review'),
('email_notifications_enabled', 'true', 'Enable email notification system'),
('waitlist_enabled', 'true', 'Enable waitlist functionality'),
('student_application_fields_required', '["email","first_name","last_name","university","graduation_year","major","current_situation","career_goals"]', 'Required fields for student applications'),
('mentor_application_fields_required', '["email","first_name","last_name","company","job_title","years_experience","industry","linkedin_profile"]', 'Required fields for mentor applications'),
('problem_categories_enabled', '["career_direction","job_search","networking","skill_development","interview_prep","salary_negotiation","work_life_balance","entrepreneurship","industry_transition","remote_work"]', 'Enabled problem categories'),
('linkedin_profile_required_mentor', 'true', 'Require LinkedIn profile for mentors'),
('linkedin_profile_required_student', 'false', 'Require LinkedIn profile for students'),
('admin_dashboard_refresh_interval', '30', 'Dashboard auto-refresh interval in seconds'),
('application_review_sla_hours', '72', 'SLA for application review in hours'),
('match_algorithm_enabled', 'false', 'Enable automatic matching algorithm'),
('data_retention_days', '2555', 'Data retention period in days (7 years)'),
('backup_retention_days', '90', 'Backup retention period in days'),
('audit_log_retention_days', '365', 'Audit log retention period in days');

-- Create default admin user (password: Admin123!)
-- This should be changed immediately after first login
INSERT INTO admin_users (
    email,
    first_name,
    last_name,
    password_hash,
    role,
    is_active
) VALUES (
    'admin@prospectforge.com',
    'System',
    'Administrator',
    '$2b$12$LQv3c1yqBWVHxkd0LQ4lqO7Eb9h2YnTsEFh5lR8Y9XxGkY5pZJ8Km', -- Admin123!
    'admin',
    true
);

-- Insert sample problem categories data for analytics
INSERT INTO problem_submissions (
    category,
    specific_problem,
    user_type,
    session_id,
    created_at
) VALUES
-- Career Direction Problems
('career_direction', 'Unsure about which career path to pursue after graduation', 'student', 'demo_session_1', CURRENT_TIMESTAMP - INTERVAL '7 days'),
('career_direction', 'Want to switch from my current field to tech', 'student', 'demo_session_2', CURRENT_TIMESTAMP - INTERVAL '6 days'),
('career_direction', 'Confused about whether to pursue grad school or work', 'student', 'demo_session_3', CURRENT_TIMESTAMP - INTERVAL '5 days'),

-- Job Search Problems
('job_search', 'Having trouble getting responses to job applications', 'student', 'demo_session_4', CURRENT_TIMESTAMP - INTERVAL '4 days'),
('job_search', 'Don''t know how to effectively search for entry-level positions', 'student', 'demo_session_5', CURRENT_TIMESTAMP - INTERVAL '3 days'),
('job_search', 'Difficulty finding jobs that match my skills and interests', 'student', 'demo_session_6', CURRENT_TIMESTAMP - INTERVAL '2 days'),

-- Networking Problems
('networking', 'Don''t know how to network effectively in my industry', 'student', 'demo_session_7', CURRENT_TIMESTAMP - INTERVAL '1 day'),
('networking', 'Struggle with building professional relationships', 'student', 'demo_session_8', CURRENT_TIMESTAMP - INTERVAL '12 hours'),

-- Skill Development
('skill_development', 'Need guidance on which skills to develop for my target role', 'student', 'demo_session_9', CURRENT_TIMESTAMP - INTERVAL '6 hours'),
('skill_development', 'Want to learn coding but don''t know where to start', 'student', 'demo_session_10', CURRENT_TIMESTAMP - INTERVAL '3 hours'),

-- Interview Preparation
('interview_prep', 'Get nervous during interviews and struggle with answers', 'student', 'demo_session_11', CURRENT_TIMESTAMP - INTERVAL '2 hours'),
('interview_prep', 'Need help preparing for technical interviews', 'student', 'demo_session_12', CURRENT_TIMESTAMP - INTERVAL '1 hour'),

-- Salary Negotiation
('salary_negotiation', 'Don''t know how to negotiate salary for first job', 'student', 'demo_session_13', CURRENT_TIMESTAMP - INTERVAL '30 minutes'),

-- Work-Life Balance
('work_life_balance', 'Worried about maintaining work-life balance in corporate job', 'student', 'demo_session_14', CURRENT_TIMESTAMP - INTERVAL '15 minutes'),

-- Entrepreneurship
('entrepreneurship', 'Have a business idea but don''t know how to start', 'student', 'demo_session_15', CURRENT_TIMESTAMP - INTERVAL '10 minutes'),

-- Industry Transition
('industry_transition', 'Want to move from academia to industry', 'student', 'demo_session_16', CURRENT_TIMESTAMP - INTERVAL '5 minutes'),

-- Remote Work
('remote_work', 'Looking for remote work opportunities but don''t know where to find them', 'student', 'demo_session_17', CURRENT_TIMESTAMP - INTERVAL '2 minutes');

-- Insert sample student application for testing
INSERT INTO student_applications (
    email,
    first_name,
    last_name,
    phone,
    university,
    graduation_year,
    major,
    current_situation,
    career_goals,
    specific_challenges,
    preferred_mentor_background,
    availability,
    linkedin_profile,
    status
) VALUES (
    'test.student@university.edu',
    'Alex',
    'Johnson',
    '+1-555-0123',
    'University of California, Berkeley',
    2024,
    'Computer Science',
    'Recent graduate currently job searching. Completed several internships but struggling to land a full-time position.',
    'Secure a software engineering role at a tech company, eventually leading a development team.',
    'Having trouble with technical interviews and understanding what companies look for in junior developers.',
    'Software engineer or engineering manager with experience at tech companies.',
    'Flexible - available for sessions on weekends and evenings.',
    'https://linkedin.com/in/alexjohnson-cs',
    'pending'
);

-- Insert sample mentor application for testing
INSERT INTO mentor_applications (
    email,
    first_name,
    last_name,
    phone,
    company,
    job_title,
    years_experience,
    industry,
    expertise_areas,
    mentoring_experience,
    motivation,
    time_commitment,
    preferred_student_profile,
    linkedin_profile,
    status
) VALUES (
    'sarah.chen@techcorp.com',
    'Sarah',
    'Chen',
    '+1-555-0456',
    'TechCorp Inc.',
    'Senior Software Engineer',
    8,
    'Technology',
    ARRAY['Software Development', 'Career Advancement', 'Technical Interviews', 'Leadership'],
    'Mentored 5 junior developers at my company over the past 3 years. Also volunteer with coding bootcamp graduates.',
    'I remember how challenging it was to break into tech. Want to help the next generation succeed.',
    '2-3 hours per month',
    'Recent CS graduates or career changers interested in software engineering.',
    'https://linkedin.com/in/sarahchen-engineer',
    'pending'
);

-- Insert initial application status history
INSERT INTO application_status_history (
    application_id,
    application_type,
    old_status,
    new_status,
    notes
) VALUES (
    (SELECT id FROM student_applications WHERE email = 'test.student@university.edu'),
    'student',
    NULL,
    'pending',
    'Initial application submission'
),
(
    (SELECT id FROM mentor_applications WHERE email = 'sarah.chen@techcorp.com'),
    'mentor',
    NULL,
    'pending',
    'Initial application submission'
);

COMMENT ON TABLE system_config IS 'System configuration parameters for ProspectForge application';
COMMENT ON TABLE problem_submissions IS 'Sample data for analytics and testing problem category functionality';