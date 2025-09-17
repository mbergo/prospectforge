#!/bin/bash

# Domain Testing Script for pf.wfservices.dev
# Comprehensive testing of DNS, SSL, and security configuration

set -euo pipefail

# Configuration
DOMAIN="pf.wfservices.dev"
WWW_DOMAIN="www.pf.wfservices.dev"
IP_ADDRESS="3.233.166.164"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log() {
    echo -e "${GREEN}[$(date +'%Y-%m-%d %H:%M:%S')] $1${NC}"
}

warn() {
    echo -e "${YELLOW}[$(date +'%Y-%m-%d %H:%M:%S')] WARNING: $1${NC}"
}

error() {
    echo -e "${RED}[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $1${NC}"
}

info() {
    echo -e "${BLUE}[$(date +'%Y-%m-%d %H:%M:%S')] INFO: $1${NC}"
}

pass() {
    echo -e "${GREEN}✓ $1${NC}"
}

fail() {
    echo -e "${RED}✗ $1${NC}"
}

# Test results tracking
TESTS_PASSED=0
TESTS_FAILED=0
WARNINGS=0

test_result() {
    if [[ $1 -eq 0 ]]; then
        pass "$2"
        ((TESTS_PASSED++))
        return 0
    else
        fail "$2"
        ((TESTS_FAILED++))
        return 1
    fi
}

test_warning() {
    warn "$1"
    ((WARNINGS++))
}

log "Starting comprehensive domain testing for $DOMAIN"

echo "=============================================="
echo "🔍 DNS CONFIGURATION TESTS"
echo "=============================================="

# Test 1: DNS Resolution for main domain
info "Testing DNS resolution for $DOMAIN..."
resolved_ip=$(dig +short "$DOMAIN" A | head -n1)
if [[ "$resolved_ip" == "$IP_ADDRESS" ]]; then
    test_result 0 "DNS resolution for $DOMAIN: $resolved_ip"
else
    test_result 1 "DNS resolution for $DOMAIN failed. Expected: $IP_ADDRESS, Got: $resolved_ip"
fi

# Test 2: DNS Resolution for www domain
info "Testing DNS resolution for $WWW_DOMAIN..."
www_resolved_ip=$(dig +short "$WWW_DOMAIN" A | head -n1)
if [[ "$www_resolved_ip" == "$IP_ADDRESS" ]]; then
    test_result 0 "DNS resolution for $WWW_DOMAIN: $www_resolved_ip"
else
    test_result 1 "DNS resolution for $WWW_DOMAIN failed. Expected: $IP_ADDRESS, Got: $www_resolved_ip"
fi

# Test 3: DNS propagation from multiple servers
info "Testing DNS propagation from multiple servers..."
dns_servers=("8.8.8.8" "1.1.1.1" "208.67.222.222")
propagation_success=0

for dns_server in "${dns_servers[@]}"; do
    server_ip=$(dig @"$dns_server" +short "$DOMAIN" A | head -n1)
    if [[ "$server_ip" == "$IP_ADDRESS" ]]; then
        ((propagation_success++))
        info "DNS server $dns_server: ✓ $server_ip"
    else
        info "DNS server $dns_server: ✗ $server_ip (expected $IP_ADDRESS)"
    fi
done

if [[ $propagation_success -ge 2 ]]; then
    test_result 0 "DNS propagation check ($propagation_success/3 servers)"
else
    test_result 1 "DNS propagation incomplete ($propagation_success/3 servers)"
fi

echo
echo "=============================================="
echo "🌐 HTTP/HTTPS CONNECTIVITY TESTS"
echo "=============================================="

# Test 4: HTTP connectivity
info "Testing HTTP connectivity..."
http_code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 10 "http://$DOMAIN" || echo "000")
if [[ "$http_code" =~ ^(200|301|302)$ ]]; then
    test_result 0 "HTTP connectivity (status: $http_code)"
else
    test_result 1 "HTTP connectivity failed (status: $http_code)"
fi

# Test 5: HTTPS connectivity
info "Testing HTTPS connectivity..."
https_code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 10 "https://$DOMAIN" || echo "000")
if [[ "$https_code" == "200" ]]; then
    test_result 0 "HTTPS connectivity (status: $https_code)"
else
    test_result 1 "HTTPS connectivity failed (status: $https_code)"
fi

