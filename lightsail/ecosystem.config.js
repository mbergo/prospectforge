// PM2 Ecosystem Configuration for ProspectForge
// This file defines how PM2 manages the Node.js API server process

module.exports = {
  apps: [{
    // Application configuration
    name: 'prospectforge-api',
    script: './api-simple/server.js',
    cwd: '/var/www/prospectforge',

    // Process management
    instances: 'max', // Use all available CPU cores
    exec_mode: 'cluster', // Enable cluster mode for better performance

    // Restart configuration
    autorestart: true,
    watch: false, // Disable file watching in production
    max_memory_restart: '512M', // Restart if memory usage exceeds 512MB

    // Environment variables
    env: {
      NODE_ENV: 'development',
      PORT: 3001
    },
    env_production: {
      NODE_ENV: 'production',
      PORT: 3001
    },

    // Logging configuration
    error_file: '/var/log/pm2/prospectforge-api-error.log',
    out_file: '/var/log/pm2/prospectforge-api-out.log',
    log_file: '/var/log/pm2/prospectforge-api.log',
    time: true, // Prefix logs with timestamp
    log_date_format: 'YYYY-MM-DD HH:mm:ss Z',

    // Advanced settings
    node_args: [
      '--max-old-space-size=512' // Limit Node.js heap size
    ],

    // Health monitoring
    min_uptime: '10s', // Minimum uptime before considering stable
    max_restarts: 10, // Maximum restarts within restart_delay
    restart_delay: 4000, // Delay between restarts

    // Graceful shutdown
    kill_timeout: 5000, // Time to wait for graceful shutdown
    listen_timeout: 3000, // Time to wait for listen

    // Source map support for better error reporting
    source_map_support: true,

    // Disable automatic restart on unhandled exceptions
    // (let the application handle errors gracefully)
    ignore_watch: [
      'node_modules',
      'logs',
      '*.log'
    ],

    // Merge logs from all instances
    merge_logs: true,

    // Instance variables (useful for debugging)
    instance_var: 'INSTANCE_ID'
  }],

  deploy: {
    production: {
      user: 'prospectforge',
      host: ['LIGHTSAIL_IP_PLACEHOLDER'],
      ref: 'origin/main',
      repo: 'https://github.com/mbergo/website.git',
      path: '/var/www/prospectforge',
      'pre-deploy-local': '',
      'post-deploy': 'cd api-simple && npm install --production && pm2 reload ecosystem.config.js --env production',
      'pre-setup': '',
      'ssh_options': 'StrictHostKeyChecking=no'
    }
  }
};