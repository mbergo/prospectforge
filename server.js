const express = require('express');
const path = require('path');
const app = express();
const PORT = process.env.PORT || 8080;

// Serve static files
app.use(express.static(__dirname));

// API health check
app.get('/api/health', (req, res) => {
  res.json({ status: 'ProspectForge running on GCP!' });
});

// Serve index.html for all routes
app.get('*', (req, res) => {
  res.sendFile(path.join(__dirname, 'index.html'));
});

app.listen(PORT, () => {
  console.log(`ProspectForge running on port ${PORT}`);
});
