#!/bin/bash
#
# Incident Response Script for Robopety
# Provides quick actions for common incident response scenarios
#
# Usage: ./scripts/incident_response.sh [action]
#

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

PROJECT_ID=$(gcloud config get-value project 2>/dev/null)

# Functions
show_menu() {
    echo -e "${BLUE}========================================${NC}"
    echo -e "${BLUE}Robopety Incident Response Tool${NC}"
    echo -e "${BLUE}========================================${NC}"
    echo ""
    echo "Select an action:"
    echo ""
    echo "  1) Check System Status"
    echo "  2) View Recent Errors (Last 30 minutes)"
    echo "  3) Check Failed Login Attempts"
    echo "  4) Emergency Rollback to Previous Version"
    echo "  5) Block IP Address"
    echo "  6) Collect Incident Evidence"
    echo "  7) Restart Database Connection"
    echo "  8) Generate Security Report"
    echo "  9) Export Logs for Analysis"
    echo " 10) List Active Alerts"
    echo ""
    echo "  0) Exit"
    echo ""
}

check_status() {
    echo -e "${GREEN}Checking system status...${NC}"
    echo ""
    
    echo -e "${YELLOW}App Engine Status:${NC}"
    gcloud app versions list --service=default | head -5
    echo ""
    
    echo -e "${YELLOW}Cloud SQL Status:${NC}"
    gcloud sql instances list
    echo ""
    
    echo -e "${YELLOW}Recent Error Count (last hour):${NC}"
    gcloud logging read "resource.type=gae_app AND severity>=ERROR AND timestamp>=\"$(date -u -d '1 hour ago' '+%Y-%m-%dT%H:%M:%SZ')\"" --limit=1 --format="value(timestamp)" > /dev/null 2>&1
    ERROR_COUNT=$(gcloud logging read "resource.type=gae_app AND severity>=ERROR AND timestamp>=\"$(date -u -d '1 hour ago' '+%Y-%m-%dT%H:%M:%SZ')\"" --format=json | jq length)
    echo "Errors in last hour: $ERROR_COUNT"
    echo ""
}

view_recent_errors() {
    echo -e "${GREEN}Fetching recent errors...${NC}"
    echo ""
    gcloud logging read "resource.type=gae_app AND severity>=ERROR" \
        --limit=20 \
        --format="table(timestamp,severity,textPayload)" \
        --freshness=30m
}

check_failed_logins() {
    echo -e "${GREEN}Checking failed login attempts...${NC}"
    echo ""
    
    echo -e "${YELLOW}Failed logins in last hour:${NC}"
    gcloud logging read "resource.type=gae_app AND textPayload:\"Invalid credentials\"" \
        --limit=50 \
        --format="table(timestamp,httpRequest.remoteIp,textPayload)" \
        --freshness=1h
    
    echo ""
    echo -e "${YELLOW}Top IPs with failed logins:${NC}"
    gcloud logging read "resource.type=gae_app AND textPayload:\"Invalid credentials\"" \
        --limit=200 \
        --format=json \
        --freshness=1h | jq -r '.[].httpRequest.remoteIp' | sort | uniq -c | sort -rn | head -10
}

emergency_rollback() {
    echo -e "${RED}EMERGENCY ROLLBACK${NC}"
    echo ""
    
    echo -e "${YELLOW}Current versions:${NC}"
    gcloud app versions list --service=default
    echo ""
    
    read -p "Enter version ID to rollback to: " VERSION_ID
    
    if [ -z "$VERSION_ID" ]; then
        echo -e "${RED}No version specified. Aborting.${NC}"
        return
    fi
    
    echo -e "${YELLOW}Rolling back to version: $VERSION_ID${NC}"
    read -p "Are you sure? (yes/no): " CONFIRM
    
    if [ "$CONFIRM" == "yes" ]; then
        echo "Switching traffic to $VERSION_ID..."
        gcloud app services set-traffic default --splits $VERSION_ID=1.0 --quiet
        echo -e "${GREEN}✓ Rollback complete${NC}"
        echo ""
        echo "Verify: https://${PROJECT_ID}.appspot.com"
    else
        echo "Rollback cancelled."
    fi
}

block_ip() {
    echo -e "${YELLOW}Block IP Address${NC}"
    echo ""
    
    read -p "Enter IP address to block: " IP_ADDRESS
    
    if [ -z "$IP_ADDRESS" ]; then
        echo -e "${RED}No IP specified. Aborting.${NC}"
        return
    fi
    
    echo "Blocking IP: $IP_ADDRESS"
    
    # Generate random rule priority (1000-9999)
    PRIORITY=$((1000 + RANDOM % 9000))
    
    gcloud app firewall-rules create $PRIORITY \
        --action=DENY \
        --source-range=$IP_ADDRESS/32 \
        --description="Blocked during incident response"
    
    echo -e "${GREEN}✓ IP blocked${NC}"
    echo ""
    echo "View firewall rules: gcloud app firewall-rules list"
}

