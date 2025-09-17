#!/usr/bin/env node

const fs = require('fs').promises;
const path = require('path');
const sharp = require('sharp');

const ICON_SIZES = [
  { size: 72, purpose: 'any' },
  { size: 96, purpose: 'any' },
  { size: 128, purpose: 'any' },
  { size: 144, purpose: 'any' },
  { size: 152, purpose: 'any' },
  { size: 192, purpose: 'any maskable' },
  { size: 384, purpose: 'any' },
  { size: 512, purpose: 'any' },
  { size: 1024, purpose: 'any' },
];

const APPLE_SIZES = [57, 60, 72, 76, 114, 120, 144, 152, 180];

async function generateIcon(size, outputPath, maskable = false) {
  // Create a simple icon with ProspectForge branding
  const svg = `
    <svg width="${size}" height="${size}" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="bg" x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" style="stop-color:#007bff;stop-opacity:1" />
          <stop offset="100%" style="stop-color:#0056b3;stop-opacity:1" />
        </linearGradient>
      </defs>
      <rect width="${size}" height="${size}" fill="url(#bg)" rx="${maskable ? size * 0.2 : size * 0.1}"/>
      <text x="50%" y="45%" font-family="Inter, sans-serif" font-size="${size * 0.35}" font-weight="bold" fill="white" text-anchor="middle">PF</text>
      <text x="50%" y="70%" font-family="Inter, sans-serif" font-size="${size * 0.08}" fill="white" text-anchor="middle">ProspectForge</text>
    </svg>
  `;

  await sharp(Buffer.from(svg))
    .png()
    .toFile(outputPath);

  console.log(`  Generated: ${outputPath}`);
}

async function generateIcons() {
  const distDir = path.resolve(__dirname, '../dist');
  await fs.mkdir(distDir, { recursive: true });

  console.log('🎨 Generating PWA icons...\n');

  // Generate standard PWA icons
  for (const icon of ICON_SIZES) {
    const filename = `pwa-${icon.size}x${icon.size}.png`;
    const outputPath = path.join(distDir, filename);
    await generateIcon(icon.size, outputPath, icon.purpose.includes('maskable'));
  }

  // Generate Apple touch icons
  for (const size of APPLE_SIZES) {
    const filename = `apple-touch-icon-${size}x${size}.png`;
    const outputPath = path.join(distDir, filename);
    await generateIcon(size, outputPath);
  }

  // Generate favicon
  await generateIcon(32, path.join(distDir, 'favicon-32x32.png'));
  await generateIcon(16, path.join(distDir, 'favicon-16x16.png'));

  console.log('\n✅ PWA icons generated successfully!');
}

async function generateManifest() {
  const manifest = {
    name: 'ProspectForge',
    short_name: 'ProspectForge',
    description: 'Democratizing Access to Entrepreneurial Networks',
    theme_color: '#007bff',
    background_color: '#ffffff',
    display: 'standalone',
    orientation: 'portrait',
    scope: '/',
    start_url: '/',
    id: 'com.prospectforge.pwa',
    lang: 'en',
    dir: 'ltr',
    categories: ['business', 'education', 'productivity'],
    iarc_rating_id: 'e84b072d-71b6-4d3e-8de7-1b3d4d1c4b2a',
    related_applications: [],
    prefer_related_applications: false,
    icons: ICON_SIZES.map(icon => ({
      src: `/pwa-${icon.size}x${icon.size}.png`,
      sizes: `${icon.size}x${icon.size}`,
      type: 'image/png',
      purpose: icon.purpose
    })),
    screenshots: [
      {
        src: '/screenshots/desktop.png',
        sizes: '1920x1080',
        type: 'image/png',
        form_factor: 'wide',
        label: 'ProspectForge Homepage'
      },
      {
        src: '/screenshots/mobile.png',
        sizes: '750x1334',
        type: 'image/png',
        form_factor: 'narrow',
        label: 'ProspectForge Mobile View'
      }
    ],
    shortcuts: [
      {
        name: 'Join Waitlist',
        short_name: 'Join',
        description: 'Join the ProspectForge waitlist',
        url: '/student-waitlist.html',
        icons: [{ src: '/pwa-96x96.png', sizes: '96x96' }]
      },
      {
        name: 'View Problems',
        short_name: 'Problems',
        description: 'Browse business problems',
        url: '/problems.html',
        icons: [{ src: '/pwa-96x96.png', sizes: '96x96' }]
      }
    ],
    share_target: {
      action: '/share',
      method: 'POST',
      enctype: 'multipart/form-data',
      params: {
        title: 'title',
        text: 'text',
        url: 'url'
      }
    }
  };

  const distDir = path.resolve(__dirname, '../dist');
  await fs.writeFile(
    path.join(distDir, 'manifest.json'),
    JSON.stringify(manifest, null, 2)
  );

  console.log('📋 Generated manifest.json');
}

async function generateOfflinePage() {
  const offlineHtml = `<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>ProspectForge - Offline</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }
        body {
            font-family: 'Inter', -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
            background: linear-gradient(135deg, #007bff 0%, #0056b3 100%);
            color: white;
            height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            text-align: center;
            padding: 20px;
        }
        .offline-container {
            max-width: 600px;
            animation: fadeIn 0.5s ease-out;
        }
        @keyframes fadeIn {
            from { opacity: 0; transform: translateY(20px); }
            to { opacity: 1; transform: translateY(0); }
        }
        h1 {
            font-size: 2.5rem;
            margin-bottom: 1rem;
            font-weight: 700;
        }
        p {
            font-size: 1.2rem;
            margin-bottom: 2rem;
            opacity: 0.9;
        }
        .status {
            padding: 1rem 2rem;
            background: rgba(255, 255, 255, 0.2);
            border-radius: 8px;
            backdrop-filter: blur(10px);
            margin-bottom: 2rem;
        }
        button {
            padding: 1rem 2rem;
            font-size: 1.1rem;
            font-weight: 600;
            background: white;
            color: #007bff;
            border: none;
            border-radius: 8px;
            cursor: pointer;
            transition: transform 0.2s, box-shadow 0.2s;
        }
        button:hover {
            transform: translateY(-2px);
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.2);
        }
        .spinner {
            width: 40px;
            height: 40px;
            margin: 2rem auto;
            border: 4px solid rgba(255, 255, 255, 0.3);
            border-top: 4px solid white;
            border-radius: 50%;
            animation: spin 1s linear infinite;
        }
        @keyframes spin {
            0% { transform: rotate(0deg); }
            100% { transform: rotate(360deg); }
        }
    </style>
</head>
<body>
    <div class="offline-container">
        <h1>ProspectForge</h1>
        <div class="status">
            <p>You're currently offline</p>
        </div>
        <p>Don't worry, we'll automatically reconnect when you're back online.</p>
        <div class="spinner"></div>
        <button onclick="window.location.reload()">Try Again</button>
    </div>
    <script>
        // Auto-reload when back online
        window.addEventListener('online', () => {
            window.location.reload();
        });

        // Check connection every 5 seconds
        setInterval(() => {
            fetch('/').then(() => {
                window.location.reload();
            }).catch(() => {
                // Still offline
            });
        }, 5000);
    </script>
</body>
</html>`;

  const distDir = path.resolve(__dirname, '../dist');
  await fs.writeFile(path.join(distDir, 'offline.html'), offlineHtml);
  console.log('📄 Generated offline.html');
}

async function main() {
  await generateIcons();
  await generateManifest();
  await generateOfflinePage();
  console.log('\n🎉 PWA assets generated successfully!');
}

if (require.main === module) {
  main();
}