// ProspectForge Performance Benchmark Script
// Tests various performance metrics and generates optimization recommendations

const http = require('http');
const https = require('https');
const { performance } = require('perf_hooks');
const fs = require('fs').promises;

class PerformanceBenchmark {
  constructor(baseUrl = 'http://localhost:3000') {
    this.baseUrl = baseUrl;
    this.results = {
      timestamp: new Date().toISOString(),
      baseUrl: baseUrl,
      tests: {}
    };
  }

  // Make HTTP request and measure performance
  async makeRequest(path = '/', method = 'GET', data = null) {
    return new Promise((resolve, reject) => {
      const url = new URL(path, this.baseUrl);
      const isHttps = url.protocol === 'https:';
      const client = isHttps ? https : http;

      const options = {
        hostname: url.hostname,
        port: url.port || (isHttps ? 443 : 80),
        path: url.pathname + url.search,
        method: method,
        headers: {
          'User-Agent': 'ProspectForge-Benchmark/1.0'
        }
      };

      if (data) {
        options.headers['Content-Type'] = 'application/json';
        options.headers['Content-Length'] = Buffer.byteLength(data);
      }

      const startTime = performance.now();
      const req = client.request(options, (res) => {
        let responseData = '';
        let firstByteTime = null;

        res.on('data', (chunk) => {
          if (firstByteTime === null) {
            firstByteTime = performance.now();
          }
          responseData += chunk;
        });

        res.on('end', () => {
          const endTime = performance.now();
          const totalTime = endTime - startTime;
          const timeToFirstByte = firstByteTime ? firstByteTime - startTime : totalTime;

          resolve({
            statusCode: res.statusCode,
            headers: res.headers,
            data: responseData,
            timing: {
              total: totalTime,
              timeToFirstByte: timeToFirstByte,
              contentLength: Buffer.byteLength(responseData)
            }
          });
        });
      });

      req.on('error', reject);

      if (data) {
        req.write(data);
      }

      req.end();
    });
  }

  // Test basic page load performance
  async testPageLoad() {
    console.log('Testing page load performance...');

    const pages = [
      '/',
      '/problems.html',
      '/student-waitlist.html',
      '/mentor-waitlist.html',
      '/mission.html'
    ];

    const results = {};

    for (const page of pages) {
      try {
        const result = await this.makeRequest(page);
        results[page] = {
          statusCode: result.statusCode,
          loadTime: result.timing.total,
          timeToFirstByte: result.timing.timeToFirstByte,
          contentSize: result.timing.contentLength,
          transferRate: (result.timing.contentLength / result.timing.total * 1000).toFixed(2) // bytes/second
        };

        console.log(`  ${page}: ${result.timing.total.toFixed(2)}ms (${result.statusCode})`);
      } catch (error) {
        results[page] = { error: error.message };
        console.log(`  ${page}: ERROR - ${error.message}`);
      }
    }

    this.results.tests.pageLoad = results;
    return results;
  }

  // Test static asset performance
  async testStaticAssets() {
    console.log('Testing static asset performance...');

    const assets = [
      '/css/style.css',
      '/js/main.js',
      '/js/waitlist.js'
    ];

    const results = {};

    for (const asset of assets) {
      try {
        const result = await this.makeRequest(asset);
        results[asset] = {
          statusCode: result.statusCode,
          loadTime: result.timing.total,
          contentSize: result.timing.contentLength,
          cacheHeaders: {
            cacheControl: result.headers['cache-control'],
            etag: result.headers['etag'],
            lastModified: result.headers['last-modified']
          },
          compression: result.headers['content-encoding']
        };

        console.log(`  ${asset}: ${result.timing.total.toFixed(2)}ms (${result.timing.contentLength} bytes)`);
      } catch (error) {
        results[asset] = { error: error.message };
        console.log(`  ${asset}: ERROR - ${error.message}`);
      }
    }

    this.results.tests.staticAssets = results;
    return results;
  }

