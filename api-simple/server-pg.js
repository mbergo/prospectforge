const express = require('express');
const { Pool } = require('pg');
const cors = require('cors');
const bodyParser = require('body-parser');
const { v4: uuidv4 } = require('uuid');

const app = express();
const PORT = process.env.PORT || 3000;

// PostgreSQL connection
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  ssl: process.env.NODE_ENV === 'production' ? { rejectUnauthorized: false } : false
});

// Middleware
app.use(cors({ origin: '*' })); // Open CORS for demo
app.use(bodyParser.json());

// Create tables on startup
async function createTables() {
  try {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS student_applications (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        full_name VARCHAR(255) NOT NULL,
        email VARCHAR(255) UNIQUE NOT NULL,
        phone VARCHAR(20),
        university VARCHAR(255),
        graduation_year VARCHAR(4),
        major VARCHAR(255),
        gpa DECIMAL(3,2),
        current_situation VARCHAR(100),
        interests TEXT,
        why_join TEXT,
        skills TEXT,
        availability VARCHAR(50),
        application_status VARCHAR(50) DEFAULT 'pending',
        notes TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    `);

    await pool.query(`
      CREATE TABLE IF NOT EXISTS mentor_applications (
        id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
        full_name VARCHAR(255) NOT NULL,
        email VARCHAR(255) UNIQUE NOT NULL,
        phone VARCHAR(20),
        company VARCHAR(255),
        job_title VARCHAR(255),
        industry VARCHAR(100),
        years_experience VARCHAR(20),
        company_size VARCHAR(50),
        business_problems TEXT,
        mentorship_experience TEXT,
        time_commitment VARCHAR(100),
        expectations TEXT,
        background TEXT,
        application_status VARCHAR(50) DEFAULT 'pending',
        notes TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      )
    `);

    console.log('Database tables created successfully');
  } catch (error) {
    console.error('Error creating tables:', error);
  }
}

// Initialize database
createTables();

// Health check
app.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.json({ status: 'healthy', database: 'connected' });
  } catch (error) {
    res.json({ status: 'unhealthy', database: 'disconnected', error: error.message });
  }
});

// Student Applications endpoints
app.get('/api/student-applications', async (req, res) => {
  try {
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 10;
    const offset = (page - 1) * limit;

    const result = await pool.query(
      'SELECT * FROM student_applications ORDER BY created_at DESC LIMIT $1 OFFSET $2',
      [limit, offset]
    );

    const countResult = await pool.query('SELECT COUNT(*) FROM student_applications');
    const total = parseInt(countResult.rows[0].count);

    res.json({
      data: result.rows,
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit)
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.post('/api/student-applications', async (req, res) => {
  try {
    const {
      full_name, email, phone, university, graduation_year,
      major, gpa, current_situation, interests, why_join,
      skills, availability
    } = req.body;

    const result = await pool.query(
      `INSERT INTO student_applications
       (full_name, email, phone, university, graduation_year, major, gpa,
        current_situation, interests, why_join, skills, availability)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
       RETURNING *`,
      [full_name, email, phone, university, graduation_year, major, gpa,
       current_situation, interests, why_join, skills, availability]
    );

    res.status(201).json(result.rows[0]);
  } catch (error) {
    if (error.code === '23505') { // Unique constraint violation
      res.status(409).json({ error: 'Email already exists' });
    } else {
      res.status(500).json({ error: error.message });
    }
  }
});

// Mentor Applications endpoints
app.get('/api/mentor-applications', async (req, res) => {
  try {
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 10;
    const offset = (page - 1) * limit;

    const result = await pool.query(
      'SELECT * FROM mentor_applications ORDER BY created_at DESC LIMIT $1 OFFSET $2',
      [limit, offset]
    );

    const countResult = await pool.query('SELECT COUNT(*) FROM mentor_applications');
    const total = parseInt(countResult.rows[0].count);

    res.json({
      data: result.rows,
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit)
    });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

app.post('/api/mentor-applications', async (req, res) => {
  try {
    const {
      full_name, email, phone, company, job_title, industry,
      years_experience, company_size, business_problems,
      mentorship_experience, time_commitment, expectations, background
    } = req.body;

    const result = await pool.query(
      `INSERT INTO mentor_applications
       (full_name, email, phone, company, job_title, industry, years_experience,
        company_size, business_problems, mentorship_experience, time_commitment,
        expectations, background)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)
       RETURNING *`,
      [full_name, email, phone, company, job_title, industry, years_experience,
       company_size, business_problems, mentorship_experience, time_commitment,
       expectations, background]
    );

    res.status(201).json(result.rows[0]);
  } catch (error) {
    if (error.code === '23505') { // Unique constraint violation
      res.status(409).json({ error: 'Email already exists' });
    } else {
      res.status(500).json({ error: error.message });
    }
  }
});

// Update application
app.patch('/api/applications/:type/:id', async (req, res) => {
  try {
    const { type, id } = req.params;
    const { application_status, notes } = req.body;
    const table = type === 'student' ? 'student_applications' : 'mentor_applications';

    const result = await pool.query(
      `UPDATE ${table}
       SET application_status = $1, notes = $2, updated_at = CURRENT_TIMESTAMP
       WHERE id = $3
       RETURNING *`,
      [application_status, notes, id]
    );

    if (result.rows.length === 0) {
      return res.status(404).json({ error: 'Application not found' });
    }

    res.json(result.rows[0]);
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Start server
app.listen(PORT, () => {
  console.log(`🚀 ProspectForge API running on port ${PORT}`);
  console.log('📍 Endpoints:');
  console.log('  GET/POST /api/student-applications');
  console.log('  GET/POST /api/mentor-applications');
  console.log('  PATCH /api/applications/:type/:id');
  console.log('  GET /health');
});