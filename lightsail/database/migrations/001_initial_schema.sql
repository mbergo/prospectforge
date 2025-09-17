-- Migration: 001_initial_schema
-- Description: Initial database schema creation for ProspectForge
-- Created: 2024-09-17
-- Author: Claude Code

-- This migration creates the complete initial schema for ProspectForge
-- Run this migration against a fresh database

BEGIN;

-- Record migration
CREATE TABLE IF NOT EXISTS migrations (
    id SERIAL PRIMARY KEY,
    version VARCHAR(50) NOT NULL UNIQUE,
    description TEXT,
    applied_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    applied_by VARCHAR(100) DEFAULT current_user
);

INSERT INTO migrations (version, description) VALUES (
    '001_initial_schema',
    'Initial database schema creation for ProspectForge'
);

-- Create extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";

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

-- Create all tables
\i '/home/mbergo/github/website/lightsail/database/init/02_create_tables.sql'
\i '/home/mbergo/github/website/lightsail/database/init/03_create_indexes.sql'
\i '/home/mbergo/github/website/lightsail/database/init/04_create_triggers.sql'

COMMIT;

-- Verify migration
SELECT 'Migration 001_initial_schema completed successfully' as status;