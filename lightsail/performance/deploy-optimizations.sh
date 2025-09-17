#!/bin/bash

# ProspectForge Performance Optimization Deployment Script
# Applies all performance configurations to AWS Lightsail instance

set -e

# Configuration
REMOTE_HOST="3.233.166.164"
REMOTE_USER="ubuntu"
LOCAL_DIR="/home/mbergo/github/website"
REMOTE_DIR="/var/www/html"
SSH_KEY=""  # Set your SSH key path if needed

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to execute remote command
remote_exec() {
    local command="$1"
    local ssh_opts=""

    if [ ! -z "$SSH_KEY" ]; then
        ssh_opts="-i $SSH_KEY"
    fi

    ssh $ssh_opts "$REMOTE_USER@$REMOTE_HOST" "$command"
}

# Function to copy files to remote server
remote_copy() {
    local local_path="$1"
    local remote_path="$2"
    local ssh_opts=""

    if [ ! -z "$SSH_KEY" ]; then
        ssh_opts="-i $SSH_KEY"
    fi

    scp $ssh_opts -r "$local_path" "$REMOTE_USER@$REMOTE_HOST:$remote_path"
}

# Check connection to server
check_connection() {
    print_status "Checking connection to $REMOTE_HOST..."

    if remote_exec "echo 'Connection successful'"; then
        print_status "Connection established successfully"
    else
        print_error "Cannot connect to $REMOTE_HOST"
        print_error "Please check:"
        print_error "1. Server is running and accessible"
        print_error "2. SSH key is configured correctly"
        print_error "3. Security group allows SSH (port 22)"
        exit 1
    fi
}

# Test server response
test_server_response() {
    print_status "Testing server response..."

    local response_code=$(curl -s -o /dev/null -w "%{http_code}" "http://$REMOTE_HOST" || echo "000")

    if [ "$response_code" = "200" ]; then
        print_status "Server is responding correctly (HTTP 200)"
    elif [ "$response_code" = "000" ]; then
        print_warning "Server is not responding - may need to start services"
    else
        print_warning "Server returned HTTP $response_code"
    fi
}

# Deploy website files
deploy_website() {
    print_status "Deploying website files..."

    # Create backup of current deployment
    remote_exec "sudo cp -r $REMOTE_DIR $REMOTE_DIR.backup.$(date +%Y%m%d-%H%M%S) 2>/dev/null || true"

    # Copy main website files
    print_status "Copying HTML, CSS, and JS files..."
    remote_copy "$LOCAL_DIR/*.html" "$REMOTE_DIR/"
    remote_copy "$LOCAL_DIR/css/" "$REMOTE_DIR/"
    remote_copy "$LOCAL_DIR/js/" "$REMOTE_DIR/"

    # Set proper permissions
    remote_exec "sudo chown -R www-data:www-data $REMOTE_DIR"
    remote_exec "sudo chmod -R 755 $REMOTE_DIR"

    print_status "Website files deployed successfully"
}

# Deploy performance configurations
deploy_performance_configs() {
    print_status "Deploying performance configurations..."

    # Copy performance files to temporary location
    remote_copy "$LOCAL_DIR/lightsail/performance/" "/tmp/performance/"

    # Move server files to correct location
    remote_exec "sudo cp /tmp/performance/server.js $REMOTE_DIR/"
    remote_exec "sudo cp /tmp/performance/package.json $REMOTE_DIR/"
    remote_exec "sudo cp /tmp/performance/ecosystem.config.js $REMOTE_DIR/"

    # Install Node.js dependencies
    print_status "Installing Node.js dependencies..."
    remote_exec "cd $REMOTE_DIR && sudo npm install --production"

    # Copy Nginx configuration
    print_status "Updating Nginx configuration..."
    remote_exec "sudo cp /tmp/performance/nginx.conf /etc/nginx/nginx.conf"

    # Test Nginx configuration
    if remote_exec "sudo nginx -t"; then
        print_status "Nginx configuration is valid"
    else
        print_error "Nginx configuration is invalid"
        remote_exec "sudo cp /etc/nginx/nginx.conf.backup /etc/nginx/nginx.conf 2>/dev/null || true"
        exit 1
    fi

    # Copy monitoring script
    remote_exec "sudo cp /tmp/performance/performance-monitor.sh /usr/local/bin/"
    remote_exec "sudo chmod +x /usr/local/bin/performance-monitor.sh"

    print_status "Performance configurations deployed"
}

# Setup and start services
setup_services() {
    print_status "Setting up and starting services..."

    # Stop existing PM2 processes
    remote_exec "pm2 stop all 2>/dev/null || true"
    remote_exec "pm2 delete all 2>/dev/null || true"

    # Start new PM2 processes
    remote_exec "cd $REMOTE_DIR && pm2 start ecosystem.config.js --env production"
    remote_exec "pm2 save"

    # Restart Nginx
    remote_exec "sudo systemctl restart nginx"

    # Start monitoring
    remote_exec "sudo crontab -l | grep -v performance-monitor.sh | sudo crontab - 2>/dev/null || true"
    remote_exec "echo '*/5 * * * * /usr/local/bin/performance-monitor.sh monitor' | sudo crontab -"

    print_status "Services started successfully"
}