collect_evidence() {
    echo -e "${GREEN}Collecting incident evidence...${NC}"
    echo ""
    
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    EVIDENCE_DIR="incident_evidence_$TIMESTAMP"
    
    mkdir -p $EVIDENCE_DIR
    
    echo "Creating evidence directory: $EVIDENCE_DIR"
    
    # Collect logs
    echo "  Collecting application logs..."
    gcloud logging read "resource.type=gae_app" \
        --limit=1000 \
        --format=json \
        --freshness=1h > $EVIDENCE_DIR/app_logs.json
    
    echo "  Collecting error logs..."
    gcloud logging read "resource.type=gae_app AND severity>=ERROR" \
        --limit=500 \
        --format=json \
        --freshness=6h > $EVIDENCE_DIR/error_logs.json
    
    echo "  Collecting security events..."
    gcloud logging read "resource.type=gae_app AND (severity>=WARNING OR httpRequest.status>=400)" \
        --limit=500 \
        --format=json \
        --freshness=6h > $EVIDENCE_DIR/security_events.json
    
    # System status
    echo "  Collecting system status..."
    gcloud app versions list > $EVIDENCE_DIR/app_versions.txt
    gcloud sql instances list > $EVIDENCE_DIR/sql_instances.txt
    
    # Active alerts
    echo "  Collecting active alerts..."
    gcloud alpha monitoring policies list --format=json > $EVIDENCE_DIR/alert_policies.json 2>/dev/null || echo "Alerts not available"
    
    echo ""
    echo -e "${GREEN}✓ Evidence collected in: $EVIDENCE_DIR${NC}"
    echo ""
    echo "Archive with: tar -czf ${EVIDENCE_DIR}.tar.gz $EVIDENCE_DIR"
}

restart_db_connection() {
    echo -e "${YELLOW}Restart Database Connection${NC}"
    echo ""
    
    echo "Listing Cloud SQL instances..."
    gcloud sql instances list
    echo ""
    
    read -p "Enter instance name to restart: " INSTANCE_NAME
    
    if [ -z "$INSTANCE_NAME" ]; then
        echo -e "${RED}No instance specified. Aborting.${NC}"
        return
    fi
    
    read -p "Restart instance '$INSTANCE_NAME'? (yes/no): " CONFIRM
    
    if [ "$CONFIRM" == "yes" ]; then
        echo "Restarting Cloud SQL instance..."
        gcloud sql instances restart $INSTANCE_NAME --quiet
        echo -e "${GREEN}✓ Instance restart initiated${NC}"
    else
        echo "Restart cancelled."
    fi
}

generate_security_report() {
    echo -e "${GREEN}Generating Security Report...${NC}"
    echo ""
    
    REPORT_FILE="security_report_$(date +%Y%m%d_%H%M%S).txt"
    
    {
        echo "====================================="
        echo "Robopety Security Report"
        echo "Generated: $(date)"
        echo "====================================="
        echo ""
        
        echo "1. FAILED LOGIN ATTEMPTS (Last 24 hours)"
        echo "-------------------------------------"
        gcloud logging read "resource.type=gae_app AND textPayload:\"Invalid credentials\"" \
            --limit=100 \
            --format="table(timestamp,httpRequest.remoteIp)" \
            --freshness=24h
        echo ""
        
        echo "2. ERROR SUMMARY (Last 24 hours)"
        echo "-------------------------------------"
        gcloud logging read "resource.type=gae_app AND severity>=ERROR" \
            --limit=50 \
            --format="table(timestamp,severity,textPayload)" \
            --freshness=24h
        echo ""
        
        echo "3. UNAUTHORIZED ACCESS ATTEMPTS"
        echo "-------------------------------------"
        gcloud logging read "resource.type=gae_app AND httpRequest.status=401" \
            --limit=50 \
            --format="table(timestamp,httpRequest.remoteIp,httpRequest.requestUrl)" \
            --freshness=24h
        echo ""
        
        echo "4. TOP IPs BY REQUEST COUNT"
        echo "-------------------------------------"
        echo "(Run: gcloud logging read ... | jq analysis for detailed IP analysis)"
        echo ""
        
    } > $REPORT_FILE
    
    echo -e "${GREEN}✓ Security report generated: $REPORT_FILE${NC}"
    cat $REPORT_FILE
}

export_logs() {
    echo -e "${GREEN}Export Logs for Analysis${NC}"
    echo ""
    
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    
    read -p "Export logs from last [1/6/24] hours? (default: 1): " HOURS
    HOURS=${HOURS:-1}
    
    FILENAME="logs_export_${HOURS}h_${TIMESTAMP}.json"
    
    echo "Exporting logs from last $HOURS hours..."
    gcloud logging read "resource.type=gae_app" \
        --limit=5000 \
        --format=json \
        --freshness=${HOURS}h > $FILENAME
    
    echo -e "${GREEN}✓ Logs exported to: $FILENAME${NC}"
    echo ""
    echo "Analyze with: cat $FILENAME | jq '.[] | select(.severity==\"ERROR\")'"
}

list_active_alerts() {
    echo -e "${GREEN}Active Alerts${NC}"
    echo ""
    
    gcloud alpha monitoring policies list \
        --format="table(displayName,enabled,documentation.content)" 2>/dev/null || \
        echo -e "${YELLOW}No alert policies found or monitoring API not enabled${NC}"
}

# Main loop
while true; do
    show_menu
    read -p "Select option: " choice
    
    case $choice in
        1) check_status ;;
        2) view_recent_errors ;;
        3) check_failed_logins ;;
        4) emergency_rollback ;;
        5) block_ip ;;
        6) collect_evidence ;;
        7) restart_db_connection ;;
        8) generate_security_report ;;
        9) export_logs ;;
       10) list_active_alerts ;;
        0) echo "Exiting..."; exit 0 ;;
        *) echo -e "${RED}Invalid option${NC}" ;;
    esac
    
    echo ""
    read -p "Press Enter to continue..."
    clear
done



