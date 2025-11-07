#!/bin/bash
#
# IP Blocking Script for Robopety
# Quickly block malicious IP addresses using App Engine firewall
#
# Usage: ./scripts/block_ip.sh <ip_address>
#        ./scripts/block_ip.sh --list
#        ./scripts/block_ip.sh --unblock <rule_id>
#

set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Function to validate IP address
validate_ip() {
    local ip=$1
    if [[ $ip =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
        return 0
    else
        return 1
    fi
}

# Function to list firewall rules
list_rules() {
    echo -e "${GREEN}Current Firewall Rules:${NC}"
    echo ""
    gcloud app firewall-rules list --format="table(priority,action,sourceRange,description)"
}

# Function to unblock IP
unblock_ip() {
    local priority=$1
    echo -e "${YELLOW}Removing firewall rule: $priority${NC}"
    gcloud app firewall-rules delete $priority --quiet
    echo -e "${GREEN}✓ Firewall rule removed${NC}"
}

# Function to find suspicious IPs
find_suspicious_ips() {
    echo -e "${YELLOW}Analyzing logs for suspicious IPs...${NC}"
    echo ""
    
    echo "Top IPs with failed logins (last hour):"
    gcloud logging read "resource.type=gae_app AND textPayload:\"Invalid credentials\"" \
        --limit=500 \
        --format=json \
        --freshness=1h | \
        jq -r '.[].httpRequest.remoteIp' | \
        sort | uniq -c | sort -rn | head -10
    
    echo ""
    echo "Top IPs with 500 errors (last hour):"
    gcloud logging read "resource.type=gae_app AND httpRequest.status>=500" \
        --limit=500 \
        --format=json \
        --freshness=1h | \
        jq -r '.[].httpRequest.remoteIp' | \
        sort | uniq -c | sort -rn | head -10
}

# Function to block IP
block_ip() {
    local ip=$1
    
    if ! validate_ip $ip; then
        echo -e "${RED}Error: Invalid IP address format${NC}"
        exit 1
    fi
    
    echo -e "${RED}╔════════════════════════════════════╗${NC}"
    echo -e "${RED}║  BLOCKING IP ADDRESS               ║${NC}"
    echo -e "${RED}╚════════════════════════════════════╝${NC}"
    echo ""
    
    echo "Target IP: $ip"
    echo ""
    
    # Show recent activity from this IP
    echo -e "${YELLOW}Recent activity from $ip:${NC}"
    gcloud logging read "resource.type=gae_app AND httpRequest.remoteIp=\"$ip\"" \
        --limit=10 \
        --format="table(timestamp,httpRequest.requestUrl,httpRequest.status)" \
        --freshness=1h || echo "No recent activity found"
    
    echo ""
    read -p "Reason for blocking (required): " REASON
    
    if [ -z "$REASON" ]; then
        echo -e "${RED}Error: Blocking reason required${NC}"
        exit 1
    fi
    
    echo ""
    read -p "Block $ip? [yes/no]: " CONFIRM
    
    if [ "$CONFIRM" != "yes" ]; then
        echo "Blocking cancelled."
        exit 0
    fi
    
    # Generate priority (use timestamp for uniqueness)
    PRIORITY=$(date +%s | tail -c 4)
    PRIORITY=$((1000 + PRIORITY))
    
    echo ""
    echo "Creating firewall rule..."
    
    gcloud app firewall-rules create $PRIORITY \
        --action=DENY \
        --source-range=$ip/32 \
        --description="Blocked: $REASON ($(date))"
    
    echo -e "${GREEN}✓ IP address blocked successfully${NC}"
    echo ""
    echo "Rule Details:"
    echo "  Priority: $PRIORITY"
    echo "  IP: $ip"
    echo "  Action: DENY"
    echo "  Reason: $REASON"
    echo ""
    
    # Log the block
    echo "$(date),blocked,$ip,$REASON" >> ip_blocks.log
    
    echo "To unblock: ./scripts/block_ip.sh --unblock $PRIORITY"
}

# Main script logic
case "$1" in
    --list)
        list_rules
        ;;
    --unblock)
        if [ -z "$2" ]; then
            echo -e "${RED}Error: Please specify rule priority to unblock${NC}"
            echo "Usage: $0 --unblock <priority>"
            exit 1
        fi
        unblock_ip $2
        ;;
    --analyze)
        find_suspicious_ips
        ;;
    --help|-h)
        echo "IP Blocking Script for Robopety"
        echo ""
        echo "Usage:"
        echo "  $0 <ip_address>          Block an IP address"
        echo "  $0 --list                List current firewall rules"
        echo "  $0 --unblock <priority>  Remove a firewall rule"
        echo "  $0 --analyze             Find suspicious IPs in logs"
        echo "  $0 --help                Show this help"
        echo ""
        ;;
    "")
        echo -e "${RED}Error: No IP address specified${NC}"
        echo "Usage: $0 <ip_address> or $0 --help"
        exit 1
        ;;
    *)
        block_ip $1
        ;;
esac



