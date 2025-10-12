# 🚀 Robopety - Quick Start Guide
## Command Reference & Configuration

> **💡 Looking to deploy?** Run `./deploy.sh` for automated deployment!  
> This guide is a **command reference** for managing your deployed app.

---

## 📋 Your App Configuration (from app.yaml)

```
Project ID:      YOUR_PROJECT_ID
SQL Instance:    robo
SQL Password:    -6uB+6(7_bHPGmGu
Database:        ROBOPETY
Connection:      YOUR_PROJECT_ID:us-central1:robo
Bucket:          robo_images
Region:          us-central1
```

**What is this file?**  
A quick reference for common commands after deployment. Use it to:
- Look up gcloud commands quickly
- Find troubleshooting commands
- Manage your deployed resources

**For full deployment instructions:** See [DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)

---

## Option 1: Automated Deployment (Easiest) ✨

```bash
# 1. Install Google Cloud SDK
brew install --cask google-cloud-sdk

# 2. Initialize and login
gcloud init
# Follow prompts, select or create project: YOUR_PROJECT_ID

# 3. Run the deployment script
./deploy.sh

# The script will guide you through everything!
```

---

## Option 2: Manual Step-by-Step 📝

### Step 1: Setup gcloud
```bash
brew install --cask google-cloud-sdk
gcloud init
gcloud config set project YOUR_PROJECT_ID
```

### Step 2: Enable APIs
```bash
gcloud services enable sqladmin.googleapis.com storage-api.googleapis.com appengine.googleapis.com
```

### Step 3: Create Cloud SQL
```bash
gcloud sql instances create robo \
  --database-version=MYSQL_8_0 \
  --tier=db-f1-micro \
  --region=us-central1 \
  --root-password="-6uB+6(7_bHPGmGu"

# Wait 5-10 minutes for completion
```

### Step 4: Setup Database (in separate terminal)
```bash
# Terminal 1: Start proxy
curl -o cloud-sql-proxy https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.8.0/cloud-sql-proxy.darwin.amd64
chmod +x cloud-sql-proxy
./cloud-sql-proxy --port 3306 YOUR_PROJECT_ID:us-central1:robo

# Terminal 2: Run SQL files
brew install mysql-client
export PATH="/opt/homebrew/opt/mysql-client/bin:$PATH"

mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" < database.sql
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" < populate_DB.sql

# Verify
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" -e "USE ROBOPETY; SELECT COUNT(*) FROM robots;"
```

### Step 5: Create Storage Bucket
```bash
gcloud storage buckets create gs://robo_images \
  --location=us-central1 \
  --uniform-bucket-level-access

gcloud storage buckets add-iam-policy-binding gs://robo_images \
  --member=allUsers \
  --role=roles/storage.objectViewer
```

### Step 6: Upload Images
```bash
# Download Pokemon sprites
pip install requests
python download_images.py

# Upload to Cloud Storage
gcloud storage cp robot_images/*.png gs://robo_images/

# Verify (should show 50)
gcloud storage ls gs://robo_images/ | wc -l
```

### Step 7: Create App Engine
```bash
gcloud app create --region=us-central1
```

### Step 8: Deploy
```bash
gcloud app deploy
# Type 'Y' when prompted
# Wait 3-5 minutes
```

### Step 9: Open Your App
```bash
gcloud app browse
# Or visit: https://YOUR_PROJECT_ID.uc.r.appspot.com
```

---

## 🧪 Test Your Deployment

1. ✅ Sign up for a new account
2. ✅ Log in with your credentials
3. ✅ View 50 available robot pets with images
4. ✅ Select a robot pet
5. ✅ See "My RoboPet" section update
6. ✅ Return the robot pet
7. ✅ Select a different robot
8. ✅ Log out

---

## 🔧 Useful Commands

```bash
# View live logs
gcloud app logs tail -s default

# View recent errors
gcloud app logs read --level=error

# Check Cloud SQL status
gcloud sql instances describe robo

# List storage files
gcloud storage ls gs://robo_images/

# Test image URL
curl -I https://storage.cloud.google.com/robo_images/pichu.png

# Stop SQL to save money
gcloud sql instances patch robo --activation-policy=NEVER

# Restart SQL
gcloud sql instances patch robo --activation-policy=ALWAYS

# Redeploy after changes
gcloud app deploy
```

---

## 🐛 Troubleshooting

**"permission denied" errors:**
```bash
gcloud auth login
gcloud auth application-default login
```

**"Cloud SQL connection failed":**
```bash
# Check instance is running
gcloud sql instances describe robo --format="value(state)"
# Should show: RUNNABLE
```

**"Images not loading":**
```bash
# Verify bucket is public
gcloud storage buckets describe gs://robo_images
# Test direct access
curl https://storage.cloud.google.com/robo_images/pichu.png > test.png
open test.png
```

**"Database tables not found":**
```bash
# Reconnect and create tables
./cloud-sql-proxy --port 3306 YOUR_PROJECT_ID:us-central1:robo &
mysql -h 127.0.0.1 -u root -p"-6uB+6(7_bHPGmGu" < database.sql
mysql -h 127.0.0.1 -u root -p"-6uB+6(7_bHPGmGu" < populate_DB.sql
```

---

## 💰 Cost Control

**Free Tier Limits:**
- App Engine: 28 instance hours/day
- Cloud SQL: db-f1-micro (shared)
- Cloud Storage: 5GB storage

**Stop resources when not in use:**
```bash
# Stop Cloud SQL (saves most money)
gcloud sql instances patch robo --activation-policy=NEVER

# Stop a specific App Engine version
gcloud app versions stop <VERSION_ID>
```

**Delete everything (permanent):**
```bash
gcloud sql instances delete robo
gcloud storage rm -r gs://robo_images/
gcloud app versions delete <VERSION_ID>
```

---

## 📚 Full Documentation

For detailed explanations, see:
- `DEPLOYMENT_GUIDE.md` - Complete step-by-step guide
- `README.md` - Project overview

---

## ✅ Success!

Once deployed, your app will be live at:
### **https://YOUR_PROJECT_ID.uc.r.appspot.com**

Share this URL with anyone to let them adopt robot pets! 🤖✨