# Test 6: HTTP to HTTPS redirect
info "Testing HTTP to HTTPS redirect..."
redirect_location=$(curl -s -I --connect-timeout 10 "http://$DOMAIN" | grep -i "^location:" | awk '{print $2}' | tr -d '\r\n')
if [[ "$redirect_location" =~ ^https://.*$ ]]; then
    test_result 0 "HTTP to HTTPS redirect: $redirect_location"
else
    test_result 1 "HTTP to HTTPS redirect not working properly"
fi

# Test 7: WWW to non-WWW redirect
info "Testing WWW to non-WWW redirect..."
www_redirect=$(curl -s -I --connect-timeout 10 "https://$WWW_DOMAIN" | grep -i "^location:" | awk '{print $2}' | tr -d '\r\n')
if [[ "$www_redirect" =~ ^https://$DOMAIN.*$ ]]; then
    test_result 0 "WWW to non-WWW redirect working"
else
    test_warning "WWW to non-WWW redirect may not be working: $www_redirect"
fi

echo
echo "=============================================="
echo "🔐 SSL CERTIFICATE TESTS"
echo "=============================================="

# Test 8: SSL certificate validity
info "Testing SSL certificate validity..."
if command -v openssl > /dev/null; then
    cert_check=$(echo | openssl s_client -servername "$DOMAIN" -connect "$DOMAIN:443" 2>/dev/null | openssl x509 -noout -dates 2>/dev/null)
    if [[ $? -eq 0 ]]; then
        test_result 0 "SSL certificate is valid"
        info "Certificate dates: $cert_check"
    else
        test_result 1 "SSL certificate validation failed"
    fi
else
    test_warning "OpenSSL not available for certificate testing"
fi

# Test 9: SSL certificate expiration
info "Checking SSL certificate expiration..."
if command -v openssl > /dev/null; then
    expiry_date=$(echo | openssl s_client -servername "$DOMAIN" -connect "$DOMAIN:443" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2)
    if [[ -n "$expiry_date" ]]; then
        expiry_epoch=$(date -d "$expiry_date" +%s 2>/dev/null || echo "0")
        current_epoch=$(date +%s)
        days_until_expiry=$(( (expiry_epoch - current_epoch) / 86400 ))

        if [[ $days_until_expiry -gt 30 ]]; then
            test_result 0 "SSL certificate expires in $days_until_expiry days"
        elif [[ $days_until_expiry -gt 7 ]]; then
            test_warning "SSL certificate expires in $days_until_expiry days (renew soon)"
        else
            test_result 1 "SSL certificate expires in $days_until_expiry days (urgent renewal needed)"
        fi
    else
        test_result 1 "Could not determine SSL certificate expiration"
    fi
fi

# Test 10: SSL protocol and cipher strength
info "Testing SSL protocols and ciphers..."
if command -v openssl > /dev/null; then
    ssl_protocol=$(echo | openssl s_client -servername "$DOMAIN" -connect "$DOMAIN:443" 2>/dev/null | grep "Protocol" | awk '{print $3}')
    ssl_cipher=$(echo | openssl s_client -servername "$DOMAIN" -connect "$DOMAIN:443" 2>/dev/null | grep "Cipher" | awk '{print $3}')

    if [[ "$ssl_protocol" =~ ^TLSv1\.[2-3]$ ]]; then
        test_result 0 "SSL protocol: $ssl_protocol (secure)"
    else
        test_result 1 "SSL protocol: $ssl_protocol (insecure or unknown)"
    fi

    info "SSL cipher: $ssl_cipher"
fi

echo
echo "=============================================="
echo "🛡️ SECURITY HEADERS TESTS"
echo "=============================================="

# Test 11: Security headers
info "Testing security headers..."
headers=$(curl -s -I --connect-timeout 10 "https://$DOMAIN" 2>/dev/null)

# Check HSTS header
if echo "$headers" | grep -qi "strict-transport-security"; then
    test_result 0 "HSTS header present"
else
    test_result 1 "HSTS header missing"
fi

# Check X-Content-Type-Options
if echo "$headers" | grep -qi "x-content-type-options.*nosniff"; then
    test_result 0 "X-Content-Type-Options header present"
else
    test_result 1 "X-Content-Type-Options header missing"
fi

# Check X-Frame-Options
if echo "$headers" | grep -qi "x-frame-options"; then
    test_result 0 "X-Frame-Options header present"
else
    test_result 1 "X-Frame-Options header missing"
fi

# Check Content-Security-Policy
if echo "$headers" | grep -qi "content-security-policy"; then
    test_result 0 "Content-Security-Policy header present"
else
    test_warning "Content-Security-Policy header missing (recommended)"
fi

echo
echo "=============================================="
echo "⚡ PERFORMANCE TESTS"
echo "=============================================="

# Test 12: Response time
info "Testing response time..."
response_time=$(curl -s -o /dev/null -w "%{time_total}" --connect-timeout 10 "https://$DOMAIN" 2>/dev/null || echo "999")
response_time_ms=$(echo "$response_time * 1000" | bc 2>/dev/null || echo "999")

if (( $(echo "$response_time < 2" | bc 2>/dev/null || echo "0") )); then
    test_result 0 "Response time: ${response_time}s (${response_time_ms%.*}ms) - Excellent"
elif (( $(echo "$response_time < 5" | bc 2>/dev/null || echo "0") )); then
    test_result 0 "Response time: ${response_time}s (${response_time_ms%.*}ms) - Good"
else
    test_warning "Response time: ${response_time}s (${response_time_ms%.*}ms) - Slow"
fi

# Test 13: Gzip compression
info "Testing Gzip compression..."
gzip_header=$(curl -s -H "Accept-Encoding: gzip" -I --connect-timeout 10 "https://$DOMAIN" 2>/dev/null | grep -i "content-encoding")
if echo "$gzip_header" | grep -qi "gzip"; then
    test_result 0 "Gzip compression enabled"
else
    test_warning "Gzip compression not detected"
fi

echo
echo "=============================================="
echo "🔧 SERVER CONFIGURATION TESTS"
echo "=============================================="

# Test 14: Server header disclosure
info "Testing server header disclosure..."
server_header=$(echo "$headers" | grep -i "^server:" | awk '{print $2}' | tr -d '\r\n')
if [[ -z "$server_header" ]] || [[ "$server_header" == "nginx" ]]; then
    test_result 0 "Server header properly configured (minimal disclosure)"
else
    test_warning "Server header discloses version: $server_header"
fi

# Test 15: Port accessibility
info "Testing port accessibility..."
ports=("80" "443")
for port in "${ports[@]}"; do
    if timeout 5 bash -c "</dev/tcp/$IP_ADDRESS/$port" 2>/dev/null; then
        test_result 0 "Port $port is accessible"
    else
        test_result 1 "Port $port is not accessible"
    fi
done

echo
echo "=============================================="
echo "📊 TEST SUMMARY"
echo "=============================================="

total_tests=$((TESTS_PASSED + TESTS_FAILED))
pass_rate=$((TESTS_PASSED * 100 / total_tests))

echo
info "Test Results Summary:"
echo "  ✅ Tests Passed: $TESTS_PASSED"
echo "  ❌ Tests Failed: $TESTS_FAILED"
echo "  ⚠️  Warnings: $WARNINGS"
echo "  📈 Pass Rate: $pass_rate%"
echo

if [[ $TESTS_FAILED -eq 0 ]]; then
    log "🎉 All critical tests passed! Domain is properly configured."

    echo
    info "Next steps:"
    echo "  1. Test SSL rating: https://www.ssllabs.com/ssltest/analyze.html?d=$DOMAIN"
    echo "  2. Check site performance: https://pagespeed.web.dev/report?url=https://$DOMAIN"
    echo "  3. Monitor uptime and SSL expiration"
    echo "  4. Deploy your application to /var/www/prospectforge"

elif [[ $TESTS_FAILED -le 2 ]]; then
    warn "Most tests passed, but some issues need attention."
    echo
    info "Review failed tests above and address issues before going live."

else
    error "Multiple critical tests failed. Domain setup needs attention."
    echo
    info "Please review and fix the failed tests before proceeding."
fi

echo
log "Domain testing completed!"

# Save test results
cat > "/tmp/domain-test-results-$(date +%Y%m%d-%H%M%S).txt" << EOF
Domain Test Results - $(date)
Domain: $DOMAIN
Total Tests: $total_tests
Passed: $TESTS_PASSED
Failed: $TESTS_FAILED
Warnings: $WARNINGS
Pass Rate: $pass_rate%

Test completed by: $0
EOF

echo "Test results saved to /tmp/"

# Exit with appropriate code
if [[ $TESTS_FAILED -eq 0 ]]; then
    exit 0
else
    exit 1
fi