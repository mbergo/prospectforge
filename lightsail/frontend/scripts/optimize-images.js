#!/usr/bin/env node

const sharp = require('sharp');
const fs = require('fs').promises;
const path = require('path');

const SUPPORTED_FORMATS = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
const OUTPUT_FORMATS = ['webp', 'avif'];
const SIZES = [
  { suffix: '-sm', width: 640 },
  { suffix: '-md', width: 1024 },
  { suffix: '-lg', width: 1920 },
  { suffix: '-xl', width: 2560 }
];

async function findImages(dir) {
  const files = [];
  const items = await fs.readdir(dir, { withFileTypes: true });

  for (const item of items) {
    const fullPath = path.join(dir, item.name);

    if (item.isDirectory() && !item.name.includes('node_modules') && !item.name.includes('dist')) {
      files.push(...await findImages(fullPath));
    } else if (item.isFile()) {
      const ext = path.extname(item.name).toLowerCase();
      if (SUPPORTED_FORMATS.includes(ext)) {
        files.push(fullPath);
      }
    }
  }

  return files;
}

async function optimizeImage(inputPath) {
  const dir = path.dirname(inputPath);
  const ext = path.extname(inputPath);
  const name = path.basename(inputPath, ext);
  const optimizedDir = path.join(dir, 'optimized');

  // Create optimized directory if it doesn't exist
  await fs.mkdir(optimizedDir, { recursive: true });

  const image = sharp(inputPath);
  const metadata = await image.metadata();

  console.log(`Optimizing: ${inputPath}`);
  console.log(`  Original size: ${metadata.width}x${metadata.height}`);

  const promises = [];

  // Generate multiple sizes
  for (const size of SIZES) {
    if (metadata.width > size.width) {
      // Generate WebP versions
      const webpPath = path.join(optimizedDir, `${name}${size.suffix}.webp`);
      promises.push(
        image
          .clone()
          .resize(size.width, null, { withoutEnlargement: true })
          .webp({ quality: 85, effort: 6 })
          .toFile(webpPath)
          .then(() => console.log(`  Created: ${webpPath}`))
      );

      // Generate AVIF versions (better compression but less support)
      const avifPath = path.join(optimizedDir, `${name}${size.suffix}.avif`);
      promises.push(
        image
          .clone()
          .resize(size.width, null, { withoutEnlargement: true })
          .avif({ quality: 80, effort: 6 })
          .toFile(avifPath)
          .then(() => console.log(`  Created: ${avifPath}`))
      );

      // Keep optimized original format
      const originalFormatPath = path.join(optimizedDir, `${name}${size.suffix}${ext}`);
      if (ext === '.jpg' || ext === '.jpeg') {
        promises.push(
          image
            .clone()
            .resize(size.width, null, { withoutEnlargement: true })
            .jpeg({ quality: 85, progressive: true })
            .toFile(originalFormatPath)
            .then(() => console.log(`  Created: ${originalFormatPath}`))
        );
      } else if (ext === '.png') {
        promises.push(
          image
            .clone()
            .resize(size.width, null, { withoutEnlargement: true })
            .png({ compressionLevel: 9, adaptiveFiltering: true })
            .toFile(originalFormatPath)
            .then(() => console.log(`  Created: ${originalFormatPath}`))
        );
      }
    }
  }

  // Generate placeholder (LQIP - Low Quality Image Placeholder)
  const placeholderPath = path.join(optimizedDir, `${name}-placeholder.jpg`);
  promises.push(
    image
      .clone()
      .resize(20)
      .blur(5)
      .jpeg({ quality: 50 })
      .toFile(placeholderPath)
      .then(() => console.log(`  Created placeholder: ${placeholderPath}`))
  );

  await Promise.all(promises);
}

async function generateImageMap(baseDir) {
  const images = await findImages(baseDir);
  const imageMap = {};

  for (const imagePath of images) {
    const relativePath = path.relative(baseDir, imagePath);
    const dir = path.dirname(imagePath);
    const ext = path.extname(imagePath);
    const name = path.basename(imagePath, ext);
    const optimizedDir = path.join(dir, 'optimized');

    const sources = [];

    // Check what optimized versions exist
    try {
      const files = await fs.readdir(optimizedDir);

      for (const file of files) {
        if (file.startsWith(name)) {
          sources.push(path.join('optimized', file));
        }
      }

      if (sources.length > 0) {
        imageMap[relativePath] = {
          original: relativePath,
          optimized: sources
        };
      }
    } catch (e) {
      // Optimized directory doesn't exist
    }
  }

  // Write image map for use in build process
  await fs.writeFile(
    path.join(baseDir, 'image-map.json'),
    JSON.stringify(imageMap, null, 2)
  );

  console.log('\nImage map generated: image-map.json');

  return imageMap;
}

async function main() {
  const projectRoot = path.resolve(__dirname, '../../..');

  console.log('🖼️  Image Optimization Starting...\n');

  try {
    // Find all images
    const images = await findImages(projectRoot);
    console.log(`Found ${images.length} images to optimize\n`);

    // Optimize each image
    for (const imagePath of images) {
      await optimizeImage(imagePath);
    }

    // Generate image map
    await generateImageMap(projectRoot);

    console.log('\n✅ Image optimization complete!');

    // Calculate savings
    let originalSize = 0;
    let optimizedSize = 0;

    for (const imagePath of images) {
      const stats = await fs.stat(imagePath);
      originalSize += stats.size;

      const dir = path.dirname(imagePath);
      const optimizedDir = path.join(dir, 'optimized');

      try {
        const files = await fs.readdir(optimizedDir);
        for (const file of files) {
          const filePath = path.join(optimizedDir, file);
          const fileStats = await fs.stat(filePath);
          optimizedSize += fileStats.size;
        }
      } catch (e) {
        // No optimized versions
      }
    }

    if (originalSize > 0) {
      const savings = ((originalSize - optimizedSize) / originalSize * 100).toFixed(2);
      console.log(`\n📊 Statistics:`);
      console.log(`  Original total: ${(originalSize / 1024 / 1024).toFixed(2)} MB`);
      console.log(`  Optimized total: ${(optimizedSize / 1024 / 1024).toFixed(2)} MB`);
      console.log(`  Savings: ${savings}%`);
    }

  } catch (error) {
    console.error('Error during optimization:', error);
    process.exit(1);
  }
}

if (require.main === module) {
  main();
}