  // Test API endpoint performance
  async testAPIPerformance() {
    console.log('Testing API performance...');

    const endpoints = [
      { path: '/health', method: 'GET' },
      { path: '/api/metrics', method: 'GET' }
    ];

    const results = {};

    for (const endpoint of endpoints) {
      try {
        const result = await this.makeRequest(endpoint.path, endpoint.method);
        results[`${endpoint.method} ${endpoint.path}`] = {
          statusCode: result.statusCode,
          responseTime: result.timing.total,
          timeToFirstByte: result.timing.timeToFirstByte,
          responseSize: result.timing.contentLength
        };

        console.log(`  ${endpoint.method} ${endpoint.path}: ${result.timing.total.toFixed(2)}ms`);
      } catch (error) {
        results[`${endpoint.method} ${endpoint.path}`] = { error: error.message };
        console.log(`  ${endpoint.method} ${endpoint.path}: ERROR - ${error.message}`);
      }
    }

    this.results.tests.apiPerformance = results;
    return results;
  }

  // Test concurrent request handling
  async testConcurrentRequests() {
    console.log('Testing concurrent request handling...');

    const concurrentLevels = [1, 5, 10, 20];
    const results = {};

    for (const level of concurrentLevels) {
      console.log(`  Testing ${level} concurrent requests...`);

      const promises = [];
      const startTime = performance.now();

      for (let i = 0; i < level; i++) {
        promises.push(this.makeRequest('/health'));
      }

      try {
        const responses = await Promise.all(promises);
        const endTime = performance.now();
        const totalTime = endTime - startTime;

        const successful = responses.filter(r => r.statusCode === 200).length;
        const avgResponseTime = responses.reduce((sum, r) => sum + r.timing.total, 0) / responses.length;

        results[`${level}_concurrent`] = {
          totalTime: totalTime,
          successfulRequests: successful,
          totalRequests: level,
          successRate: (successful / level * 100).toFixed(2),
          avgResponseTime: avgResponseTime.toFixed(2),
          requestsPerSecond: (level / (totalTime / 1000)).toFixed(2)
        };

        console.log(`    Success rate: ${results[`${level}_concurrent`].successRate}%`);
        console.log(`    Avg response time: ${avgResponseTime.toFixed(2)}ms`);
      } catch (error) {
        results[`${level}_concurrent`] = { error: error.message };
        console.log(`    ERROR: ${error.message}`);
      }
    }

    this.results.tests.concurrentRequests = results;
    return results;
  }

  // Test form submission performance
  async testFormSubmission() {
    console.log('Testing form submission performance...');

    const testData = JSON.stringify({
      firstName: 'Test',
      lastName: 'User',
      email: 'test@example.com',
      phone: '555-0123',
      university: 'Test University',
      graduationYear: '2023',
      major: 'Computer Science',
      currentSituation: 'unemployed',
      careerGoals: 'Software development',
      timeCommitment: 'full-time',
      learningStyle: 'hands-on',
      previousExperience: 'Some internships'
    });

    const endpoints = [
      '/api/student-applications',
      '/api/mentor-applications'
    ];

    const results = {};

    for (const endpoint of endpoints) {
      try {
        const result = await this.makeRequest(endpoint, 'POST', testData);
        results[endpoint] = {
          statusCode: result.statusCode,
          responseTime: result.timing.total,
          success: result.statusCode >= 200 && result.statusCode < 300
        };

        console.log(`  POST ${endpoint}: ${result.timing.total.toFixed(2)}ms (${result.statusCode})`);
      } catch (error) {
        results[endpoint] = { error: error.message };
        console.log(`  POST ${endpoint}: ERROR - ${error.message}`);
      }
    }

    this.results.tests.formSubmission = results;
    return results;
  }

