# Incident Response Scripts

Automated tools for Robopety incident response and security monitoring.

## Quick Reference

| Script | Purpose | Usage |
|--------|---------|-------|
| `setup_monitoring.sh` | Set up monitoring and alerts | `./scripts/setup_monitoring.sh` |
| `incident_response.sh` | Interactive incident response menu | `./scripts/incident_response.sh` |
| `emergency_rollback.sh` | Quick application rollback | `./scripts/emergency_rollback.sh [version]` |
| `block_ip.sh` | Block malicious IP addresses | `./scripts/block_ip.sh <ip_address>` |
| `security_audit.py` | Scan code for vulnerabilities | `python scripts/security_audit.py` |
| `log_analyzer.py` | Analyze logs for incidents | `python scripts/log_analyzer.py --hours 24` |

---

## Script Details

### 1. setup_monitoring.sh

Automated setup of Google Cloud Monitoring infrastructure.

**Features:**
- Enables required APIs
- Creates log-based metrics
- Sets up alert policies
- Configures uptime checks
- Sets log retention policies

**Usage:**
```bash
chmod +x scripts/setup_monitoring.sh
./scripts/setup_monitoring.sh
```

**First-time setup:**
```bash
# Will prompt for email for alerts
./scripts/setup_monitoring.sh

# Follow prompts to configure notification channels
```

---

### 2. incident_response.sh

Interactive menu for common incident response actions.

**Features:**
- Check system status
- View recent errors
- Check failed login attempts
- Emergency rollback
- Block IP addresses
- Collect forensic evidence
- Generate security reports
- Export logs

**Usage:**
```bash
chmod +x scripts/incident_response.sh
./scripts/incident_response.sh
```

**Example workflow:**
1. Run script
2. Select option 1 to check system status
3. If issues found, select option 6 to collect evidence
4. Use option 4 for emergency rollback if needed

---

### 3. emergency_rollback.sh

Fast rollback to previous application version.

**Features:**
- Takes snapshot of current state
- Lists available versions
- Auto-selects previous version
- Switches 100% traffic instantly
- Creates rollback record

**Usage:**
```bash
chmod +x scripts/emergency_rollback.sh

# Interactive mode (prompts for version)
./scripts/emergency_rollback.sh

# Auto-rollback to previous version
./scripts/emergency_rollback.sh auto

# Rollback to specific version
./scripts/emergency_rollback.sh v20231101-1500
```

**Safety:**
- Saves logs before rollback
- Creates rollback record
- Requires confirmation
- Preserves current version for investigation

---

### 4. block_ip.sh

Manage App Engine firewall rules to block malicious IPs.

**Features:**
- Block individual IPs
- View blocked IPs
- Unblock IPs
- Show recent activity from IP
- Analyze logs for suspicious IPs
- Maintains block log

**Usage:**
```bash
chmod +x scripts/block_ip.sh

# Block an IP address
./scripts/block_ip.sh 192.168.1.100

# List all firewall rules
./scripts/block_ip.sh --list

# Unblock an IP (remove rule)
./scripts/block_ip.sh --unblock 1234

# Find suspicious IPs in logs
./scripts/block_ip.sh --analyze
```

**Examples:**
```bash
# Quick block during incident
./scripts/block_ip.sh 203.0.113.42

# Review current blocks
./scripts/block_ip.sh --list

# Analyze and block in one workflow
./scripts/block_ip.sh --analyze
# Copy IP from output
./scripts/block_ip.sh 203.0.113.42
```

---

### 5. security_audit.py

Automated security vulnerability scanner for Python code.

**Features:**
- Detects SQL injection vulnerabilities
- Finds hardcoded secrets
- Checks for debug mode
- Identifies missing authentication
- Validates input handling
- Checks CSRF protection
- Generates detailed report

**Usage:**
```bash
python scripts/security_audit.py

# Output shows:
# - CRITICAL issues (fix immediately)
# - HIGH priority issues
# - MEDIUM priority issues
# - Generates security_audit_report.txt
```

**Detected Vulnerabilities:**
- ❌ SQL injection (f-strings, concatenation)
- ❌ Hardcoded passwords/API keys
- ❌ Debug mode enabled
- ❌ Routes without authentication
- ❌ Missing input validation
- ❌ Missing CSRF protection

**Example output:**
```
CRITICAL Issues:
• SQL Injection
  File: database.py:62
  Description: F-string used in SQL query
  Code: query = f"SELECT * FROM users WHERE id = {userId}"
```

---

### 6. log_analyzer.py

Comprehensive log analysis for security incidents.

**Features:**
- Analyzes failed login attempts
- Detects SQL injection attempts
- Identifies error patterns
- Tracks unauthorized access
- Finds traffic anomalies
- Generates security report

**Usage:**
```bash
# Analyze last hour (default)
python scripts/log_analyzer.py

# Analyze last 24 hours
python scripts/log_analyzer.py --hours 24

# Save report to file
python scripts/log_analyzer.py --hours 24 --output incident_report.txt

# Specific analyses
python scripts/log_analyzer.py --failed-logins
python scripts/log_analyzer.py --errors
python scripts/log_analyzer.py --sql-injection
```

**Output includes:**
- Failed login attempt summary
- Error type breakdown
- Unauthorized access patterns
- SQL injection detection
- Traffic pattern analysis
- Actionable recommendations

