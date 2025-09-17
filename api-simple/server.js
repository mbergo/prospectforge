const express = require('express');
const { MongoClient } = require('mongodb');
const cors = require('cors');
const bodyParser = require('body-parser');

const app = express();
const PORT = process.env.PORT || 3000;

// MongoDB connection
const mongoUrl = process.env.DATABASE_URL || 'mongodb://localhost:27017/prospectforge';
let db;

// Middleware
app.use(cors({ origin: '*' })); // Open CORS for demo
app.use(bodyParser.json());

// Connect to MongoDB
MongoClient.connect(mongoUrl, { useUnifiedTopology: true })
  .then(client => {
    console.log('Connected to MongoDB');
    db = client.db('prospectforge');
  })
  .catch(error => console.error('MongoDB connection error:', error));

// Health check
app.get('/health', (req, res) => {
  res.json({ status: 'healthy', database: db ? 'connected' : 'disconnected' });
});

// Student Applications endpoints
app.get('/api/student-applications', async (req, res) => {
  try {
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 10;
    const skip = (page - 1) * limit;

    const applications = await db.collection('student_applications')
      .find({})
      .skip(skip)
      .limit(limit)
      .toArray();

    const total = await db.collection('student_applications').countDocuments();

    res.json({
      data: applications,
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
    const application = {
      ...req.body,
      application_status: 'pending',
      created_at: new Date(),
      updated_at: new Date()
    };

    const result = await db.collection('student_applications').insertOne(application);
    res.status(201).json({ id: result.insertedId, ...application });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Mentor Applications endpoints
app.get('/api/mentor-applications', async (req, res) => {
  try {
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 10;
    const skip = (page - 1) * limit;

    const applications = await db.collection('mentor_applications')
      .find({})
      .skip(skip)
      .limit(limit)
      .toArray();

    const total = await db.collection('mentor_applications').countDocuments();

    res.json({
      data: applications,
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
    const application = {
      ...req.body,
      application_status: 'pending',
      created_at: new Date(),
      updated_at: new Date()
    };

    const result = await db.collection('mentor_applications').insertOne(application);
    res.status(201).json({ id: result.insertedId, ...application });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Update application
app.patch('/api/applications/:type/:id', async (req, res) => {
  try {
    const { type, id } = req.params;
    const collection = type === 'student' ? 'student_applications' : 'mentor_applications';

    const update = {
      $set: {
        ...req.body,
        updated_at: new Date()
      }
    };

    const result = await db.collection(collection).updateOne(
      { _id: new require('mongodb').ObjectId(id) },
      update
    );

    if (result.matchedCount === 0) {
      return res.status(404).json({ error: 'Application not found' });
    }

    res.json({ success: true });
  } catch (error) {
    res.status(500).json({ error: error.message });
  }
});

// Start server
app.listen(PORT, () => {
  console.log(`API server running on port ${PORT}`);
  console.log('Endpoints:');
  console.log('  GET/POST /api/student-applications');
  console.log('  GET/POST /api/mentor-applications');
  console.log('  PATCH /api/applications/:type/:id');
});