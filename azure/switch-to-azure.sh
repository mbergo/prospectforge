#!/bin/bash

# Script to switch website to use Azure backend
echo "🔄 Switching to Azure backend..."

# Backup original files
echo "📦 Creating backups..."
cp ../js/waitlist.js ../js/waitlist-original.js 2>/dev/null || true
cp ../js/admin.js ../js/admin-original.js 2>/dev/null || true

# Copy Azure versions
echo "📝 Updating JavaScript files..."
cp ../js/waitlist-azure.js ../js/waitlist.js
cp ../js/admin-azure.js ../js/admin.js

# Update index.html to include config.js
echo "🔧 Adding config script to HTML files..."
for file in ../index.html ../student-waitlist.html ../mentor-waitlist.html ../admin.html; do
    if ! grep -q "config.js" "$file"; then
        sed -i '/<\/head>/i <script src="/js/config.js"></script>' "$file"
    fi
done

echo "✅ Switched to Azure backend!"
echo ""
echo "Next steps:"
echo "1. Run 'cd azure && ./deploy.sh' to deploy to Azure"
echo "2. The deployment script will update config.js with your Azure URLs"
echo "3. Test at the URL provided after deployment"