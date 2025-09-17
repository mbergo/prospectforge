#!/bin/bash

# ProspectForge Frontend Deployment Script for AWS Lightsail

set -e

# Configuration
INSTANCE_IP="${LIGHTSAIL_IP:-YOUR_LIGHTSAIL_IP}"
SSH_KEY="${SSH_KEY_PATH:-~/.ssh/lightsail-key.pem}"
REMOTE_USER="${REMOTE_USER:-ubuntu}"
REMOTE_PATH="/var/www/html"
BACKUP_PATH="/var/backups/prospectforge"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() {
    echo -e "${GREEN}✓${NC} $1"
}

print_error() {
    echo -e "${RED}✗${NC} $1"
}

print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

# Check prerequisites
check_prerequisites() {
    print_info "Checking prerequisites..."

    if [ ! -f "$SSH_KEY" ]; then
        print_error "SSH key not found at $SSH_KEY"
        exit 1
    fi

    if [ ! -d "dist" ]; then
        print_error "Build directory not found. Run './build.sh' first."
        exit 1
    fi

    if [ -z "$INSTANCE_IP" ] || [ "$INSTANCE_IP" = "YOUR_LIGHTSAIL_IP" ]; then
        print_error "Please set LIGHTSAIL_IP environment variable"
        exit 1
    fi

    print_status "Prerequisites check passed"
}

# Create deployment package
create_package() {
    print_info "Creating deployment package..."

    rm -f prospectforge-frontend.tar.gz
    tar -czf prospectforge-frontend.tar.gz -C dist .

    PACKAGE_SIZE=$(du -sh prospectforge-frontend.tar.gz | cut -f1)
    print_status "Package created: prospectforge-frontend.tar.gz ($PACKAGE_SIZE)"
}

# Deploy to Lightsail
deploy() {
    print_info "Deploying to Lightsail instance at $INSTANCE_IP..."

    # Create backup on remote
    print_info "Creating backup on remote server..."
    ssh -i "$SSH_KEY" "$REMOTE_USER@$INSTANCE_IP" "
        sudo mkdir -p $BACKUP_PATH
        if [ -d '$REMOTE_PATH' ]; then
            sudo tar -czf '$BACKUP_PATH/backup-\$(date +%Y%m%d-%H%M%S).tar.gz' -C '$REMOTE_PATH' .
            sudo ls -lh '$BACKUP_PATH' | tail -5
        fi
    "

    # Upload package
    print_info "Uploading package..."
    scp -i "$SSH_KEY" prospectforge-frontend.tar.gz "$REMOTE_USER@$INSTANCE_IP:/tmp/"

    # Deploy on remote
    print_info "Deploying on remote server..."
    ssh -i "$SSH_KEY" "$REMOTE_USER@$INSTANCE_IP" "
        # Stop nginx during deployment
        sudo systemctl stop nginx || true

        # Clear old files (except .well-known for SSL)
        sudo find $REMOTE_PATH -mindepth 1 -not -path '*/.well-known*' -delete 2>/dev/null || true

        # Extract new files
        sudo tar -xzf /tmp/prospectforge-frontend.tar.gz -C $REMOTE_PATH

        # Set correct permissions
        sudo chown -R www-data:www-data $REMOTE_PATH
        sudo find $REMOTE_PATH -type f -exec chmod 644 {} \;
        sudo find $REMOTE_PATH -type d -exec chmod 755 {} \;

        # Update nginx configuration if provided
        if [ -f '$REMOTE_PATH/nginx.conf' ]; then
            sudo cp '$REMOTE_PATH/nginx.conf' /etc/nginx/sites-available/prospectforge
            sudo ln -sf /etc/nginx/sites-available/prospectforge /etc/nginx/sites-enabled/
            sudo nginx -t
        fi

        # Start nginx
        sudo systemctl start nginx
        sudo systemctl reload nginx

        # Clean up
        rm -f /tmp/prospectforge-frontend.tar.gz

        echo 'Deployment completed on remote server'
    "

    print_status "Deployment completed successfully"
}

