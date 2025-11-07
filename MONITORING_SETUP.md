# Monitoring and Alerting Setup Guide - Robopety

**Purpose:** Establish comprehensive monitoring and alerting for early incident detection and response.

---

## Table of Contents

1. [Quick Start](#quick-start)
2. [Google Cloud Monitoring Setup](#google-cloud-monitoring-setup)
3. [Log-based Metrics](#log-based-metrics)
4. [Alert Policies](#alert-policies)
5. [Uptime Checks](#uptime-checks)
6. [Dashboard Setup](#dashboard-setup)
7. [Security Monitoring](#security-monitoring)
8. [Cost Monitoring](#cost-monitoring)

---

## Quick Start

### One-Command Setup (Automated)

```bash
# Run the automated monitoring setup script
chmod +x scripts/setup_monitoring.sh
./scripts/setup_monitoring.sh
```

**What it does:**
- Creates log-based metrics
- Sets up alert policies
- Configures uptime checks
- Creates monitoring dashboard
- Sets up notification channels

---

## Google Cloud Monitoring Setup

### Step 1: Enable Required APIs

```bash
# Enable Cloud Monitoring API
gcloud services enable monitoring.googleapis.com

# Enable Cloud Logging API
gcloud services enable logging.googleapis.com

# Enable Error Reporting API
gcloud services enable clouderrorreporting.googleapis.com

# Verify APIs are enabled
gcloud services list --enabled | grep -E "monitoring|logging|error"
```

### Step 2: Create Notification Channels

#### Email Notifications

```bash
# Create email notification channel
gcloud alpha monitoring channels create \
  --display-name="Incident Response Team" \
  --type=email \
  --channel-labels=email_address=security-team@yourdomain.com
```

#### Slack Notifications (Recommended)

```bash
# Create Slack notification channel
# First, get your Slack webhook URL from: https://api.slack.com/messaging/webhooks

gcloud alpha monitoring channels create \
  --display-name="Slack Incident Channel" \
  --type=slack \
  --channel-labels=url=https://hooks.slack.com/services/YOUR/WEBHOOK/URL
```

#### SMS Notifications (For Critical Alerts)

```bash
# Create SMS notification channel
gcloud alpha monitoring channels create \
  --display-name="On-Call SMS" \
  --type=sms \
  --channel-labels=number=+1234567890
```

#### List Notification Channels

```bash
# Get list of notification channels with IDs
gcloud alpha monitoring channels list

# Export to file for reference
gcloud alpha monitoring channels list --format=json > notification_channels.json
```

---

## Log-based Metrics

### Create Custom Metrics for Security Events

#### 1. Failed Login Attempts Metric

```bash
gcloud logging metrics create failed_login_attempts \
  --description="Count of failed login attempts" \
  --log-filter='resource.type="gae_app"
AND textPayload:"Invalid credentials"
AND severity>=WARNING'
```

#### 2. SQL Error Metric (Potential Injection Attempts)

```bash
gcloud logging metrics create sql_errors \
  --description="Database errors that might indicate SQL injection" \
  --log-filter='resource.type="gae_app"
AND (textPayload:"pymysql.Error" OR textPayload:"SQL" OR textPayload:"syntax error")
AND severity>=ERROR'
```

#### 3. 500 Error Rate Metric

```bash
gcloud logging metrics create http_500_errors \
  --description="Count of HTTP 500 errors" \
  --log-filter='resource.type="gae_app"
AND httpRequest.status>=500'
```

#### 4. 401 Unauthorized Requests

```bash
gcloud logging metrics create unauthorized_requests \
  --description="Count of 401 unauthorized requests" \
  --log-filter='resource.type="gae_app"
AND httpRequest.status=401'
```

#### 5. Suspicious User Agent Metric

```bash
gcloud logging metrics create suspicious_user_agents \
  --description="Requests from known bot/scanner user agents" \
  --log-filter='resource.type="gae_app"
AND (httpRequest.userAgent:"sqlmap" OR httpRequest.userAgent:"nikto" OR httpRequest.userAgent:"nmap")'
```

#### 6. Database Connection Errors

```bash
gcloud logging metrics create database_connection_errors \
  --description="Database connection failures" \
  --log-filter='resource.type="gae_app"
AND textPayload:"Database connection error"
AND severity>=ERROR'
```

#### 7. Rapid Robot Pick/Return Activity (Potential Bot)

```bash
gcloud logging metrics create rapid_robot_transactions \
  --description="Users performing many robot transactions quickly" \
  --log-filter='resource.type="gae_app"
AND (textPayload:"Selecting a pet" OR textPayload:"Return request")'
```

### List All Custom Metrics

```bash
# View all custom log-based metrics
gcloud logging metrics list

# Get details of specific metric
gcloud logging metrics describe failed_login_attempts
```

---

## Alert Policies

### 1. Failed Login Alert (Brute Force Detection)

```bash
# Create alert for excessive failed logins
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="High Failed Login Rate" \
  --condition-display-name="Failed logins > 10 in 5 min" \
  --condition-threshold-value=10 \
  --condition-threshold-duration=300s \
  --condition-filter='metric.type="logging.googleapis.com/user/failed_login_attempts"
resource.type="gae_app"'
```

### 2. Application Error Rate Alert

```bash
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="High Error Rate - 500s" \
  --condition-display-name="500 errors > 5 in 1 min" \
  --condition-threshold-value=5 \
  --condition-threshold-duration=60s \
  --condition-filter='metric.type="logging.googleapis.com/user/http_500_errors"
resource.type="gae_app"'
```

### 3. Database Connection Failure Alert

```bash
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="Database Connection Failures" \
  --condition-display-name="DB connection errors > 3 in 5 min" \
  --condition-threshold-value=3 \
  --condition-threshold-duration=300s \
  --condition-filter='metric.type="logging.googleapis.com/user/database_connection_errors"
resource.type="cloudsql_database"'
```

### 4. SQL Injection Attempt Alert

```bash
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="Potential SQL Injection Attack" \
  --condition-display-name="SQL errors > 5 in 10 min" \
  --condition-threshold-value=5 \
  --condition-threshold-duration=600s \
  --condition-filter='metric.type="logging.googleapis.com/user/sql_errors"
resource.type="gae_app"'
```

### 5. Unauthorized Access Attempts

```bash
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="High Unauthorized Request Rate" \
  --condition-display-name="401 errors > 20 in 5 min" \
  --condition-threshold-value=20 \
  --condition-threshold-duration=300s \
  --condition-filter='metric.type="logging.googleapis.com/user/unauthorized_requests"
resource.type="gae_app"'
```

### 6. Cloud SQL CPU Usage Alert

```bash
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="Cloud SQL High CPU Usage" \
  --condition-display-name="CPU > 80% for 5 min" \
  --condition-threshold-value=0.8 \
  --condition-threshold-duration=300s \
  --condition-filter='metric.type="cloudsql.googleapis.com/database/cpu/utilization"
resource.type="cloudsql_database"'
```

### 7. App Engine Memory Alert

```bash
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="App Engine High Memory Usage" \
  --condition-display-name="Memory > 90%" \
  --condition-threshold-value=0.9 \
  --condition-threshold-duration=300s \
  --condition-filter='metric.type="appengine.googleapis.com/system/memory/usage"
resource.type="gae_app"'
```

### Create Alert Policy Using YAML (Advanced)

Save as `alert-policy.yaml`:

```yaml
displayName: "Critical Security Alert"
documentation:
  content: "Multiple security events detected. Investigate immediately."
conditions:
  - displayName: "Failed Login Spike"
    conditionThreshold:
      filter: 'metric.type="logging.googleapis.com/user/failed_login_attempts"'
      comparison: COMPARISON_GT
      thresholdValue: 10
      duration: 300s
      aggregations:
        - alignmentPeriod: 60s
          perSeriesAligner: ALIGN_RATE
notificationChannels:
  - [CHANNEL_ID]
alertStrategy:
  autoClose: 86400s
```

Deploy with:
```bash
gcloud alpha monitoring policies create --policy-from-file=alert-policy.yaml
```

---

## Uptime Checks

### 1. Application Health Check

```bash
# Create uptime check for main application
gcloud monitoring uptime create [CHECK_NAME] \
  --resource-type=uptime-url \
  --display-name="Robopety Application Health" \
  --http-check-path="/" \
  --use-ssl \
  --port=443 \
  --host=[YOUR_PROJECT_ID].appspot.com \
  --check-interval=60s \
  --timeout=10s
```

### 2. Login Endpoint Check

```bash
gcloud monitoring uptime create robopety-login-check \
  --resource-type=uptime-url \
  --display-name="Login Page Availability" \
  --http-check-path="/login" \
  --use-ssl \
  --port=443 \
  --host=[YOUR_PROJECT_ID].appspot.com \
  --check-interval=300s
```

### 3. API Endpoint Check

```bash
gcloud monitoring uptime create robopety-api-check \
  --resource-type=uptime-url \
  --display-name="API Health Check" \
  --http-check-path="/getallrobots" \
  --use-ssl \
  --port=443 \
  --host=[YOUR_PROJECT_ID].appspot.com \
  --check-interval=300s
```

### Create Uptime Alert Policy

```bash
# Alert when uptime check fails
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="Application Down Alert" \
  --condition-display-name="Uptime check failed" \
  --condition-filter='metric.type="monitoring.googleapis.com/uptime_check/check_passed"
resource.type="uptime_url"' \
  --condition-threshold-value=1 \
  --condition-threshold-duration=180s \
  --condition-comparison=COMPARISON_LT
```

---

## Dashboard Setup

### Create Custom Monitoring Dashboard

#### Option 1: Using gcloud CLI

Create `dashboard.json`:

```json
{
  "displayName": "Robopety Security & Performance Dashboard",
  "mosaicLayout": {
    "columns": 12,
    "tiles": [
      {
        "width": 6,
        "height": 4,
        "widget": {
          "title": "Failed Login Attempts",
          "xyChart": {
            "dataSets": [{
              "timeSeriesQuery": {
                "timeSeriesFilter": {
                  "filter": "metric.type=\"logging.googleapis.com/user/failed_login_attempts\" resource.type=\"gae_app\""
                }
              }
            }]
          }
        }
      },
      {
        "xPos": 6,
        "width": 6,
        "height": 4,
        "widget": {
          "title": "HTTP Error Rates",
          "xyChart": {
            "dataSets": [{
              "timeSeriesQuery": {
                "timeSeriesFilter": {
                  "filter": "metric.type=\"logging.googleapis.com/user/http_500_errors\" resource.type=\"gae_app\""
                }
              }
            }]
          }
        }
      },
      {
        "yPos": 4,
        "width": 6,
        "height": 4,
        "widget": {
          "title": "Database Connection Errors",
          "xyChart": {
            "dataSets": [{
              "timeSeriesQuery": {
                "timeSeriesFilter": {
                  "filter": "metric.type=\"logging.googleapis.com/user/database_connection_errors\" resource.type=\"gae_app\""
                }
              }
            }]
          }
        }
      },
      {
        "xPos": 6,
        "yPos": 4,
        "width": 6,
        "height": 4,
        "widget": {
          "title": "Cloud SQL CPU Usage",
          "xyChart": {
            "dataSets": [{
              "timeSeriesQuery": {
                "timeSeriesFilter": {
                  "filter": "metric.type=\"cloudsql.googleapis.com/database/cpu/utilization\" resource.type=\"cloudsql_database\""
                }
              }
            }]
          }
        }
      },
      {
        "yPos": 8,
        "width": 12,
        "height": 4,
        "widget": {
          "title": "Recent Error Logs",
          "logsPanel": {
            "resourceNames": ["projects/[PROJECT_ID]"],
            "filter": "resource.type=\"gae_app\" severity>=ERROR"
          }
        }
      }
    ]
  }
}
```

Deploy dashboard:
```bash
gcloud monitoring dashboards create --config-from-file=dashboard.json
```

#### Option 2: Manual Dashboard Creation

1. Go to Google Cloud Console
2. Navigate to **Monitoring** → **Dashboards**
3. Click **Create Dashboard**
4. Add these widgets:
   - **Failed Login Attempts** (Line Chart)
   - **HTTP 500 Errors** (Line Chart)
   - **Database Errors** (Line Chart)
   - **SQL Injection Attempts** (Line Chart)
   - **Active Users** (Scorecard)
   - **Request Latency** (Heatmap)
   - **Recent Errors** (Logs Panel)

---

## Security Monitoring

### Set Up Security Command Center (If Available)

```bash
# Enable Security Command Center API (requires organization-level permissions)
gcloud services enable securitycenter.googleapis.com

# Set up security findings
gcloud scc sources list --organization=[ORG_ID]
```

### Enable Cloud Armor (DDoS Protection)

**Note:** Requires upgrading from App Engine Standard to external HTTP(S) Load Balancer

```bash
# Create security policy
gcloud compute security-policies create robopety-security-policy \
    --description "Security policy for Robopety"

# Add rate limiting rule
gcloud compute security-policies rules create 1000 \
    --security-policy robopety-security-policy \
    --expression "true" \
    --action "rate-based-ban" \
    --rate-limit-threshold-count 100 \
    --rate-limit-threshold-interval-sec 60 \
    --ban-duration-sec 600

# Add SQL injection detection rule
gcloud compute security-policies rules create 2000 \
    --security-policy robopety-security-policy \
    --expression "evaluatePreconfiguredExpr('sqli-stable')" \
    --action "deny-403"
```

### Real-time Log Streaming for Security Analysis

```bash
# Stream all security-relevant logs in real-time
gcloud logging read "resource.type=gae_app AND (severity>=WARNING OR httpRequest.status>=400)" \
  --format=json \
  --freshness=5m \
  --order=desc \
  --limit=50
```

### Create Security Log Sink

```bash
# Export security logs to BigQuery for analysis
gcloud logging sinks create security-logs-sink \
  bigquery.googleapis.com/projects/[PROJECT_ID]/datasets/security_logs \
  --log-filter='resource.type="gae_app" AND (severity>=WARNING OR httpRequest.status>=400)'

# Export to Cloud Storage for long-term retention
gcloud logging sinks create security-logs-archive \
  storage.googleapis.com/[BUCKET_NAME] \
  --log-filter='resource.type="gae_app" AND severity>=ERROR'
```

---

## Cost Monitoring

### Set Up Budget Alerts

```bash
# Create budget alert for Cloud SQL
gcloud billing budgets create \
  --billing-account=[BILLING_ACCOUNT_ID] \
  --display-name="Cloud SQL Budget" \
  --budget-amount=50.00 \
  --threshold-rule=percent=50 \
  --threshold-rule=percent=80 \
  --threshold-rule=percent=100
```

### Monitor Unexpected Usage Spikes

```bash
# Create alert for unusual API calls (potential attack)
gcloud alpha monitoring policies create \
  --notification-channels=[CHANNEL_ID] \
  --display-name="Unusual API Request Volume" \
  --condition-display-name="Request count > 1000/min" \
  --condition-threshold-value=1000 \
  --condition-threshold-duration=60s \
  --condition-filter='metric.type="appengine.googleapis.com/http/server/response_count"
resource.type="gae_app"'
```

---

## Monitoring Best Practices

### 1. Alert Fatigue Prevention

- **Set appropriate thresholds** - Don't alert on every minor issue
- **Use severity levels** - P0 for critical, P3 for low priority
- **Implement escalation** - Escalate if not acknowledged within timeframe
- **Review alerts quarterly** - Tune based on false positives

### 2. Log Retention Strategy

```bash
# Set log retention to 30 days for cost optimization
gcloud logging buckets update _Default \
  --location=global \
  --retention-days=30

# Keep security logs for 1 year
gcloud logging buckets create security-bucket \
  --location=global \
  --retention-days=365
```

### 3. Regular Health Checks

Create a weekly monitoring review checklist:
- [ ] Review alert false positive rate
- [ ] Check dashboard for anomalies
- [ ] Verify notification channels working
- [ ] Review cost trends
- [ ] Update alert thresholds if needed

### 4. Automated Reports

```bash
# Schedule weekly security summary report
# (Requires Cloud Scheduler + Cloud Functions)
gcloud scheduler jobs create http weekly-security-report \
  --schedule="0 9 * * 1" \
  --uri="https://[YOUR_REGION]-[PROJECT_ID].cloudfunctions.net/generateSecurityReport" \
  --http-method=POST
```

---

## Testing Your Monitoring Setup

### 1. Test Failed Login Alert

```bash
# Simulate failed login attempts
for i in {1..15}; do
  curl -X POST https://[PROJECT_ID].appspot.com/userlogin \
    -d "email=test@example.com&password=wrongpassword"
  sleep 1
done

# You should receive an alert within 5 minutes
```

### 2. Test Error Alert

```bash
# Trigger 500 errors (requires a test endpoint)
for i in {1..10}; do
  curl https://[PROJECT_ID].appspot.com/nonexistent-endpoint
  sleep 1
done
```

### 3. Test Uptime Check

```bash
# Temporarily stop app version to trigger uptime alert
gcloud app versions stop [VERSION]

# Wait for uptime check to detect (2-3 check intervals)
# Restart version
gcloud app versions start [VERSION]
```

### 4. Verify Notifications

```bash
# Check notification channel delivery
gcloud alpha monitoring channels describe [CHANNEL_ID]

# Test send (requires Alpha API)
gcloud alpha monitoring channels test [CHANNEL_ID]
```

---

## Monitoring Checklist

### Initial Setup
- [ ] Enable Cloud Monitoring API
- [ ] Create notification channels (Email, Slack, SMS)
- [ ] Create log-based metrics
- [ ] Set up alert policies
- [ ] Configure uptime checks
- [ ] Create monitoring dashboard
- [ ] Set up log sinks for archival
- [ ] Configure budget alerts

### Daily Monitoring
- [ ] Check dashboard for anomalies
- [ ] Review overnight alerts
- [ ] Verify all services are healthy
- [ ] Check for new security findings

### Weekly Review
- [ ] Review alert patterns
- [ ] Analyze false positive rate
- [ ] Check cost trends
- [ ] Review error logs
- [ ] Update documentation

### Monthly Maintenance
- [ ] Tune alert thresholds
- [ ] Review and clean up old logs
- [ ] Update notification contacts
- [ ] Test disaster recovery procedures
- [ ] Review access logs

---

## Troubleshooting

### Alerts Not Firing

```bash
# Check if metrics are being collected
gcloud logging metrics describe [METRIC_NAME]

# Verify log filter matches your logs
gcloud logging read --limit 10 '[YOUR_LOG_FILTER]'

# Check notification channel status
gcloud alpha monitoring channels list
```

### Too Many False Positives

```bash
# Update alert threshold
gcloud alpha monitoring policies update [POLICY_ID] \
  --update-condition-threshold-value=20

# Add alignment period to smooth out spikes
# Edit via Console: Monitoring → Alerting → Edit Policy → Add Alignment
```

### Missing Logs

```bash
# Check if App Engine is logging correctly
gcloud app logs tail -s default

# Verify logging is enabled
gcloud app describe --format="get(serviceConfig.additionalHttpRules)"
```

---

## Advanced Monitoring with Cloud Functions

### Create Automated Security Scanner

Save as `security_scanner.py`:

```python
import logging
from google.cloud import logging as cloud_logging
from datetime import datetime, timedelta

def scan_for_threats(request):
    """Cloud Function to scan logs for security threats"""
    client = cloud_logging.Client()
    
    # Define time window (last hour)
    end_time = datetime.utcnow()
    start_time = end_time - timedelta(hours=1)
    
    # Check for SQL injection patterns
    filter_str = f'''
    resource.type="gae_app"
    AND timestamp>="{start_time.isoformat()}Z"
    AND (textPayload:"SELECT" OR textPayload:"INSERT" OR textPayload:"DROP")
    '''
    
    entries = list(client.list_entries(filter_=filter_str, max_results=100))
    
    if len(entries) > 10:
        # Send alert
        return {"status": "threat_detected", "count": len(entries)}
    
    return {"status": "ok"}
```

Deploy:
```bash
gcloud functions deploy security-scanner \
  --runtime python39 \
  --trigger-http \
  --entry-point scan_for_threats \
  --allow-unauthenticated
```

---

## Quick Reference Commands

```bash
# View all alerts
gcloud alpha monitoring policies list

# View active incidents
gcloud alpha monitoring policies conditions list [POLICY_ID]

# View dashboard
echo "https://console.cloud.google.com/monitoring/dashboards"

# Stream live logs
gcloud app logs tail -s default

# Check current metrics
gcloud logging metrics list

# Test notification
gcloud alpha monitoring channels test [CHANNEL_ID]

# View recent errors
gcloud logging read "severity>=ERROR" --limit=20 --format=json
```

---

## Resources

- **Cloud Monitoring Docs:** https://cloud.google.com/monitoring/docs
- **Alert Policies Guide:** https://cloud.google.com/monitoring/alerts
- **Log-based Metrics:** https://cloud.google.com/logging/docs/logs-based-metrics
- **Uptime Checks:** https://cloud.google.com/monitoring/uptime-checks

---

**Last Updated:** November 1, 2025  
**Maintainer:** Security Team

*Review and update this document whenever monitoring requirements change.*



