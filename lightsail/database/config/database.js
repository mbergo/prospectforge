// ProspectForge Database Configuration
// Node.js PostgreSQL connection with connection pooling

const { Pool } = require('pg');
const fs = require('fs');
const path = require('path');

// Database connection configuration
const config = {
  // Primary database connection
  host: 'ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com',
  port: 5432,
  database: 'prospectforge',
  user: process.env.DB_USER || 'prospectforge_app',
  password: process.env.DB_PASSWORD || 'PF_App_2024!Secure',

  // Connection pool settings
  max: 20, // Maximum number of connections in the pool
  min: 2,  // Minimum number of connections in the pool
  idleTimeoutMillis: 30000, // Close idle connections after 30 seconds
  connectionTimeoutMillis: 5000, // Return error after 5 seconds if connection cannot be established
  acquireTimeoutMillis: 60000, // Return error after 60 seconds if connection cannot be acquired

  // SSL configuration for production
  ssl: process.env.NODE_ENV === 'production' ? {
    rejectUnauthorized: false, // For AWS RDS
    ca: process.env.DB_SSL_CA || null
  } : false,

  // Additional PostgreSQL settings
  statement_timeout: 30000, // 30 seconds
  query_timeout: 30000,
  application_name: 'ProspectForge',

  // Enable keepalive
  keepAlive: true,
  keepAliveInitialDelayMillis: 10000,
};

// Readonly database configuration (for analytics/reporting)
const readonlyConfig = {
  ...config,
  user: process.env.DB_READONLY_USER || 'prospectforge_readonly',
  password: process.env.DB_READONLY_PASSWORD || 'PF_Read_2024!Analytics',
  max: 5, // Fewer connections for readonly
  min: 1,
};

// Create connection pools
const pool = new Pool(config);
const readonlyPool = new Pool(readonlyConfig);

// Connection pool event handlers
pool.on('connect', (client) => {
  console.log('New client connected to database');
  // Set timezone for each connection
  client.query('SET timezone = "UTC"');
});

pool.on('error', (err, client) => {
  console.error('Unexpected error on idle database client', err);
  process.exit(-1);
});

readonlyPool.on('connect', (client) => {
  console.log('New readonly client connected to database');
  client.query('SET timezone = "UTC"');
});

readonlyPool.on('error', (err, client) => {
  console.error('Unexpected error on idle readonly database client', err);
});

// Database utility functions
class Database {
  constructor() {
    this.pool = pool;
    this.readonlyPool = readonlyPool;
  }

  // Execute query with primary pool
  async query(text, params) {
    const start = Date.now();
    try {
      const result = await this.pool.query(text, params);
      const duration = Date.now() - start;
      console.log('Executed query', { text: text.substring(0, 100), duration, rows: result.rowCount });
      return result;
    } catch (error) {
      console.error('Database query error', { text: text.substring(0, 100), error: error.message });
      throw error;
    }
  }

  // Execute readonly query
  async queryReadonly(text, params) {
    const start = Date.now();
    try {
      const result = await this.readonlyPool.query(text, params);
      const duration = Date.now() - start;
      console.log('Executed readonly query', { text: text.substring(0, 100), duration, rows: result.rowCount });
      return result;
    } catch (error) {
      console.error('Database readonly query error', { text: text.substring(0, 100), error: error.message });
      throw error;
    }
  }

  // Get a client from the pool for transactions
  async getClient() {
    return await this.pool.connect();
  }

  // Execute transaction
  async transaction(callback) {
    const client = await this.getClient();
    try {
      await client.query('BEGIN');
      const result = await callback(client);
      await client.query('COMMIT');
      return result;
    } catch (error) {
      await client.query('ROLLBACK');
      throw error;
    } finally {
      client.release();
    }
  }

  // Set application context (for audit logging)
  async setContext(userId, ipAddress = null, userAgent = null) {
    const client = await this.getClient();
    try {
      if (userId) {
        await client.query('SELECT set_config($1, $2, true)', ['app.current_user_id', userId]);
      }
      if (ipAddress) {
        await client.query('SELECT set_config($1, $2, true)', ['app.client_ip', ipAddress]);
      }
      if (userAgent) {
        await client.query('SELECT set_config($1, $2, true)', ['app.user_agent', userAgent]);
      }
      return client;
    } catch (error) {
      client.release();
      throw error;
    }
  }

  // Health check
  async healthCheck() {
    try {
      const result = await this.pool.query('SELECT NOW() as timestamp, version() as version');
      return {
        status: 'healthy',
        timestamp: result.rows[0].timestamp,
        version: result.rows[0].version,
        pool: {
          total: this.pool.totalCount,
          idle: this.pool.idleCount,
          waiting: this.pool.waitingCount
        }
      };
    } catch (error) {
      return {
        status: 'unhealthy',
        error: error.message
      };
    }
  }

  // Graceful shutdown
  async close() {
    console.log('Closing database connections...');
    await this.pool.end();
    await this.readonlyPool.end();
    console.log('Database connections closed.');
  }
}

// Create singleton instance
const database = new Database();

// Environment-specific connection strings for external tools
const getConnectionString = (readonly = false) => {
  const cfg = readonly ? readonlyConfig : config;
  const sslParam = cfg.ssl ? '?sslmode=require' : '';
  return `postgresql://${cfg.user}:${cfg.password}@${cfg.host}:${cfg.port}/${cfg.database}${sslParam}`;
};

// Export configuration and utilities
module.exports = {
  database,
  pool,
  readonlyPool,
  config,
  readonlyConfig,
  getConnectionString,

  // Connection strings for different environments
  connectionStrings: {
    primary: getConnectionString(false),
    readonly: getConnectionString(true),

    // For database administration tools
    admin: `postgresql://dbadmin:${process.env.DB_ADMIN_PASSWORD || 'ADMIN_PASSWORD_HERE'}@ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com:5432/prospectforge?sslmode=require`,
  },

  // Database metadata
  metadata: {
    host: 'ls-f7ecc882922b5e88a3d2cfbf08a1ae9abe9ca9d6.cob80qiyucmz.us-east-1.rds.amazonaws.com',
    port: 5432,
    database: 'prospectforge',
    engine: 'PostgreSQL',
    version: '15.14',
    region: 'us-east-1',
    availabilityZone: 'us-east-1a'
  }
};

// Handle process termination gracefully
process.on('SIGINT', async () => {
  console.log('Received SIGINT, closing database connections...');
  await database.close();
  process.exit(0);
});

process.on('SIGTERM', async () => {
  console.log('Received SIGTERM, closing database connections...');
  await database.close();
  process.exit(0);
});

// Export for ESM compatibility
module.exports.default = database;