# Health check
health_check() {
    print_info "Running health check..."

    # Check HTTP status
    HTTP_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://$INSTANCE_IP/health" || echo "000")

    if [ "$HTTP_STATUS" = "200" ]; then
        print_status "Health check passed (HTTP $HTTP_STATUS)"
    else
        print_error "Health check failed (HTTP $HTTP_STATUS)"
        return 1
    fi

    # Check main page
    MAIN_PAGE_STATUS=$(curl -s -o /dev/null -w "%{http_code}" "http://$INSTANCE_IP/" || echo "000")

    if [ "$MAIN_PAGE_STATUS" = "200" ]; then
        print_status "Main page accessible (HTTP $MAIN_PAGE_STATUS)"
    else
        print_error "Main page not accessible (HTTP $MAIN_PAGE_STATUS)"
        return 1
    fi

    return 0
}

# Performance test
performance_test() {
    print_info "Running performance test..."

    # Test with curl
    print_info "Page load times:"

    for page in "/" "/problems.html" "/mission.html"; do
        TIME=$(curl -s -o /dev/null -w "%{time_total}" "http://$INSTANCE_IP$page")
        TIME_MS=$(echo "$TIME * 1000" | bc | cut -d. -f1)
        echo "  $page: ${TIME_MS}ms"
    done

    # Run Lighthouse if available
    if command -v lighthouse &> /dev/null; then
        print_info "Running Lighthouse audit..."
        lighthouse "http://$INSTANCE_IP" \
            --output json \
            --output-path ./lighthouse-report.json \
            --only-categories=performance,accessibility,best-practices,seo \
            --chrome-flags="--headless" \
            --quiet

        if [ -f "lighthouse-report.json" ]; then
            PERFORMANCE_SCORE=$(jq '.categories.performance.score * 100' lighthouse-report.json)
            ACCESSIBILITY_SCORE=$(jq '.categories.accessibility.score * 100' lighthouse-report.json)
            BEST_PRACTICES_SCORE=$(jq '.categories["best-practices"].score * 100' lighthouse-report.json)
            SEO_SCORE=$(jq '.categories.seo.score * 100' lighthouse-report.json)

            echo ""
            echo "Lighthouse Scores:"
            echo "  Performance: ${PERFORMANCE_SCORE}%"
            echo "  Accessibility: ${ACCESSIBILITY_SCORE}%"
            echo "  Best Practices: ${BEST_PRACTICES_SCORE}%"
            echo "  SEO: ${SEO_SCORE}%"
        fi
    fi
}

# Rollback function
rollback() {
    print_info "Rolling back to previous version..."

    ssh -i "$SSH_KEY" "$REMOTE_USER@$INSTANCE_IP" "
        # Get latest backup
        LATEST_BACKUP=\$(ls -t $BACKUP_PATH/backup-*.tar.gz 2>/dev/null | head -1)

        if [ -z \"\$LATEST_BACKUP\" ]; then
            echo 'No backup found for rollback'
            exit 1
        fi

        echo \"Rolling back to: \$LATEST_BACKUP\"

        # Stop nginx
        sudo systemctl stop nginx

        # Clear current deployment
        sudo find $REMOTE_PATH -mindepth 1 -not -path '*/.well-known*' -delete

        # Restore backup
        sudo tar -xzf \"\$LATEST_BACKUP\" -C $REMOTE_PATH

        # Set permissions
        sudo chown -R www-data:www-data $REMOTE_PATH

        # Start nginx
        sudo systemctl start nginx

        echo 'Rollback completed'
    "

    print_status "Rollback completed"
}

# Main deployment flow
main() {
    echo "========================================="
    echo "ProspectForge Frontend Deployment"
    echo "========================================="
    echo "Target: $INSTANCE_IP"
    echo "========================================="

    # Parse arguments
    case "${1:-deploy}" in
        deploy)
            check_prerequisites
            create_package
            deploy

            if health_check; then
                performance_test
                print_status "Deployment successful! 🎉"
                echo ""
                echo "Access your site at: http://$INSTANCE_IP"
                echo "Or: https://pf.wfservices.dev"
            else
                print_error "Health check failed. Rolling back..."
                rollback
                exit 1
            fi
            ;;
        rollback)
            rollback
            ;;
        health)
            health_check
            ;;
        test)
            performance_test
            ;;
        *)
            echo "Usage: $0 [deploy|rollback|health|test]"
            exit 1
            ;;
    esac

    # Clean up local package
    rm -f prospectforge-frontend.tar.gz
}

# Run main function
main "$@"