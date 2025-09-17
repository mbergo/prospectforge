#!/bin/bash

# ProspectForge Quick Setup Script for AWS Lightsail
# This script provides an interactive setup process for easy deployment

set -euo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# ASCII Art Header
show_header() {
    clear
    echo -e "${CYAN}"
    cat << "EOF"
    ____                                 __  ______
   / __ \_________  ________  ___  _____/ /_/ ____/___  _________ ____
  / /_/ / ___/ __ \/ ___/ _ \/ _ \/ ___/ __/ /_  / __ \/ ___/ __ `/ _ \
 / ____/ /  / /_/ (__  )  __/  __/ /__/ /_/ __/ / /_/ / /  / /_/ /  __/
/_/   /_/   \____/____/\___/\___/\___/\__/_/    \____/_/   \__, /\___/
                                                          /____/
                        AWS Lightsail Deployment
EOF
    echo -e "${NC}"
}

log() {
    echo -e "${GREEN}[INFO] $1${NC}"
}

warn() {
    echo -e "${YELLOW}[WARNING] $1${NC}"
}

error() {
    echo -e "${RED}[ERROR] $1${NC}"
    exit 1
}

info() {
    echo -e "${BLUE}[SETUP] $1${NC}"
}

prompt() {
    echo -e "${CYAN}[INPUT] $1${NC}"
}

# Check if running on supported OS
check_system() {
    if [[ ! -f /etc/os-release ]]; then
        error "Cannot determine OS version"
    fi

    . /etc/os-release
    if [[ "$ID" != "ubuntu" ]] || [[ "$VERSION_ID" != "22.04" ]]; then
        warn "This script is optimized for Ubuntu 22.04"
        prompt "Continue anyway? (y/N): "
        read -r response
        if [[ ! "$response" =~ ^[Yy]$ ]]; then
            exit 0
        fi
    fi
}

# Collect configuration
collect_config() {
    info "Setting up ProspectForge deployment configuration..."
    echo ""

    # Domain name
    while true; do
        prompt "Enter your domain name (e.g., prospectforge.com): "
        read -r DOMAIN
        if [[ -n "$DOMAIN" && "$DOMAIN" != "localhost" ]]; then
            break
        fi
        warn "Please enter a valid domain name"
    done

    # Email for SSL and alerts
    prompt "Enter admin email for SSL certificates and alerts: "
    read -r ADMIN_EMAIL
    if [[ -z "$ADMIN_EMAIL" ]]; then
        ADMIN_EMAIL="admin@$DOMAIN"
        log "Using default email: $ADMIN_EMAIL"
    fi

    # MongoDB connection string
    prompt "Enter MongoDB connection string (or press Enter for local MongoDB): "
    read -r MONGODB_URI
    if [[ -z "$MONGODB_URI" ]]; then
        MONGODB_URI="mongodb://localhost:27017/prospectforge"
        warn "Using local MongoDB - consider MongoDB Atlas for production"
    fi

    # SSH port
    prompt "Enter SSH port (default: 22): "
    read -r SSH_PORT
    if [[ -z "$SSH_PORT" ]]; then
        SSH_PORT=22
    fi

    # Slack webhook (optional)
    prompt "Enter Slack webhook URL for alerts (optional): "
    read -r SLACK_WEBHOOK

    # Confirm configuration
    echo ""
    info "Configuration Summary:"
    echo "  Domain: $DOMAIN"
    echo "  Admin Email: $ADMIN_EMAIL"
    echo "  MongoDB: ${MONGODB_URI:0:30}..."
    echo "  SSH Port: $SSH_PORT"
    echo "  Slack Alerts: ${SLACK_WEBHOOK:+Enabled}"
    echo ""
    prompt "Proceed with this configuration? (Y/n): "
    read -r confirm
    if [[ "$confirm" =~ ^[Nn]$ ]]; then
        exit 0
    fi
}

# Show deployment options
show_deployment_options() {
    info "Choose deployment option:"
    echo ""
    echo "1) 🚀 Full Deployment (Recommended)"
    echo "   - Complete ProspectForge setup"
    echo "   - Security hardening"
    echo "   - SSL certificate setup"
    echo "   - Monitoring and alerting"
    echo ""
    echo "2) ⚡ Quick Deployment"
    echo "   - Basic ProspectForge setup only"
    echo "   - Minimal security"
    echo "   - No SSL or monitoring"
    echo ""
    echo "3) 🔧 Custom Deployment"
    echo "   - Choose individual components"
    echo ""
    prompt "Enter choice (1-3): "
    read -r choice
    echo ""

    case $choice in
        1) DEPLOYMENT_TYPE="full" ;;
        2) DEPLOYMENT_TYPE="quick" ;;
        3) DEPLOYMENT_TYPE="custom" ;;
        *)
            warn "Invalid choice, using full deployment"
            DEPLOYMENT_TYPE="full"
            ;;
    esac
}

# Custom deployment selection
custom_deployment() {
    info "Select components to install:"
    echo ""

    components=("Core Application" "Security Hardening" "SSL Certificate" "Monitoring" "SystemD Services")
    selected=()

    for i in "${!components[@]}"; do
        prompt "Install ${components[$i]}? (Y/n): "
        read -r response
        if [[ ! "$response" =~ ^[Nn]$ ]]; then
            selected+=("$i")
        fi
    done

    CUSTOM_COMPONENTS=("${selected[@]}")
}

# Check prerequisites
check_prerequisites() {
    info "Checking prerequisites..."

    # Check if running as correct user
    if [[ $EUID -eq 0 ]]; then
        error "Do not run this script as root. Use a sudo-enabled user like 'ubuntu'."
    fi

    # Check sudo access
    if ! sudo -n true 2>/dev/null; then
        warn "This script requires sudo access"
        prompt "Test sudo access now? (Y/n): "
        read -r response
        if [[ ! "$response" =~ ^[Nn]$ ]]; then
            sudo echo "Sudo access confirmed" || error "Sudo access required"
        fi
    fi

    # Check internet connectivity
    if ! ping -c 1 google.com >/dev/null 2>&1; then
        error "Internet connection required for deployment"
    fi

    # Check if domain resolves (for full deployment)
    if [[ "$DEPLOYMENT_TYPE" == "full" && "$DOMAIN" != "localhost" ]]; then
        info "Checking DNS resolution for $DOMAIN..."
        if ! nslookup "$DOMAIN" >/dev/null 2>&1; then
            warn "Domain $DOMAIN does not resolve"
            warn "SSL certificate generation may fail"
            prompt "Continue anyway? (y/N): "
            read -r response
            if [[ ! "$response" =~ ^[Yy]$ ]]; then
                exit 0
            fi
        fi
    fi

    log "Prerequisites check completed"
}

# Run deployment steps
run_deployment() {
    local start_time=$(date +%s)

    info "Starting ProspectForge deployment..."
    echo ""

    case $DEPLOYMENT_TYPE in
        "full")
            run_full_deployment
            ;;
        "quick")
            run_quick_deployment
            ;;
        "custom")
            run_custom_deployment
            ;;
    esac

    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    echo ""
    log "Deployment completed in ${duration} seconds!"
}

run_full_deployment() {
    log "Running full deployment..."

    # Core application
    info "Step 1/5: Core application deployment"
    ./deploy.sh "$DOMAIN" "$MONGODB_URI" || error "Core deployment failed"

    # Security hardening
    info "Step 2/5: Security hardening"
    sudo ./security.sh "$DOMAIN" "$SSH_PORT" "$(whoami)" || error "Security setup failed"

    # SSL certificate
    info "Step 3/5: SSL certificate setup"
    sudo ./ssl-setup.sh "$DOMAIN" "$ADMIN_EMAIL" || error "SSL setup failed"

    # Monitoring
    info "Step 4/5: Monitoring and alerting"
    sudo ./monitoring.sh "$DOMAIN" "$ADMIN_EMAIL" "$SLACK_WEBHOOK" || error "Monitoring setup failed"

    # SystemD services
    info "Step 5/5: SystemD services"
    sudo ./systemd-services.sh || error "SystemD setup failed"
}

run_quick_deployment() {
    log "Running quick deployment..."

    info "Step 1/1: Core application deployment"
    ./deploy.sh "$DOMAIN" "$MONGODB_URI" || error "Quick deployment failed"
}

run_custom_deployment() {
    log "Running custom deployment..."

    local step=1
    local total=${#CUSTOM_COMPONENTS[@]}

    for component_index in "${CUSTOM_COMPONENTS[@]}"; do
        case $component_index in
            0)
                info "Step $step/$total: Core application deployment"
                ./deploy.sh "$DOMAIN" "$MONGODB_URI" || error "Core deployment failed"
                ;;
            1)
                info "Step $step/$total: Security hardening"
                sudo ./security.sh "$DOMAIN" "$SSH_PORT" "$(whoami)" || error "Security setup failed"
                ;;
            2)
                info "Step $step/$total: SSL certificate setup"
                sudo ./ssl-setup.sh "$DOMAIN" "$ADMIN_EMAIL" || error "SSL setup failed"
                ;;
            3)
                info "Step $step/$total: Monitoring and alerting"
                sudo ./monitoring.sh "$DOMAIN" "$ADMIN_EMAIL" "$SLACK_WEBHOOK" || error "Monitoring setup failed"
                ;;
            4)
                info "Step $step/$total: SystemD services"
                sudo ./systemd-services.sh || error "SystemD setup failed"
                ;;
        esac
        ((step++))
    done
}

# Show post-deployment information
show_post_deployment() {
    echo ""
    echo -e "${CYAN}================================================================${NC}"
    echo -e "${GREEN}           🎉 ProspectForge Deployment Complete! 🎉${NC}"
    echo -e "${CYAN}================================================================${NC}"
    echo ""

    log "Your ProspectForge application is now running!"
    echo ""

    info "Access Information:"
    if [[ "$DEPLOYMENT_TYPE" == "full" ]]; then
        echo "  🌐 Website: https://$DOMAIN"
        echo "  🔒 Admin Panel: https://$DOMAIN/admin.html"
        echo "  📊 API Health: https://$DOMAIN/health"
    else
        echo "  🌐 Website: http://$DOMAIN (or server IP)"
        echo "  🔒 Admin Panel: http://$DOMAIN/admin.html"
        echo "  📊 API Health: http://$DOMAIN/api/health"
    fi
    echo ""

    info "Management Commands:"
    echo "  📊 System status: sudo /usr/local/bin/prospectforge-health"
    echo "  📈 Performance: prospectforge-perf"
    echo "  📋 View logs: prospectforge-logs --help"
    echo "  🔐 Security status: prospectforge-security-status"
    echo ""

    info "Service Management:"
    echo "  🔄 Restart API: sudo -u prospectforge pm2 restart prospectforge-api"
    echo "  🔄 Restart Nginx: sudo systemctl restart nginx"
    echo "  📊 PM2 status: sudo -u prospectforge pm2 status"
    echo ""

    if [[ "$DEPLOYMENT_TYPE" == "full" ]]; then
        info "Security Features Enabled:"
        echo "  ✅ UFW Firewall"
        echo "  ✅ Fail2ban Intrusion Prevention"
        echo "  ✅ SSL Certificate (Let's Encrypt)"
        echo "  ✅ SSH Key-only Authentication"
        echo "  ✅ System Monitoring & Alerting"
        echo "  ✅ Automated Security Updates"
        echo ""

        warn "IMPORTANT SECURITY NOTES:"
        echo "  🔑 SSH password authentication is now DISABLED"
        echo "  🔑 Only SSH key authentication is allowed"
        echo "  🔑 Root login is DISABLED"
        echo "  📧 Security alerts will be sent to: $ADMIN_EMAIL"
        echo ""
    fi

    info "Next Steps:"
    echo "  1. Test your website at the URL above"
    echo "  2. Configure your MongoDB database if using external service"
    echo "  3. Update DNS records if needed"
    echo "  4. Review security settings and monitoring"
    echo "  5. Set up regular backups"
    echo ""

    log "For detailed documentation, see: /home/$(whoami)/website/lightsail/README.md"
}

# Show error recovery information
show_error_recovery() {
    echo ""
    echo -e "${RED}================================================================${NC}"
    echo -e "${RED}                    Deployment Failed${NC}"
    echo -e "${RED}================================================================${NC}"
    echo ""

    warn "If deployment failed, you can:"
    echo "  1. Check the specific error message above"
    echo "  2. Run individual scripts manually:"
    echo "     ./deploy.sh $DOMAIN \"$MONGODB_URI\""
    echo "     sudo ./security.sh $DOMAIN $SSH_PORT $(whoami)"
    echo "     sudo ./ssl-setup.sh $DOMAIN $ADMIN_EMAIL"
    echo "  3. Check system logs: sudo journalctl -xe"
    echo "  4. Review the README.md for troubleshooting"
    echo ""

    info "Common issues:"
    echo "  - Domain not pointing to server (for SSL)"
    echo "  - Insufficient permissions"
    echo "  - Network connectivity issues"
    echo "  - MongoDB connection problems"
    echo ""
}

# Main execution
main() {
    # Show header
    show_header

    # Check system compatibility
    check_system

    # Collect configuration
    collect_config

    # Show deployment options
    show_deployment_options

    # Handle custom deployment
    if [[ "$DEPLOYMENT_TYPE" == "custom" ]]; then
        custom_deployment
    fi

    # Check prerequisites
    check_prerequisites

    # Confirm before proceeding
    echo ""
    prompt "Ready to start deployment. Continue? (Y/n): "
    read -r final_confirm
    if [[ "$final_confirm" =~ ^[Nn]$ ]]; then
        log "Deployment cancelled by user"
        exit 0
    fi

    # Run deployment
    if run_deployment; then
        show_post_deployment
    else
        show_error_recovery
        exit 1
    fi
}

# Trap errors and show recovery info
trap 'show_error_recovery' ERR

# Check if we're in the right directory
if [[ ! -f "deploy.sh" ]]; then
    error "Please run this script from the lightsail directory"
fi

# Run main function
main "$@"