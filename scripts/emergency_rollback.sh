#!/bin/bash
#
# Emergency Rollback Script for Robopety
# Quickly rollback to the last known good version
#
# Usage: ./scripts/emergency_rollback.sh [version_id]
#        ./scripts/emergency_rollback.sh auto  (auto-rollback to previous version)
#

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

PROJECT_ID=$(gcloud config get-value project 2>/dev/null)

echo -e "${RED}╔════════════════════════════════════╗${NC}"
echo -e "${RED}║  EMERGENCY ROLLBACK PROCEDURE      ║${NC}"
echo -e "${RED}╚════════════════════════════════════╝${NC}"
echo ""

# Step 1: Take snapshot of current state
echo -e "${YELLOW}[1/5] Taking snapshot of current state...${NC}"
CURRENT_VERSION=$(gcloud app versions list --service=default --filter="traffic_split>0" --format="value(id)" | head -1)
echo "Current version: $CURRENT_VERSION"
echo "$CURRENT_VERSION" > .rollback_from_version

# Save current logs
echo "Saving current logs for forensics..."
gcloud logging read "resource.type=gae_app" --limit=500 --format=json > rollback_logs_$(date +%Y%m%d_%H%M%S).json
echo -e "${GREEN}✓ Snapshot complete${NC}"
echo ""

# Step 2: List available versions
echo -e "${YELLOW}[2/5] Available versions:${NC}"
gcloud app versions list --service=default --sort-by=~version.createTime | head -10
echo ""

# Step 3: Determine rollback target
if [ "$1" == "auto" ]; then
    echo -e "${YELLOW}Auto-rollback mode: selecting previous version${NC}"
    TARGET_VERSION=$(gcloud app versions list --service=default --sort-by=~version.createTime --format="value(id)" | sed -n '2p')
elif [ -z "$1" ]; then
    read -p "Enter version ID to rollback to (or 'auto' for previous version): " INPUT
    if [ "$INPUT" == "auto" ]; then
        TARGET_VERSION=$(gcloud app versions list --service=default --sort-by=~version.createTime --format="value(id)" | sed -n '2p')
    else
        TARGET_VERSION=$INPUT
    fi
else
    TARGET_VERSION=$1
fi

if [ -z "$TARGET_VERSION" ]; then
    echo -e "${RED}Error: No target version specified${NC}"
    exit 1
fi

echo ""
echo -e "${YELLOW}[3/5] Rollback Plan:${NC}"
echo "  From: $CURRENT_VERSION"
echo "  To:   $TARGET_VERSION"
echo ""

# Confirm
read -p "$(echo -e ${RED}WARNING: This will redirect ALL traffic. Continue? [yes/no]: ${NC})" CONFIRM

if [ "$CONFIRM" != "yes" ]; then
    echo "Rollback cancelled."
    exit 0
fi

# Step 4: Execute rollback
echo ""
echo -e "${YELLOW}[4/5] Executing rollback...${NC}"
echo "Switching 100% traffic to $TARGET_VERSION..."

gcloud app services set-traffic default --splits $TARGET_VERSION=1.0 --quiet

echo -e "${GREEN}✓ Traffic switched${NC}"
echo ""

# Step 5: Verify
echo -e "${YELLOW}[5/5] Verifying rollback...${NC}"
sleep 5

CURRENT_TRAFFIC=$(gcloud app versions list --service=default --filter="traffic_split>0" --format="value(id)")
echo "Current traffic serving: $CURRENT_TRAFFIC"

if [ "$CURRENT_TRAFFIC" == "$TARGET_VERSION" ]; then
    echo -e "${GREEN}✓ Rollback successful!${NC}"
else
    echo -e "${RED}⚠ Warning: Traffic may not have switched completely${NC}"
fi

echo ""
echo -e "${GREEN}╔════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  ROLLBACK COMPLETE                 ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════╝${NC}"
echo ""
echo "Application URL: https://${PROJECT_ID}.appspot.com"
echo ""
echo "Next steps:"
echo "  1. Verify application is working: curl https://${PROJECT_ID}.appspot.com"
echo "  2. Monitor logs: gcloud app logs tail -s default"
echo "  3. Review rollback logs: cat rollback_logs_*.json"
echo "  4. Document incident: Follow INCIDENT_RESPONSE.md"
echo ""

# Create rollback record
cat > rollback_record_$(date +%Y%m%d_%H%M%S).txt << EOF
Rollback Record
===============
Date: $(date)
From Version: $CURRENT_VERSION
To Version: $TARGET_VERSION
Operator: $(whoami)
Project: $PROJECT_ID

Reason: Emergency rollback via script

Post-Rollback Actions:
- [ ] Verify application functionality
- [ ] Monitor error rates
- [ ] Document incident
- [ ] Investigate root cause
- [ ] Plan proper fix
EOF

echo "Rollback record saved."



