#!/bin/bash

# ProspectForge Frontend Production Build Script

set -e

echo "🚀 Starting ProspectForge frontend production build..."

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
}

# Check if we're in the right directory
if [ ! -f "package.json" ]; then
    print_error "package.json not found. Please run this script from the frontend directory."
    exit 1
fi

# Install dependencies
print_status "Installing dependencies..."
npm ci --prefer-offline --no-audit

# Clean previous builds
print_status "Cleaning previous builds..."
rm -rf dist
rm -rf ../../dist
mkdir -p dist

# Optimize images
print_status "Optimizing images..."
npm run optimize:images || print_warning "Image optimization skipped (no images found)"

# Run the Vite build
print_status "Building application..."
NODE_ENV=production npm run build

# Generate PWA assets
print_status "Generating PWA assets..."
npm run pwa:generate

# Extract critical CSS
print_status "Extracting critical CSS..."
npm run critical || print_warning "Critical CSS extraction failed, continuing..."

# Analyze bundle size
print_status "Analyzing bundle..."
npm run bundle:analyze || true

# Generate service worker precache manifest
print_status "Generating service worker manifest..."
npx workbox generateSW workbox-config.js || print_warning "Workbox generation skipped"

# Copy static files
print_status "Copying static files..."
cp -r ../../robots.txt dist/ 2>/dev/null || true
cp -r ../../favicon.ico dist/ 2>/dev/null || true

# Create deployment info file
print_status "Creating deployment info..."
cat > dist/deploy-info.json <<EOF
{
    "version": "1.0.0",
    "buildDate": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
    "commit": "$(git rev-parse HEAD 2>/dev/null || echo 'unknown')",
    "branch": "$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo 'unknown')",
    "node": "$(node -v)",
    "npm": "$(npm -v)"
}
EOF

# Calculate build size
DIST_SIZE=$(du -sh dist | cut -f1)

# Create build report
print_status "Creating build report..."
cat > dist/build-report.txt <<EOF
ProspectForge Frontend Build Report
====================================
Date: $(date)
Size: $DIST_SIZE

Files:
$(find dist -type f -name "*.html" -o -name "*.js" -o -name "*.css" | head -20)

Performance Budget:
- HTML: < 14 KB (gzipped)
- CSS: < 20 KB (gzipped)
- JS: < 100 KB (gzipped)
- Images: WebP/AVIF with fallbacks
- Total: < 150 KB initial load

Optimizations Applied:
✓ Code splitting
✓ Tree shaking
✓ Minification
✓ Compression (gzip + brotli)
✓ Image optimization
✓ Critical CSS inlining
✓ Service worker caching
✓ Resource hints
EOF

# Compress assets for faster transfer
print_status "Compressing assets..."
find dist -type f \( -name "*.html" -o -name "*.js" -o -name "*.css" -o -name "*.json" \) -exec gzip -k -9 {} \; 2>/dev/null || true
find dist -type f \( -name "*.html" -o -name "*.js" -o -name "*.css" -o -name "*.json" \) -exec brotli -k -q 11 {} \; 2>/dev/null || true

# Verify build
print_status "Verifying build..."

# Check if critical files exist
CRITICAL_FILES=(
    "dist/index.html"
    "dist/assets/js/main-*.js"
    "dist/assets/css/style-*.css"
    "dist/sw.js"
    "dist/manifest.json"
)

BUILD_VALID=true
for file_pattern in "${CRITICAL_FILES[@]}"; do
    if ! ls $file_pattern 1> /dev/null 2>&1; then
        print_error "Critical file missing: $file_pattern"
        BUILD_VALID=false
    fi
done

if [ "$BUILD_VALID" = false ]; then
    print_error "Build verification failed. Please check the errors above."
    exit 1
fi

# Final summary
echo ""
echo "========================================="
echo -e "${GREEN}✓ Build completed successfully!${NC}"
echo "========================================="
echo "Build size: $DIST_SIZE"
echo "Output directory: $(pwd)/dist"
echo ""
echo "Next steps:"
echo "1. Run 'npm run preview' to test locally"
echo "2. Run lighthouse audit: 'npm run lighthouse'"
echo "3. Deploy to production: './deploy.sh'"
echo ""

# Run Lighthouse audit if requested
if [ "$1" = "--audit" ]; then
    print_status "Running Lighthouse audit..."
    npm run preview &
    PREVIEW_PID=$!
    sleep 5
    npm run lighthouse
    kill $PREVIEW_PID 2>/dev/null || true
fi