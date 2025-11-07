# Incident Response Plan - Robopety 🤖🚨

**Project:** Robopety - Robot Pet Adoption Platform  
**Version:** 1.0  
**Last Updated:** November 1, 2025

---

## Table of Contents

1. [Overview](#overview)
2. [Incident Classification](#incident-classification)
3. [Response Team Roles](#response-team-roles)
4. [Incident Response Phases](#incident-response-phases)
5. [Incident Types & Procedures](#incident-types--procedures)
6. [Communication Protocols](#communication-protocols)
7. [Recovery Procedures](#recovery-procedures)
8. [Post-Incident Activities](#post-incident-activities)
9. [Emergency Contacts & Resources](#emergency-contacts--resources)

---

## Overview

### Purpose
This document provides a structured approach to identifying, responding to, and recovering from security and operational incidents affecting the Robopety application.

### Scope
This plan covers all components of the Robopety infrastructure:
- **Application Layer:** Flask web application (Google App Engine)
- **Database:** MySQL (Google Cloud SQL)
- **Storage:** Google Cloud Storage (robot images)
- **Authentication:** JWT tokens and bcrypt password hashing
- **User Data:** Email, username, password hashes, pet ownership records

### Incident Definition
An incident is any event that:
- Compromises confidentiality, integrity, or availability of data
- Disrupts normal service operations
- Violates security policies or regulations
- Poses a risk to users or the organization

---

## Incident Classification

### Severity Levels

| Level | Definition | Response Time | Examples |
|-------|-----------|---------------|----------|
| **P0 - Critical** | Complete service outage or active security breach | Immediate (< 15 min) | Database compromised, mass data leak, service down |
| **P1 - High** | Major functionality impaired or potential breach | < 1 hour | Authentication bypass, SQL injection detected, Cloud SQL offline |
| **P2 - Medium** | Limited functionality affected | < 4 hours | Single user account compromised, image serving errors |
| **P3 - Low** | Minor issues with workarounds available | < 24 hours | UI bugs, slow performance, minor logging errors |

---

## Response Team Roles

### Incident Commander (IC)
- **Primary:** Project Lead / Senior Developer
- **Responsibilities:**
  - Declare incidents and assign severity
  - Coordinate response activities
  - Make critical decisions
  - Communicate with stakeholders

### Technical Lead
- **Primary:** Backend Developer
- **Responsibilities:**
  - Investigate technical root cause
  - Implement fixes and patches
  - Execute recovery procedures
  - Document technical findings

### Communications Lead
- **Primary:** Product Manager / Team Lead
- **Responsibilities:**
  - Notify affected users
  - Update status pages
  - Draft incident reports
  - Coordinate with external parties (if needed)

### Security Analyst
- **Primary:** Security Engineer / DevOps
- **Responsibilities:**
  - Assess security impact
  - Collect and preserve evidence
  - Identify attack vectors
  - Recommend security improvements

---

## Incident Response Phases

### Phase 1: Detection & Identification (0-15 minutes)

#### Detection Methods
1. **Automated Monitoring**
   ```bash
   # Monitor application logs in real-time
   gcloud app logs tail -s default
   
   # Check for error spikes
   gcloud logging read "resource.type=gae_app AND severity>=ERROR" --limit 50 --format json
   ```

2. **User Reports**
   - Monitor support channels
   - Check social media mentions
   - Review user feedback forms

3. **Security Alerts**
   - Failed login attempts
   - Unusual database queries
   - Unexpected traffic patterns

#### Immediate Actions
```bash
# 1. Check service health
gcloud app versions list
gcloud sql instances list
gcloud storage buckets list

# 2. Review recent deployments
gcloud app versions list --service=default --sort-by=~version.createTime --limit 5

# 3. Check authentication logs
gcloud logging read "resource.type=gae_app AND textPayload=~'login\|signup'" --limit 100
```

**Decision Point:** Is this a confirmed incident? If YES → Proceed to Phase 2

---

### Phase 2: Containment (15 minutes - 2 hours)

#### Immediate Containment Actions

##### For Security Breaches:

1. **Isolate Compromised Components**
   ```bash
   # Stop traffic to affected version
   gcloud app services set-traffic default --splits [SAFE_VERSION]=1.0
   
   # Disable compromised service account (if applicable)
   gcloud iam service-accounts disable [SERVICE_ACCOUNT_EMAIL]
   
   # Revoke all active JWT tokens (requires database update)
   # Option 1: Change JWT_SECRET in app.yaml and redeploy
   # Option 2: Add token blacklist to database
   ```

2. **Block Malicious Traffic**
   ```bash
   # Configure App Engine firewall rules
   gcloud app firewall-rules create 100 --action=DENY --source-range=[MALICIOUS_IP]/32
   
   # View current firewall rules
   gcloud app firewall-rules list
   ```

3. **Preserve Evidence**
   ```bash
   # Export logs for forensic analysis
   gcloud logging read "resource.type=gae_app AND timestamp>='[INCIDENT_START_TIME]'" \
     --format json > incident_logs_$(date +%Y%m%d_%H%M%S).json
   
   # Take database snapshot
   gcloud sql backups create --instance=robo --description="Pre-incident snapshot"
   
   # List recent database operations
   gcloud sql operations list --instance=robo --limit=20
   ```

##### For Database Compromise:

```bash
# 1. Immediately restrict database access
gcloud sql instances patch robo --authorized-networks=""

# 2. Create emergency backup
gcloud sql export sql robo gs://[BACKUP_BUCKET]/emergency_backup_$(date +%Y%m%d_%H%M%S).sql \
  --database=ROBOPETY

# 3. Review recent database users
gcloud sql users list --instance=robo

# 4. Reset database password
gcloud sql users set-password [USERNAME] --instance=robo --password=[NEW_PASSWORD]
```

##### For Application Vulnerabilities:

```bash
# 1. Rollback to last known good version
gcloud app deploy --version=[LAST_GOOD_VERSION] --no-promote
gcloud app services set-traffic default --splits [LAST_GOOD_VERSION]=1.0

# 2. Take application offline if critical (last resort)
gcloud app versions stop [AFFECTED_VERSION]

# 3. Enable maintenance mode (requires custom implementation)
# Deploy a maintenance page to inform users
```

#### Short-term Containment
- Change all secrets and credentials:
  ```bash
  # Generate new JWT secret
  python3 -c "import secrets; print(secrets.token_urlsafe(32))"
  
  # Update app.yaml with new secrets
  # Redeploy application
  gcloud app deploy
  ```

- Force password reset for affected users (if needed)
- Implement temporary access restrictions

---

### Phase 3: Investigation & Analysis (Concurrent with Containment)

#### Key Investigation Areas

1. **Application Logs Analysis**
   ```bash
   # Search for SQL injection attempts
   gcloud logging read "resource.type=gae_app AND textPayload=~'SELECT|INSERT|UPDATE|DELETE|DROP'" \
     --limit 500 --format json
   
   # Check for authentication failures
   gcloud logging read "resource.type=gae_app AND textPayload=~'Invalid credentials|401'" \
     --limit 200
   
   # Identify suspicious IP addresses
   gcloud logging read "resource.type=gae_app" --format json | \
     jq -r '.[] | .httpRequest.remoteIp' | sort | uniq -c | sort -rn
   ```

2. **Database Audit**
   ```bash
   # Connect to database for manual inspection
   gcloud sql connect robo --user=root --quiet
   ```
   
   SQL queries to run:
   ```sql
   -- Check for unusual user account creation
   SELECT * FROM users ORDER BY id DESC LIMIT 20;
   
   -- Identify suspicious robot transactions
   SELECT ur.*, u.username, r.name 
   FROM user_robots ur 
   JOIN users u ON ur.user_id = u.id 
   JOIN robots r ON ur.robot_id = r.id 
   ORDER BY ur.id DESC LIMIT 50;
   
   -- Look for duplicate or rapid transactions (possible race condition exploit)
   SELECT user_id, COUNT(*) as count 
   FROM user_robots 
   WHERE action='pick' 
   GROUP BY user_id 
   HAVING count > 10;
   
   -- Check for malformed data
   SELECT * FROM users WHERE email NOT LIKE '%@%' OR username = '';
   SELECT * FROM user_robots WHERE user_id NOT IN (SELECT id FROM users);
   ```

3. **Code Vulnerability Review**

   **High-Risk Areas in Codebase:**
   
   | File | Line | Vulnerability | Severity |
   |------|------|---------------|----------|
   | `database.py` | 62, 84, 136, 151, 169, 195 | SQL Injection (f-string query) | **CRITICAL** |
   | `main.py` | 52 | No authentication check on user page | High |
   | `database.py` | 10-24 | No connection pooling (DoS risk) | Medium |
   | `main.py` | 322 | Debug mode in production | Medium |
   
   **Immediate Code Review:**
   ```bash
   # Search for f-string SQL queries (SQL injection risk)
   grep -rn "query = f\"" database.py
   
   # Check for hardcoded secrets
   grep -rn "password\|secret\|key" *.py | grep -v "environ.get"
   
   # Look for debug mode
   grep -rn "debug=True" *.py
   ```

4. **Access Review**
   ```bash
   # List IAM policies
   gcloud projects get-iam-policy [PROJECT_ID]
   
   # Review Cloud SQL access
   gcloud sql instances describe robo --format="table(settings.ipConfiguration)"
   
   # Check service accounts
   gcloud iam service-accounts list
   ```

#### Root Cause Analysis Questions
- **What happened?** (Timeline of events)
- **How did it happen?** (Attack vector or failure mode)
- **When was it first detected?** (Detection lag)
- **Who was affected?** (User impact scope)
- **Why did controls fail?** (Security gaps)
- **What data was accessed/modified?** (Data impact)

---

### Phase 4: Eradication (2-8 hours)

#### Remove Threat

1. **Patch Vulnerabilities**
   
   **Critical: Fix SQL Injection Vulnerabilities**
   ```python
   # BEFORE (VULNERABLE):
   query = f"SELECT username FROM users WHERE id = {userId}"
   
   # AFTER (SECURE):
   query = "SELECT username FROM users WHERE id = %s"
   cursor.execute(query, (userId,))
   ```

   Apply this fix to all occurrences in `database.py`:
   - Lines 62, 84 (`get_user_by_id`, `get_robot_by_id`)
   - Lines 136, 151 (`get_user_robot_by_user`, `get_user_robot_by_robot`)
   - Lines 169, 195 (`select_pet`, `return_pet`)

2. **Remove Malicious Code/Data**
   ```sql
   -- Remove suspicious user accounts
   DELETE FROM users WHERE email IN ('malicious@example.com', 'attacker@evil.com');
   
   -- Clean up fraudulent transactions
   DELETE FROM user_robots WHERE id IN (SELECT id FROM suspicious_transactions);
   ```

3. **Update Security Controls**
   ```bash
   # Add rate limiting with App Engine
   # Create dispatch.yaml for traffic management
   
   # Enable Cloud Armor (requires upgrade)
   # Configure DDoS protection
   ```

4. **Rotate All Credentials**
   ```bash
   # Rotate database password
   gcloud sql users set-password root --instance=robo --password=[NEW_PASSWORD]
   
   # Update app.yaml with new credentials
   # Generate new JWT_SECRET
   # Redeploy application
   gcloud app deploy
   ```

---

### Phase 5: Recovery (4-24 hours)

#### Restore Normal Operations

1. **Database Restoration (if needed)**
   ```bash
   # List available backups
   gcloud sql backups list --instance=robo
   
   # Restore from backup
   gcloud sql backups restore [BACKUP_ID] --backup-instance=robo --backup-id=[ID]
   
   # Verify data integrity
   gcloud sql connect robo --user=root
   ```
   
   ```sql
   SELECT COUNT(*) FROM users;
   SELECT COUNT(*) FROM robots;
   SELECT COUNT(*) FROM user_robots;
   ```

2. **Deploy Fixed Application**
   ```bash
   # Run local tests first
   python3 -m pytest tests/
   
   # Deploy to staging (if available)
   gcloud app deploy --version=staging --no-promote
   
   # Test staging version
   curl https://staging-dot-[PROJECT_ID].appspot.com/
   
   # Deploy to production
   gcloud app deploy --version=v2-fixed
   
   # Gradual rollout
   gcloud app services set-traffic default --splits v2-fixed=0.1,previous=0.9
   # Monitor for 30 minutes
   gcloud app services set-traffic default --splits v2-fixed=0.5,previous=0.5
   # Monitor for 1 hour
   gcloud app services set-traffic default --splits v2-fixed=1.0
   ```

3. **Verify System Health**
   ```bash
   # Check application status
   gcloud app versions list
   
   # Monitor error rates
   gcloud logging read "resource.type=gae_app AND severity>=ERROR" \
     --limit 20 --format="table(timestamp,severity,textPayload)"
   
   # Test critical functionality
   curl -X POST https://[PROJECT_ID].appspot.com/userlogin \
     -d "email=test@example.com&password=testpass"
   ```

4. **User Communication**
   - Notify users that service is restored
   - Request password resets (if needed)
   - Provide incident summary (transparency)

---

### Phase 6: Post-Incident Review (1-3 days after resolution)

#### Conduct Post-Mortem Meeting

**Agenda:**
1. Incident timeline review
2. What went well
3. What went poorly
4. Where we got lucky
5. Action items

#### Document Findings

**Post-Incident Report Template:**

```markdown
# Incident Report: [INCIDENT-YYYY-MM-DD-XXX]

## Executive Summary
- **Date/Time:** [Start] - [End]
- **Duration:** [X hours]
- **Severity:** [P0/P1/P2/P3]
- **Impact:** [X users affected, Y downtime]
- **Root Cause:** [Brief description]

## Timeline
| Time | Event | Action Taken |
|------|-------|--------------|
| 14:30 | First alert received | IC notified |
| 14:45 | Incident declared P1 | Response team assembled |
| 15:00 | Root cause identified | Containment initiated |

## Technical Details
- **Vulnerability:** [Description]
- **Attack Vector:** [How it was exploited]
- **Affected Components:** [List]
- **Data Impact:** [What data was accessed/modified]

## Response Effectiveness
- **Detection:** [How quickly we detected it]
- **Containment:** [How effective was containment]
- **Communication:** [Quality of updates]

## Lessons Learned
### What Worked Well
1. [Item]
2. [Item]

### What Needs Improvement
1. [Item]
2. [Item]

## Action Items
| Action | Owner | Deadline | Priority |
|--------|-------|----------|----------|
| Fix SQL injection in database.py | Backend Dev | ASAP | P0 |
| Implement rate limiting | DevOps | 1 week | P1 |
| Security audit of codebase | Security Team | 2 weeks | P1 |

## Preventive Measures
[List of improvements to prevent recurrence]
```

#### Implement Improvements

**Required Action Items (Based on Current Codebase):**

1. **Fix SQL Injection Vulnerabilities (CRITICAL - Do Immediately)**
   - Use parameterized queries throughout `database.py`
   - Add input validation and sanitization
   - Implement prepared statements

2. **Add Authentication to Protected Routes**
   ```python
   # Add JWT verification decorator
   from functools import wraps
   
   def require_auth(f):
       @wraps(f)
       def decorated_function(*args, **kwargs):
           token = request.cookies.get('token')
           if not token:
               return redirect('/login')
           try:
               jwt.decode(token, jwt_secret, algorithms=['HS256'])
           except jwt.InvalidTokenError:
               return redirect('/login')
           return f(*args, **kwargs)
       return decorated_function
   
   # Apply to user page
   @app.route("/user/<id>", methods=("GET", "POST"))
   @require_auth
   def user(id):
       return render_template("user.html")
   ```

3. **Disable Debug Mode in Production**
   ```python
   # main.py line 322
   app.run(host="127.0.0.1", port=8080, debug=False)  # ✓ Already correct
   ```

4. **Implement Database Connection Pooling**
   ```python
   # Use connection pooling to prevent resource exhaustion
   from sqlalchemy import create_engine
   from sqlalchemy.pool import QueuePool
   ```

5. **Add Rate Limiting**
   ```python
   from flask_limiter import Limiter
   from flask_limiter.util import get_remote_address
   
   limiter = Limiter(
       app,
       key_func=get_remote_address,
       default_limits=["200 per day", "50 per hour"]
   )
   
   @app.route("/userlogin", methods=["POST"])
   @limiter.limit("5 per minute")
   def userlogin():
       # ... existing code
   ```

6. **Add Security Headers**
   ```python
   from flask_talisman import Talisman
   
   Talisman(app, 
       force_https=True,
       content_security_policy={
           'default-src': "'self'",
           'img-src': ['*', 'data:'],
       }
   )
   ```

7. **Implement Logging & Monitoring**
   ```python
   import logging
   
   logging.basicConfig(level=logging.INFO)
   logger = logging.getLogger(__name__)
   
   # Log security events
   @app.route("/userlogin", methods=["POST"])
   def userlogin():
       email = request.form.get("email")
       # ... authentication logic
       if login_failed:
           logger.warning(f"Failed login attempt for {email} from {request.remote_addr}")
   ```

---

## Incident Types & Procedures

### 1. SQL Injection Attack

**Indicators:**
- Unusual SQL queries in logs
- Unexpected database errors
- Unauthorized data access
- Database performance degradation

**Response Steps:**
1. **Immediate:** Block attacker IP via firewall
   ```bash
   gcloud app firewall-rules create 100 --action=DENY --source-range=[ATTACKER_IP]/32
   ```

2. **Containment:** Restrict database access
   ```bash
   gcloud sql instances patch robo --authorized-networks="[TRUSTED_IP_ONLY]"
   ```

3. **Investigation:** Review query logs
   ```bash
   gcloud logging read "resource.type=cloudsql_database" --limit 200
   ```

4. **Eradication:** Fix vulnerable code (parameterized queries)

5. **Recovery:** Deploy patched version

**Prevention:**
- Use parameterized queries exclusively
- Implement input validation
- Regular code security audits
- Use ORM (SQLAlchemy) instead of raw SQL

---

### 2. Unauthorized Access / Account Takeover

**Indicators:**
- Multiple failed login attempts
- Login from unusual locations
- Unexpected password changes
- Unusual robot pick/return patterns

**Response Steps:**
1. **Immediate:** Suspend affected user accounts
   ```sql
   UPDATE users SET suspended=1 WHERE id IN ([AFFECTED_IDS]);
   ```

2. **Containment:** Force logout by changing JWT_SECRET
   ```bash
   # Update JWT_SECRET in app.yaml
   gcloud app deploy
   ```

3. **Investigation:** Review authentication logs
   ```bash
   gcloud logging read "textPayload=~'login|signup'" --limit 500 --format json
   ```

4. **Notify:** Contact affected users via email

5. **Recovery:** Allow users to reset passwords

**Prevention:**
- Implement rate limiting on login endpoint
- Add CAPTCHA after failed attempts
- Enable multi-factor authentication (MFA)
- Monitor for credential stuffing attacks

---

### 3. Data Breach / Unauthorized Data Access

**Indicators:**
- Bulk data exports
- Unauthorized API calls
- Database dump attempts
- User data appearing externally

**Response Steps:**
1. **Immediate:** Identify scope of breach
   ```sql
   -- Check for bulk data access patterns
   SELECT user_id, COUNT(*) as access_count, MAX(timestamp) as last_access
   FROM access_logs
   GROUP BY user_id
   HAVING access_count > 100;
   ```

2. **Containment:** Revoke access, change credentials

3. **Legal:** Determine breach notification requirements
   - GDPR (EU users): 72-hour notification requirement
   - CCPA (California users): Specific notification rules
   - Consult legal counsel

4. **User Notification:** Prepare communication
   - What happened
   - What data was affected
   - What we're doing about it
   - What users should do

5. **Regulatory:** File required reports

**Prevention:**
- Encrypt sensitive data at rest
- Implement access controls and least privilege
- Regular security audits
- Data loss prevention (DLP) tools

---

### 4. Service Outage / Denial of Service

**Indicators:**
- Application unreachable
- High error rates (5xx errors)
- Database connection failures
- Timeout errors

**Response Steps:**

**A. Application Outage:**
```bash
# Check App Engine status
gcloud app versions list
gcloud app services list

# Check recent deployments
gcloud app versions list --sort-by=~version.createTime --limit 5

# View logs for errors
gcloud app logs tail -s default

# Rollback if caused by bad deployment
gcloud app services set-traffic default --splits [PREVIOUS_VERSION]=1.0
```

**B. Database Outage:**
```bash
# Check Cloud SQL status
gcloud sql instances describe robo

# Check operations
gcloud sql operations list --instance=robo

# Restart instance if needed
gcloud sql instances restart robo

# Check for runaway queries
gcloud sql operations list --instance=robo --filter="status=RUNNING"
```

**C. DDoS Attack:**
```bash
# Analyze traffic patterns
gcloud logging read "resource.type=gae_app" --format json | \
  jq -r '.[] | .httpRequest.remoteIp' | sort | uniq -c | sort -rn | head -20

# Block attacking IPs
for ip in $(cat attacking_ips.txt); do
  gcloud app firewall-rules create $RANDOM --action=DENY --source-range=$ip/32
done

# Enable Cloud Armor (requires upgrade to load balancer)
```

**D. Resource Exhaustion:**
```bash
# Scale up App Engine instances
gcloud app deploy --version=scaled --min-instances=3 --max-instances=10

# Upgrade Cloud SQL machine type
gcloud sql instances patch robo --tier=db-n1-standard-2
```

**Prevention:**
- Set up uptime monitoring (Cloud Monitoring)
- Configure auto-scaling
- Implement rate limiting
- Set up DDoS protection
- Regular load testing

---

### 5. Compromised Credentials / API Keys

**Indicators:**
- Credentials found in public repository
- Unusual API usage patterns
- Unexpected charges
- External security researcher notification

**Response Steps:**
1. **Immediate:** Rotate all compromised credentials
   ```bash
   # Rotate database password
   gcloud sql users set-password root --instance=robo --password=[NEW_PASSWORD]
   
   # Generate new JWT secret
   python3 -c "import secrets; print(secrets.token_urlsafe(32))"
   
   # Update app.yaml
   # Redeploy
   gcloud app deploy
   ```

2. **Audit:** Check for unauthorized usage
   ```bash
   # Review Cloud Audit Logs
   gcloud logging read "protoPayload.serviceName='sqladmin.googleapis.com'" \
     --limit 100 --format json
   ```

3. **Remediate:** Remove credentials from repository
   ```bash
   # If committed to git, use BFG Repo-Cleaner
   # Or rewrite history with git filter-repo
   
   # Ensure app.yaml is in .gitignore
   echo "app.yaml" >> .gitignore
   ```

4. **Monitor:** Watch for continued unauthorized access

**Prevention:**
- Never commit secrets to version control
- Use environment variables
- Implement secret management (Google Secret Manager)
- Regular credential rotation
- Use service accounts with minimal permissions

---

### 6. Malicious Code Injection

**Indicators:**
- Unexpected code in repository
- Unauthorized deployments
- Suspicious dependency updates
- Strange application behavior

**Response Steps:**
1. **Immediate:** Stop all deployments
   ```bash
   # List recent versions
   gcloud app versions list --sort-by=~version.createTime
   
   # Stop suspicious version
   gcloud app versions stop [SUSPICIOUS_VERSION]
   ```

2. **Investigation:** Code review
   ```bash
   # Check git history
   git log --all --full-history --oneline
   
   # Review recent commits
   git log --since="1 week ago" --all --pretty=format:"%h %an %ad %s"
   
   # Compare with known good version
   git diff [GOOD_COMMIT] [SUSPECT_COMMIT]
   ```

3. **Containment:** Rollback to known good version
   ```bash
   gcloud app services set-traffic default --splits [KNOWN_GOOD_VERSION]=1.0
   ```

4. **Eradication:** Remove malicious code, audit dependencies
   ```bash
   # Check for suspicious packages
   pip list
   
   # Verify requirements.txt
   cat requirements.txt
   
   # Use pip-audit to check for known vulnerabilities
   pip install pip-audit
   pip-audit
   ```

**Prevention:**
- Code review for all changes
- Branch protection rules
- Dependency scanning
- Signed commits
- Access control on repository

---

## Communication Protocols

### Internal Communication

**Incident Slack Channel:** `#incident-response`
**Escalation Path:**
1. On-call developer
2. Technical Lead
3. Project Manager
4. CTO / Security Officer

**Status Updates:**
- **P0/P1:** Every 30 minutes
- **P2:** Every 2 hours
- **P3:** Daily

### External Communication

#### User Notification Template

**Subject:** Important Security Update - Robopety

**For Security Incidents:**
```
Dear Robopety User,

We are writing to inform you of a security incident that may have affected your account.

WHAT HAPPENED:
[Brief description of incident]

WHAT INFORMATION WAS INVOLVED:
[Specific data types affected]

WHAT WE ARE DOING:
- [Action 1]
- [Action 2]
- [Action 3]

WHAT YOU SHOULD DO:
1. Reset your password immediately at [LINK]
2. Review your account activity for any suspicious pet adoptions
3. Monitor your email for any unusual activity

We take security very seriously and apologize for any inconvenience.

For questions, contact: support@robopety.example.com

Sincerely,
The Robopety Team
```

**For Service Outages:**
```
Status Update: Robopety Service Disruption

Current Status: [Investigating / Identified / Monitoring / Resolved]

We are aware of an issue affecting access to Robopety. Our team is actively working to resolve this.

Impact: [Description]
Started: [Time]
ETA: [Expected resolution time]

Updates will be posted every 30 minutes at: [STATUS_PAGE_URL]

Thank you for your patience.
```

### Status Page Updates

**During Incident:**
- Update every 30 minutes (P0/P1)
- Be transparent but avoid technical jargon
- Provide ETA when available
- Include workarounds if available

**After Resolution:**
- Post final resolution notice
- Apologize for disruption
- Briefly explain root cause (if appropriate)
- Outline steps taken to prevent recurrence

---

## Recovery Procedures

### Database Recovery

**Scenario 1: Data Corruption**
```bash
# List available backups
gcloud sql backups list --instance=robo

# Restore from most recent backup
gcloud sql backups restore [BACKUP_ID] --backup-instance=robo

# Verify restoration
gcloud sql connect robo --user=root
```
```sql
SELECT COUNT(*) as user_count FROM users;
SELECT COUNT(*) as robot_count FROM robots;
SELECT COUNT(*) as transaction_count FROM user_robots;
```

**Scenario 2: Accidental Data Deletion**
```sql
-- If recent (within transaction log retention)
-- Restore to point-in-time
gcloud sql backups create --instance=robo --description="Before PITR restore"
gcloud sql instances restore-backup robo --backup-id=[BACKUP_ID]
```

### Application Recovery

**Rollback to Previous Version:**
```bash
# List versions
gcloud app versions list --service=default

# Migrate traffic to stable version
gcloud app services set-traffic default --splits [STABLE_VERSION]=1.0

# Delete problematic version (optional)
gcloud app versions delete [BAD_VERSION]
```

**Deploy Emergency Fix:**
```bash
# Make fixes locally
# Test thoroughly
python3 main.py  # Test locally first

# Deploy with new version
gcloud app deploy --version=hotfix-$(date +%Y%m%d-%H%M) --no-promote

# Test the hotfix version
curl https://hotfix-YYYYMMDD-HHMM-dot-[PROJECT_ID].appspot.com/

# Promote if successful
gcloud app services set-traffic default --splits hotfix-YYYYMMDD-HHMM=1.0
```

### Infrastructure Recovery

**Recreate Cloud SQL Instance (Disaster Recovery):**
```bash
# Create new instance
gcloud sql instances create robo-recovery \
  --database-version=MYSQL_8_0 \
  --tier=db-f1-micro \
  --region=us-central1

# Restore from backup
gcloud sql backups restore [BACKUP_ID] --backup-instance=robo --restore-instance=robo-recovery

# Update connection name in app.yaml
# Redeploy application
gcloud app deploy
```

---

## Post-Incident Activities

### 1. Conduct Post-Mortem (Within 48 hours)

**Attendees:**
- All incident responders
- Engineering team
- Product/Project managers
- Security team

**Format:**
- Blameless culture
- Focus on systems and processes
- Document action items with owners

### 2. Update Security Controls

**Checklist:**
- [ ] Patch vulnerabilities
- [ ] Update firewall rules
- [ ] Rotate credentials
- [ ] Update access controls
- [ ] Review and update monitoring alerts
- [ ] Update incident response procedures

### 3. User Follow-up

- Send final incident report to affected users
- Provide credit/compensation if appropriate
- Offer additional security resources

### 4. Compliance & Legal

- File required breach notifications (GDPR, CCPA, etc.)
- Update compliance documentation
- Review insurance claims if applicable

### 5. Training & Documentation

- Update runbooks based on lessons learned
- Conduct team training on new procedures
- Share knowledge across organization
- Update security awareness training

### 6. Long-term Improvements

**Security Hardening Roadmap:**
1. **Week 1-2:**
   - Fix all SQL injection vulnerabilities
   - Implement rate limiting
   - Add authentication to all protected routes
   - Enable HTTPS enforcement

2. **Week 3-4:**
   - Implement comprehensive logging
   - Set up automated security scanning
   - Add input validation framework
   - Implement CAPTCHA on login

3. **Month 2:**
   - Migrate to ORM (SQLAlchemy)
   - Implement database connection pooling
   - Add security headers (CSP, HSTS, etc.)
   - Set up automated backups

4. **Month 3:**
   - Penetration testing
   - Security audit
   - Implement MFA
   - Set up intrusion detection

---

## Emergency Contacts & Resources

### Internal Contacts

| Role | Name | Phone | Email | Backup |
|------|------|-------|-------|--------|
| Incident Commander | [Name] | [Phone] | [Email] | [Backup] |
| Technical Lead | [Name] | [Phone] | [Email] | [Backup] |
| Security Lead | [Name] | [Phone] | [Email] | [Backup] |
| Communications Lead | [Name] | [Phone] | [Email] | [Backup] |

### External Contacts

| Service | Contact | Purpose |
|---------|---------|---------|
| Google Cloud Support | https://console.cloud.google.com/support | Infrastructure issues |
| Security Vendor | [Contact] | Incident response support |
| Legal Counsel | [Contact] | Breach notification guidance |
| PR Firm | [Contact] | Media response |

### Critical Resources

**GCP Console:** https://console.cloud.google.com/

**Key Commands Quick Reference:**
```bash
# View application
gcloud app browse

# Tail logs
gcloud app logs tail -s default

# List versions
gcloud app versions list

# Rollback
gcloud app services set-traffic default --splits [VERSION]=1.0

# Database backup
gcloud sql backups create --instance=robo --description="Emergency backup"

# Check service status
gcloud app services list
gcloud sql instances list
```

**Documentation:**
- Deployment Guide: `DEPLOYMENT_GUIDE.md`
- Architecture Docs: `README.md`
- Security Policies: [Link]

**Tools:**
- Logging: Google Cloud Logging
- Monitoring: Google Cloud Monitoring
- Version Control: GitHub
- Communication: Slack/Email

---

## Testing & Drills

### Incident Response Drill Schedule

**Quarterly Exercises:**
1. **Q1:** SQL injection simulation
2. **Q2:** Service outage response
3. **Q3:** Data breach scenario
4. **Q4:** Credential compromise drill

### Tabletop Exercise Template

**Scenario:** [Description of incident]

**Objectives:**
1. Test detection capabilities
2. Validate response procedures
3. Identify gaps in documentation
4. Practice team coordination

**Exercise Flow:**
1. Introduce scenario (10 min)
2. Team response (30 min)
3. Debrief and lessons learned (20 min)
4. Document action items (10 min)

---

## Revision History

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0 | 2025-11-01 | [Author] | Initial creation |

---

## Appendix A: Security Vulnerabilities in Current Codebase

### Critical Issues (Fix Immediately)

1. **SQL Injection in database.py**
   - **Lines:** 62, 84, 136, 151, 169, 195
   - **Risk:** Remote code execution, data breach
   - **Fix:** Use parameterized queries

2. **No Route Authentication**
   - **Line:** main.py:52
   - **Risk:** Unauthorized access to user pages
   - **Fix:** Add JWT verification decorator

### High Priority

3. **No Rate Limiting**
   - **Risk:** Brute force attacks, DDoS
   - **Fix:** Implement Flask-Limiter

4. **No Input Validation**
   - **Risk:** Various injection attacks
   - **Fix:** Add validation layer

### Medium Priority

5. **No HTTPS Enforcement**
   - **Risk:** Man-in-the-middle attacks
   - **Fix:** Use Flask-Talisman

6. **Weak Error Messages**
   - **Risk:** Information disclosure
   - **Fix:** Generic error messages

---

## Appendix B: Incident Response Checklist

### Initial Response (First 15 Minutes)
- [ ] Confirm incident
- [ ] Assign severity level
- [ ] Notify incident commander
- [ ] Assemble response team
- [ ] Create incident channel
- [ ] Begin documentation

### Containment (15-60 Minutes)
- [ ] Isolate affected systems
- [ ] Block malicious traffic
- [ ] Preserve evidence/logs
- [ ] Change compromised credentials
- [ ] Implement temporary fixes

### Investigation (Ongoing)
- [ ] Review logs
- [ ] Identify root cause
- [ ] Determine scope of impact
- [ ] Document timeline
- [ ] Collect forensic data

### Eradication (2-8 Hours)
- [ ] Remove malicious code/access
- [ ] Patch vulnerabilities
- [ ] Update security controls
- [ ] Verify threat removal

### Recovery (4-24 Hours)
- [ ] Restore from backups (if needed)
- [ ] Deploy fixes
- [ ] Verify system health
- [ ] Restore normal operations
- [ ] Monitor for recurrence

### Post-Incident (1-3 Days)
- [ ] Schedule post-mortem
- [ ] Document lessons learned
- [ ] Implement action items
- [ ] Update procedures
- [ ] Notify users (if required)
- [ ] File compliance reports

---

**END OF INCIDENT RESPONSE PLAN**

*This document should be reviewed and updated quarterly or after each significant incident.*