  // Generate performance report
  generateReport() {
    console.log('\n=== Performance Benchmark Report ===');
    console.log(`Timestamp: ${this.results.timestamp}`);
    console.log(`Base URL: ${this.results.baseUrl}`);
    console.log('\n--- Summary ---');

    // Calculate averages and find issues
    const issues = [];
    const recommendations = [];

    // Page Load Analysis
    if (this.results.tests.pageLoad) {
      const pageTimes = Object.values(this.results.tests.pageLoad)
        .filter(p => !p.error)
        .map(p => p.loadTime);

      if (pageTimes.length > 0) {
        const avgPageLoad = pageTimes.reduce((a, b) => a + b, 0) / pageTimes.length;
        console.log(`Average page load time: ${avgPageLoad.toFixed(2)}ms`);

        if (avgPageLoad > 2000) {
          issues.push('Slow page load times');
          recommendations.push('Enable Nginx caching and compression');
          recommendations.push('Optimize static assets');
        }
      }
    }

    // API Performance Analysis
    if (this.results.tests.apiPerformance) {
      const apiTimes = Object.values(this.results.tests.apiPerformance)
        .filter(a => !a.error)
        .map(a => a.responseTime);

      if (apiTimes.length > 0) {
        const avgApiTime = apiTimes.reduce((a, b) => a + b, 0) / apiTimes.length;
        console.log(`Average API response time: ${avgApiTime.toFixed(2)}ms`);

        if (avgApiTime > 500) {
          issues.push('Slow API responses');
          recommendations.push('Optimize database queries');
          recommendations.push('Add API response caching');
        }
      }
    }

    // Concurrent Request Analysis
    if (this.results.tests.concurrentRequests) {
      const concurrent20 = this.results.tests.concurrentRequests['20_concurrent'];
      if (concurrent20 && !concurrent20.error) {
        console.log(`20 concurrent requests success rate: ${concurrent20.successRate}%`);

        if (parseFloat(concurrent20.successRate) < 95) {
          issues.push('Poor concurrent request handling');
          recommendations.push('Increase PM2 cluster instances');
          recommendations.push('Optimize server configuration');
        }
      }
    }

    // Print issues and recommendations
    if (issues.length > 0) {
      console.log('\n--- Issues Detected ---');
      issues.forEach((issue, i) => console.log(`${i + 1}. ${issue}`));
    }

    if (recommendations.length > 0) {
      console.log('\n--- Recommendations ---');
      recommendations.forEach((rec, i) => console.log(`${i + 1}. ${rec}`));
    }

    if (issues.length === 0) {
      console.log('\n✅ No major performance issues detected!');
    }

    return {
      issues,
      recommendations,
      summary: this.results
    };
  }

  // Save results to file
  async saveResults(filename = 'benchmark-results.json') {
    try {
      await fs.writeFile(filename, JSON.stringify(this.results, null, 2));
      console.log(`\nResults saved to: ${filename}`);
    } catch (error) {
      console.error(`Error saving results: ${error.message}`);
    }
  }

  // Run all benchmarks
  async runAllTests() {
    console.log('Starting ProspectForge performance benchmark...\n');

    try {
      await this.testPageLoad();
      await this.testStaticAssets();
      await this.testAPIPerformance();
      await this.testConcurrentRequests();
      await this.testFormSubmission();

      const report = this.generateReport();
      await this.saveResults();

      return report;
    } catch (error) {
      console.error('Benchmark failed:', error.message);
      throw error;
    }
  }
}

// Run benchmark if called directly
if (require.main === module) {
  const baseUrl = process.argv[2] || 'http://localhost:3000';
  const benchmark = new PerformanceBenchmark(baseUrl);

  benchmark.runAllTests()
    .then(() => {
      console.log('\nBenchmark completed successfully!');
      process.exit(0);
    })
    .catch((error) => {
      console.error('Benchmark failed:', error);
      process.exit(1);
    });
}

module.exports = PerformanceBenchmark;