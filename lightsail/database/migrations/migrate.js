#!/usr/bin/env node
// ProspectForge Database Migration Runner
// Manages database schema versions and migrations

const { Pool } = require('pg');
const fs = require('fs').promises;
const path = require('path');
const { getConnectionString } = require('../config/database');

class MigrationRunner {
  constructor() {
    this.pool = new Pool({
      connectionString: getConnectionString(false),
      ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: false } : false
    });
  }

  async ensureMigrationsTable() {
    const query = `
      CREATE TABLE IF NOT EXISTS migrations (
        id SERIAL PRIMARY KEY,
        version VARCHAR(50) NOT NULL UNIQUE,
        description TEXT,
        applied_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
        applied_by VARCHAR(100) DEFAULT current_user
      );

      CREATE INDEX IF NOT EXISTS idx_migrations_version ON migrations(version);
      CREATE INDEX IF NOT EXISTS idx_migrations_applied_at ON migrations(applied_at DESC);
    `;

    await this.pool.query(query);
    console.log('✓ Migrations table ensured');
  }

  async getAppliedMigrations() {
    const result = await this.pool.query(
      'SELECT version FROM migrations ORDER BY applied_at'
    );
    return result.rows.map(row => row.version);
  }

  async getMigrationFiles() {
    const migrationsDir = path.join(__dirname);
    const files = await fs.readdir(migrationsDir);

    return files
      .filter(file => file.endsWith('.sql') && file !== 'migrate.js')
      .sort()
      .map(file => ({
        version: path.basename(file, '.sql'),
        filename: file,
        path: path.join(migrationsDir, file)
      }));
  }

  async runMigration(migration) {
    console.log(`\n📝 Running migration: ${migration.version}`);

    try {
      const sql = await fs.readFile(migration.path, 'utf8');

      // Execute the migration in a transaction
      const client = await this.pool.connect();
      try {
        await client.query('BEGIN');

        // Split by semicolon and execute each statement
        const statements = sql
          .split(';')
          .map(stmt => stmt.trim())
          .filter(stmt => stmt.length > 0 && !stmt.startsWith('--'));

        for (const statement of statements) {
          if (statement.toLowerCase().includes('\\i ')) {
            // Handle \i includes by reading the referenced file
            const includeMatch = statement.match(/\\i\s+'(.+?)'/);
            if (includeMatch) {
              const includePath = includeMatch[1];
              const includeContent = await fs.readFile(includePath, 'utf8');
              await client.query(includeContent);
            }
          } else if (!statement.toLowerCase().includes('migrations')) {
            await client.query(statement);
          }
        }

        // Record migration (if not already recorded within the migration)
        if (!sql.includes('INSERT INTO migrations')) {
          await client.query(
            'INSERT INTO migrations (version, description) VALUES ($1, $2)',
            [migration.version, `Migration file: ${migration.filename}`]
          );
        }

        await client.query('COMMIT');
        console.log(`✓ Migration ${migration.version} completed successfully`);
      } catch (error) {
        await client.query('ROLLBACK');
        throw error;
      } finally {
        client.release();
      }
    } catch (error) {
      console.error(`❌ Migration ${migration.version} failed:`, error.message);
      throw error;
    }
  }

  async migrate() {
    try {
      console.log('🚀 Starting database migration...\n');

      await this.ensureMigrationsTable();

      const appliedMigrations = await this.getAppliedMigrations();
      const migrationFiles = await this.getMigrationFiles();

      console.log(`📊 Found ${migrationFiles.length} migration files`);
      console.log(`📊 ${appliedMigrations.length} migrations already applied`);

      const pendingMigrations = migrationFiles.filter(
        migration => !appliedMigrations.includes(migration.version)
      );

      if (pendingMigrations.length === 0) {
        console.log('\n✅ Database is up to date!');
        return;
      }

      console.log(`\n📋 Pending migrations: ${pendingMigrations.length}`);

      for (const migration of pendingMigrations) {
        await this.runMigration(migration);
      }

      console.log('\n🎉 All migrations completed successfully!');

    } catch (error) {
      console.error('\n💥 Migration failed:', error.message);
      process.exit(1);
    } finally {
      await this.pool.end();
    }
  }

  async rollback(version) {
    console.log(`🔄 Rolling back to version: ${version}`);
    console.log('⚠️  Manual rollback required - check migration files for rollback SQL');
    // Note: Implement rollback logic based on specific needs
    await this.pool.end();
  }

  async status() {
    try {
      await this.ensureMigrationsTable();

      const appliedMigrations = await this.getAppliedMigrations();
      const migrationFiles = await this.getMigrationFiles();

      console.log('\n📊 Migration Status:');
      console.log('==================');

      for (const file of migrationFiles) {
        const isApplied = appliedMigrations.includes(file.version);
        const status = isApplied ? '✅ Applied' : '⏳ Pending';
        console.log(`${status} - ${file.version}`);
      }

      const pendingCount = migrationFiles.length - appliedMigrations.length;
      console.log(`\n📈 Total: ${migrationFiles.length} migrations`);
      console.log(`✅ Applied: ${appliedMigrations.length}`);
      console.log(`⏳ Pending: ${pendingCount}`);

    } catch (error) {
      console.error('❌ Failed to get migration status:', error.message);
      process.exit(1);
    } finally {
      await this.pool.end();
    }
  }
}

// CLI interface
async function main() {
  const command = process.argv[2];
  const runner = new MigrationRunner();

  switch (command) {
    case 'migrate':
    case 'up':
      await runner.migrate();
      break;

    case 'rollback':
    case 'down':
      const version = process.argv[3];
      if (!version) {
        console.error('❌ Please specify a version to rollback to');
        process.exit(1);
      }
      await runner.rollback(version);
      break;

    case 'status':
      await runner.status();
      break;

    default:
      console.log(`
ProspectForge Database Migration Tool

Usage:
  node migrate.js migrate     - Run all pending migrations
  node migrate.js status      - Show migration status
  node migrate.js rollback <version> - Rollback to specific version

Examples:
  node migrate.js migrate
  node migrate.js status
  node migrate.js rollback 001_initial_schema
      `);
      break;
  }
}

if (require.main === module) {
  main().catch(console.error);
}

module.exports = MigrationRunner;