# Run performance tests
run_performance_tests() {
    print_status "Running performance tests..."

    # Wait for services to fully start
    sleep 10

    # Test basic connectivity
    local health_check=$(curl -s "http://$REMOTE_HOST:3000/health" | grep -o '"status":"healthy"' || echo "")
    if [ ! -z "$health_check" ]; then
        print_status "Health check passed"
    else
        print_warning "Health check failed - services may still be starting"
    fi

    # Run quick benchmark
    print_status "Running quick performance benchmark..."
    cd "$LOCAL_DIR/lightsail/performance"
    if command -v node >/dev/null 2>&1; then
        node benchmark.js "http://$REMOTE_HOST:3000" 2>/dev/null || print_warning "Benchmark failed"
    fi

    # Test page load times
    print_status "Testing page load times..."
    local load_time=$(curl -o /dev/null -s -w "%{time_total}" "http://$REMOTE_HOST")
    print_status "Homepage load time: ${load_time}s"

    if (( $(echo "$load_time > 2.0" | bc -l) )); then
        print_warning "Page load time is slow (>${load_time}s)"
    else
        print_status "Page load time is acceptable"
    fi
}

# Setup CloudFront (optional)
setup_cloudfront() {
    print_status "CloudFront setup information:"
    echo "To setup CloudFront CDN:"
    echo "1. Go to AWS CloudFront console"
    echo "2. Create a new distribution"
    echo "3. Use origin domain: $REMOTE_HOST"
    echo "4. Use the configuration in cloudfront-config.json"
    echo "5. Update DNS to point to CloudFront distribution"
    echo
    print_status "CloudFront config available at: $LOCAL_DIR/lightsail/performance/cloudfront-config.json"
}

# Generate deployment report
generate_report() {
    print_status "Generating deployment report..."

    local report_file="/tmp/deployment-report-$(date +%Y%m%d-%H%M%S).txt"

    {
        echo "ProspectForge Performance Optimization Deployment Report"
        echo "======================================================="
        echo "Timestamp: $(date)"
        echo "Server: $REMOTE_HOST"
        echo "User: $REMOTE_USER"
        echo
        echo "Deployment Status:"
        echo "- Website files: Deployed"
        echo "- Performance configs: Deployed"
        echo "- Services: Started"
        echo "- Monitoring: Enabled"
        echo
        echo "Service Status:"
        remote_exec "pm2 list" 2>/dev/null || echo "PM2 status unavailable"
        echo
        echo "Nginx Status:"
        remote_exec "sudo systemctl status nginx --no-pager -l" 2>/dev/null || echo "Nginx status unavailable"
        echo
        echo "Performance Metrics:"
        remote_exec "/usr/local/bin/performance-monitor.sh metrics" 2>/dev/null || echo "Metrics unavailable"
        echo
        echo "Next Steps:"
        echo "1. Monitor performance with: ssh $REMOTE_USER@$REMOTE_HOST '/usr/local/bin/performance-monitor.sh monitor'"
        echo "2. View PM2 logs: ssh $REMOTE_USER@$REMOTE_HOST 'pm2 logs'"
        echo "3. Check Nginx logs: ssh $REMOTE_USER@$REMOTE_HOST 'sudo tail -f /var/log/nginx/error.log'"
        echo "4. Setup SSL: ssh $REMOTE_USER@$REMOTE_HOST 'sudo certbot --nginx -d yourdomain.com'"
        echo "5. Setup CloudFront CDN for global performance"

    } > "$report_file"

    print_status "Report saved to: $report_file"
    cat "$report_file"
}

# Main deployment function
main() {
    print_status "Starting ProspectForge performance optimization deployment..."
    print_status "Target server: $REMOTE_HOST"
    echo

    check_connection
    test_server_response
    deploy_website
    deploy_performance_configs
    setup_services
    run_performance_tests
    setup_cloudfront
    generate_report

    print_status "=================================================="
    print_status "Deployment completed successfully!"
    print_status "=================================================="
    echo
    print_status "Your optimized ProspectForge application is now running at:"
    print_status "http://$REMOTE_HOST"
    echo
    print_status "Performance monitoring is active and will run every 5 minutes"
    print_status "Check server status: ssh $REMOTE_USER@$REMOTE_HOST '/usr/local/bin/performance-monitor.sh monitor'"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--host)
            REMOTE_HOST="$2"
            shift 2
            ;;
        -u|--user)
            REMOTE_USER="$2"
            shift 2
            ;;
        -k|--key)
            SSH_KEY="$2"
            shift 2
            ;;
        --help)
            echo "Usage: $0 [options]"
            echo "Options:"
            echo "  -h, --host HOST    Remote host (default: $REMOTE_HOST)"
            echo "  -u, --user USER    Remote user (default: $REMOTE_USER)"
            echo "  -k, --key KEY      SSH key path"
            echo "  --help             Show this help"
            exit 0
            ;;
        *)
            print_error "Unknown option: $1"
            exit 1
            ;;
    esac
done

# Run main function
main "$@"