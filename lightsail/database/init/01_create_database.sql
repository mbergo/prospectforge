-- ProspectForge Database Initialization
-- PostgreSQL 15.14 compatible
-- Run as database administrator

-- Create application database user
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'prospectforge_app') THEN
        CREATE ROLE prospectforge_app WITH LOGIN PASSWORD 'PF_App_2024!Secure';
    END IF;
END
$$;

-- Grant necessary privileges
GRANT CONNECT ON DATABASE prospectforge TO prospectforge_app;
GRANT USAGE ON SCHEMA public TO prospectforge_app;
GRANT CREATE ON SCHEMA public TO prospectforge_app;

-- Create readonly user for analytics/reporting
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'prospectforge_readonly') THEN
        CREATE ROLE prospectforge_readonly WITH LOGIN PASSWORD 'PF_Read_2024!Analytics';
    END IF;
END
$$;

GRANT CONNECT ON DATABASE prospectforge TO prospectforge_readonly;
GRANT USAGE ON SCHEMA public TO prospectforge_readonly;

-- Set timezone
SET timezone = 'UTC';

-- Enable necessary extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements";

COMMENT ON DATABASE prospectforge IS 'ProspectForge mentorship platform database';