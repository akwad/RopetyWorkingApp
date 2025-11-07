#!/bin/bash
#
# Automated Monitoring Setup Script for Robopety
# This script sets up comprehensive monitoring, alerting, and log-based metrics
#
# Usage: ./scripts/setup_monitoring.sh
#

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Robopety Monitoring Setup${NC}"
echo -e "${GREEN}========================================${NC}"

# Get project ID
PROJECT_ID=$(gcloud config get-value project)
if [ -z "$PROJECT_ID" ]; then
    echo -e "${RED}Error: No project set. Run 'gcloud config set project PROJECT_ID'${NC}"
    exit 1
fi

echo -e "${YELLOW}Project ID: $PROJECT_ID${NC}"
echo ""

# Step 1: Enable Required APIs
echo -e "${GREEN}[1/7] Enabling required APIs...${NC}"
gcloud services enable monitoring.googleapis.com --quiet
gcloud services enable logging.googleapis.com --quiet
gcloud services enable clouderrorreporting.googleapis.com --quiet
echo -e "${GREEN}✓ APIs enabled${NC}"
echo ""

# Step 2: Create Notification Channels
echo -e "${GREEN}[2/7] Setting up notification channels...${NC}"
read -p "Enter email address for alerts (or press Enter to skip): " EMAIL_ADDRESS

if [ ! -z "$EMAIL_ADDRESS" ]; then
    CHANNEL_ID=$(gcloud alpha monitoring channels create \
        --display-name="Incident Response Team" \
        --type=email \
        --channel-labels=email_address=$EMAIL_ADDRESS \
        --format="value(name)" 2>/dev/null || echo "")
    
    if [ ! -z "$CHANNEL_ID" ]; then
        echo -e "${GREEN}✓ Email notification channel created: $CHANNEL_ID${NC}"
        echo "$CHANNEL_ID" > .notification_channel_id
    else
        echo -e "${YELLOW}⚠ Notification channel may already exist${NC}"
    fi
else
    echo -e "${YELLOW}⚠ Skipped notification channel setup${NC}"
fi
echo ""

# Step 3: Create Log-based Metrics
echo -e "${GREEN}[3/7] Creating log-based metrics...${NC}"

# Failed login attempts
gcloud logging metrics create failed_login_attempts \
    --description="Count of failed login attempts" \
    --log-filter='resource.type="gae_app"
AND textPayload:"Invalid credentials"
AND severity>=WARNING' 2>/dev/null || echo "Metric 'failed_login_attempts' may already exist"

# SQL errors
gcloud logging metrics create sql_errors \
    --description="Database errors that might indicate SQL injection" \
    --log-filter='resource.type="gae_app"
AND (textPayload:"pymysql.Error" OR textPayload:"SQL" OR textPayload:"syntax error")
AND severity>=ERROR' 2>/dev/null || echo "Metric 'sql_errors' may already exist"

# 500 errors
gcloud logging metrics create http_500_errors \
    --description="Count of HTTP 500 errors" \
    --log-filter='resource.type="gae_app"
AND httpRequest.status>=500' 2>/dev/null || echo "Metric 'http_500_errors' may already exist"

# 401 unauthorized
gcloud logging metrics create unauthorized_requests \
    --description="Count of 401 unauthorized requests" \
    --log-filter='resource.type="gae_app"
AND httpRequest.status=401' 2>/dev/null || echo "Metric 'unauthorized_requests' may already exist"

# Database connection errors
gcloud logging metrics create database_connection_errors \
    --description="Database connection failures" \
    --log-filter='resource.type="gae_app"
AND textPayload:"Database connection error"
AND severity>=ERROR' 2>/dev/null || echo "Metric 'database_connection_errors' may already exist"

echo -e "${GREEN}✓ Log-based metrics created${NC}"
echo ""

# Step 4: Create Alert Policies (if notification channel exists)
if [ -f .notification_channel_id ]; then
    CHANNEL_ID=$(cat .notification_channel_id)
    echo -e "${GREEN}[4/7] Creating alert policies...${NC}"
    
    # Failed login alert
    gcloud alpha monitoring policies create \
        --notification-channels=$CHANNEL_ID \
        --display-name="High Failed Login Rate" \
        --condition-display-name="Failed logins > 10 in 5 min" \
        --condition-threshold-value=10 \
        --condition-threshold-duration=300s \
        --condition-filter='metric.type="logging.googleapis.com/user/failed_login_attempts"
resource.type="gae_app"' 2>/dev/null || echo "Alert may already exist"
    
    # Error rate alert
    gcloud alpha monitoring policies create \
        --notification-channels=$CHANNEL_ID \
        --display-name="High Error Rate - 500s" \
        --condition-display-name="500 errors > 5 in 1 min" \
        --condition-threshold-value=5 \
        --condition-threshold-duration=60s \
        --condition-filter='metric.type="logging.googleapis.com/user/http_500_errors"
resource.type="gae_app"' 2>/dev/null || echo "Alert may already exist"
    
    # Database connection alert
    gcloud alpha monitoring policies create \
        --notification-channels=$CHANNEL_ID \
        --display-name="Database Connection Failures" \
        --condition-display-name="DB connection errors > 3 in 5 min" \
        --condition-threshold-value=3 \
        --condition-threshold-duration=300s \
        --condition-filter='metric.type="logging.googleapis.com/user/database_connection_errors"
resource.type="gae_app"' 2>/dev/null || echo "Alert may already exist"
    
    echo -e "${GREEN}✓ Alert policies created${NC}"
else
    echo -e "${YELLOW}[4/7] Skipping alert policies (no notification channel)${NC}"
fi
echo ""

# Step 5: Create Uptime Checks
echo -e "${GREEN}[5/7] Creating uptime checks...${NC}"
gcloud monitoring uptime create robopety-main-check \
    --resource-type=uptime-url \
    --display-name="Robopety Application Health" \
    --http-check-path="/" \
    --use-ssl \
    --port=443 \
    --host=${PROJECT_ID}.appspot.com \
    --check-interval=60s \
    --timeout=10s 2>/dev/null || echo "Uptime check may already exist"

echo -e "${GREEN}✓ Uptime checks created${NC}"
echo ""

# Step 6: Set up log retention
echo -e "${GREEN}[6/7] Configuring log retention...${NC}"
gcloud logging buckets update _Default \
    --location=global \
    --retention-days=30 2>/dev/null || echo "Log retention already configured"

echo -e "${GREEN}✓ Log retention configured (30 days)${NC}"
echo ""

# Step 7: Summary
echo -e "${GREEN}[7/7] Setup Complete!${NC}"
echo ""
echo -e "${GREEN}========================================${NC}"
echo -e "${GREEN}Summary${NC}"
echo -e "${GREEN}========================================${NC}"
echo "✓ APIs enabled"
echo "✓ Log-based metrics created"
if [ -f .notification_channel_id ]; then
    echo "✓ Notification channel configured"
    echo "✓ Alert policies created"
fi
echo "✓ Uptime checks configured"
echo "✓ Log retention set to 30 days"
echo ""
echo -e "${YELLOW}Next Steps:${NC}"
echo "1. View your metrics: https://console.cloud.google.com/monitoring/metrics-explorer"
echo "2. Check alerts: https://console.cloud.google.com/monitoring/alerting/policies"
echo "3. Create dashboard: https://console.cloud.google.com/monitoring/dashboards"
echo ""
echo -e "${YELLOW}Test your monitoring with:${NC}"
echo "  ./scripts/test_monitoring.sh"
echo ""



