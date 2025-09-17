// PM2 Ecosystem Configuration for ProspectForge
// Optimized for AWS Lightsail performance

module.exports = {
  apps: [
    {
      name: 'prospectforge-api',
      script: './server.js',
      cwd: '/var/www/html',

      // Performance settings
      instances: 'max', // Use all CPU cores
      exec_mode: 'cluster',

      // Memory management
      max_memory_restart: '500M',

      // Environment
      env: {
        NODE_ENV: 'production',
        PORT: 3000,
        UV_THREADPOOL_SIZE: 128
      },

      // Logging
      log_file: '/var/log/pm2/prospectforge-combined.log',
      out_file: '/var/log/pm2/prospectforge-out.log',
      error_file: '/var/log/pm2/prospectforge-error.log',
      log_date_format: 'YYYY-MM-DD HH:mm:ss Z',

      // Monitoring
      monitoring: true,

      // Auto-restart settings
      autorestart: true,
      watch: false,
      max_restarts: 10,
      min_uptime: '10s',

      // Performance monitoring
      pmx: true,

      // Advanced settings
      node_args: [
        '--max-old-space-size=512',
        '--gc-interval=100',
        '--optimize-for-size'
      ],

      // Graceful shutdown
      kill_timeout: 5000,

      // Instance variables
      instance_var: 'INSTANCE_ID',

      // Source maps for debugging
      source_map_support: true,

      // Merge logs
      merge_logs: true,

      // Time format
      time: true
    },

    // Static file server (if needed as fallback)
    {
      name: 'prospectforge-static',
      script: 'npx',
      args: 'http-server /var/www/html -p 8080 -c-1 --cors',
      instances: 1,
      exec_mode: 'fork',
      autorestart: true,
      watch: false,
      env: {
        NODE_ENV: 'production'
      }
    }
  ],

  // Deployment configuration
  deploy: {
    production: {
      user: 'ubuntu',
      host: '3.233.166.164',
      ref: 'origin/main',
      repo: 'https://github.com/yourusername/prospectforge.git',
      path: '/var/www/html',
      'pre-deploy-local': '',
      'post-deploy': 'npm install && pm2 reload ecosystem.config.js --env production',
      'pre-setup': ''
    }
  }
};