**Example:**
```bash
# During incident investigation
python scripts/log_analyzer.py --hours 6 --output incident_$(date +%Y%m%d).txt

# Review output for:
# - High-volume IPs (possible DDoS)
# - Failed login spikes (brute force)
# - SQL errors (injection attempts)
# - Traffic anomalies
```

---

## Installation & Setup

### Prerequisites

```bash
# Install Google Cloud SDK
# macOS:
brew install --cask google-cloud-sdk

# Windows: Download from https://cloud.google.com/sdk/docs/install

# Authenticate
gcloud auth login
gcloud config set project YOUR_PROJECT_ID
```

### Make Scripts Executable (Unix/macOS)

```bash
chmod +x scripts/*.sh
```

### Install Python Dependencies

```bash
# For security_audit.py and log_analyzer.py
pip install -r requirements.txt
```

---

## Common Incident Response Workflows

### Workflow 1: Suspected Brute Force Attack

```bash
# 1. Analyze logs for failed logins
python scripts/log_analyzer.py --failed-logins

# 2. Identify attacking IPs
./scripts/block_ip.sh --analyze

# 3. Block the attacker
./scripts/block_ip.sh 203.0.113.42

# 4. Generate full security report
python scripts/log_analyzer.py --hours 24 --output brute_force_incident.txt
```

### Workflow 2: Application Error Spike

```bash
# 1. Check system status
./scripts/incident_response.sh
# Select option 1: Check System Status

# 2. View recent errors
# Select option 2: View Recent Errors

# 3. If critical, perform emergency rollback
./scripts/emergency_rollback.sh auto

# 4. Collect evidence for post-mortem
./scripts/incident_response.sh
# Select option 6: Collect Incident Evidence
```

### Workflow 3: Suspected SQL Injection

```bash
# 1. Check for SQL injection attempts
python scripts/log_analyzer.py --sql-injection --hours 6

# 2. Run security audit
python scripts/security_audit.py

# 3. If vulnerabilities found, block attacking IPs
./scripts/block_ip.sh <attacker_ip>

# 4. Fix vulnerabilities (see INCIDENT_RESPONSE.md)
# 5. Deploy patched version
```

### Workflow 4: Initial Monitoring Setup

```bash
# 1. Run one-time setup
./scripts/setup_monitoring.sh

# 2. Verify alerts are working
gcloud alpha monitoring policies list

# 3. Create dashboard
# Visit: https://console.cloud.google.com/monitoring/dashboards

# 4. Test with security audit
python scripts/security_audit.py
```

---

## Scheduled Automation

### Daily Security Scan (Cron)

```bash
# Add to crontab
crontab -e

# Run security audit daily at 2 AM
0 2 * * * cd /path/to/robopety && python scripts/security_audit.py > daily_audit.log

# Analyze logs daily at 6 AM
0 6 * * * cd /path/to/robopety && python scripts/log_analyzer.py --hours 24 --output daily_security_report.txt
```

### Cloud Scheduler (GCP)

```bash
# Create Cloud Function wrapper for log analyzer
gcloud functions deploy daily-security-scan \
  --runtime python39 \
  --trigger-http \
  --entry-point analyze_logs

# Schedule daily execution
gcloud scheduler jobs create http daily-security-scan \
  --schedule="0 6 * * *" \
  --uri="https://REGION-PROJECT.cloudfunctions.net/daily-security-scan" \
  --http-method=POST
```

---

## Troubleshooting

### Scripts not executable

```bash
# Windows (PowerShell)
# Use: bash scripts/script_name.sh
# Or: sh scripts/script_name.sh

# macOS/Linux
chmod +x scripts/*.sh
```

### gcloud command not found

```bash
# Add to PATH
export PATH=$PATH:/path/to/google-cloud-sdk/bin

# Or reinstall
brew install --cask google-cloud-sdk  # macOS
```

### Permission denied errors

```bash
# Ensure you're authenticated
gcloud auth login

# Set correct project
gcloud config set project YOUR_PROJECT_ID

# Check permissions
gcloud projects get-iam-policy YOUR_PROJECT_ID
```

### Python script errors

```bash
# Install dependencies
pip install -r requirements.txt

# Check Python version (requires 3.6+)
python --version
```

---

## Security Best Practices

1. **Access Control**
   - Limit who can run these scripts
   - Audit script executions
   - Rotate credentials regularly

2. **Evidence Preservation**
   - Always collect evidence before remediation
   - Save rollback logs
   - Archive incident reports

3. **Testing**
   - Test scripts in non-production first
   - Verify rollback procedures work
   - Practice incident scenarios

4. **Documentation**
   - Document each script execution
   - Maintain incident timeline
   - Update runbooks based on learnings

---

## Support & Documentation

- **Full Incident Response Plan:** See `INCIDENT_RESPONSE.md`
- **Monitoring Setup Guide:** See `MONITORING_SETUP.md`
- **Deployment Guide:** See `DEPLOYMENT_GUIDE.md`

---

## Contributing

When adding new scripts:

1. Add to this README
2. Include help/usage information
3. Follow naming convention
4. Add error handling
5. Test thoroughly
6. Document in INCIDENT_RESPONSE.md

---

**Last Updated:** November 1, 2025



