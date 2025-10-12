# 🚀 Robopety Deployment Guide
## Complete Manual Deployment Instructions

> **💡 New to this project?** For automated deployment, just run `./deploy.sh` instead!  
> This guide is for those who want to **understand the deployment process** or **troubleshoot issues**.

---

## 📖 About This Guide

This document provides **step-by-step manual deployment instructions** using the credentials from your `app.yaml` file.

**Use this guide if you:**
- Want to learn how Google Cloud deployment works
- Prefer manual control over each step
- Need to troubleshoot deployment issues
- Are setting up in a custom environment

**For quick automated deployment:** See [README.md](README.md) and run `./deploy.sh`

---

## 📋 Prerequisites

- Google Cloud account
- Billing enabled on your Google Cloud project
- Terminal access (you're on macOS)

---

## Step 1: Install Google Cloud SDK

```bash
# Install using Homebrew (recommended for macOS)
brew install --cask google-cloud-sdk

# Or download installer from:
# https://cloud.google.com/sdk/docs/install

# Verify installation
gcloud --version
```

---

## Step 2: Initialize Google Cloud & Set Project

```bash
# Initialize gcloud (this will open browser for authentication)
gcloud init

# When prompted, select or create your project
# (This is the project ID from your app.yaml connection name)

# OR manually set the project
gcloud config set project YOUR_PROJECT_ID

# Verify your project
gcloud config get-value project

# Set default region
gcloud config set compute/region us-central1
```

---

## Step 3: Enable Required Google Cloud APIs

```bash
# Enable all necessary APIs
gcloud services enable sqladmin.googleapis.com
gcloud services enable storage-api.googleapis.com
gcloud services enable appengine.googleapis.com
gcloud services enable sql-component.googleapis.com

# This may take a minute or two
# You'll see: "Operation finished successfully" for each
```

---

## Step 4: Create Cloud SQL Instance

```bash
# Create MySQL instance named "robo" (matches your connection name)
# Root password: -6uB+6(7_bHPGmGu (from app.yaml)
gcloud sql instances create robo \
  --database-version=MYSQL_8_0 \
  --tier=db-f1-micro \
  --region=us-central1 \
  --root-password="-6uB+6(7_bHPGmGu"

# ⏳ This takes 5-10 minutes. Wait for completion.

# Verify instance was created
gcloud sql instances list

# Confirm connection name matches app.yaml
gcloud sql instances describe robo --format="value(connectionName)"
# Should output: YOUR_PROJECT_ID:us-central1:robo
```

---

## Step 5: Set Up Database Tables

### Option A: Using Cloud SQL Proxy (Recommended)

```bash
# Download Cloud SQL Proxy for macOS
curl -o cloud-sql-proxy https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.8.0/cloud-sql-proxy.darwin.amd64
chmod +x cloud-sql-proxy

# Start the proxy (keep this running in a separate terminal)
./cloud-sql-proxy --port 3306 YOUR_PROJECT_ID:us-central1:robo

# In a NEW terminal window, install MySQL client
brew install mysql-client

# Add MySQL client to your PATH (add to ~/.zshrc for permanent)
echo 'export PATH="/opt/homebrew/opt/mysql-client/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc

# Connect to Cloud SQL using the password from app.yaml
mysql -h 127.0.0.1 -P 3306 -u root -p
# When prompted, enter password: -6uB+6(7_bHPGmGu
```

**In the MySQL prompt, run these commands:**

```sql
-- Create the database
CREATE DATABASE IF NOT EXISTS ROBOPETY;

-- Switch to the database
USE ROBOPETY;

-- Create users table
CREATE TABLE IF NOT EXISTS users (
    id INT NOT NULL AUTO_INCREMENT,
    username VARCHAR(255) NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(255) NOT NULL,
    PRIMARY KEY (id)
);

-- Create robots table
CREATE TABLE IF NOT EXISTS robots (
    id INT NOT NULL AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    photo_url VARCHAR(255) NOT NULL,
    PRIMARY KEY (id)
);

-- Create user_robots table (note: includes 'action' column)
CREATE TABLE IF NOT EXISTS user_robots (
    id INT NOT NULL AUTO_INCREMENT,
    user_id INT NOT NULL,
    robot_id INT NOT NULL,
    action VARCHAR(50) NOT NULL,
    PRIMARY KEY (id),
    FOREIGN KEY (user_id) REFERENCES users(id),
    FOREIGN KEY (robot_id) REFERENCES robots(id)
);

-- Verify tables were created
SHOW TABLES;

-- Exit MySQL
EXIT;
```

### Option B: Using SQL Files Directly

```bash
# Make sure cloud-sql-proxy is running in another terminal
# Then run from your project directory:

cd /Users/oigbe/Documents/cscI0220/Robopety

# First, fix the database.sql to include 'action' column
# (I'll create a fixed version in the next step)

# Then run:
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" < database.sql
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" < populate_DB.sql

# Verify data
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" -e "USE ROBOPETY; SELECT COUNT(*) FROM robots;"
# Should show: 50
```

---

## Step 6: Create Cloud Storage Bucket & Upload Images

```bash
# Create bucket named "robo_images" (matches app.yaml BUCKET_NAME)
gcloud storage buckets create gs://robo_images \
  --location=us-central1 \
  --uniform-bucket-level-access

# Make bucket publicly readable (required for images)
gcloud storage buckets add-iam-policy-binding gs://robo_images \
  --member=allUsers \
  --role=roles/storage.objectViewer

# Verify bucket was created
gcloud storage buckets list
```

### Download Pokemon Images

```bash
# Install requests library if not already installed
pip install requests

# Run the image download script
python download_images.py

# This creates 'robot_images/' folder with 50 Pokemon sprites

# Upload all images to Cloud Storage
gcloud storage cp robot_images/*.png gs://robo_images/

# Verify uploads (should show 50 files)
gcloud storage ls gs://robo_images/ | wc -l

# Test one image is publicly accessible
echo "Test URL: https://storage.cloud.google.com/robo_images/pichu.png"
```

---

## Step 7: Create App Engine Application

```bash
# Create App Engine app in us-central1 region
gcloud app create --region=us-central1

# If you get "already exists" error, that's fine - skip this step
```

---

## Step 8: Deploy to App Engine

```bash
# Navigate to project directory
cd /Users/oigbe/Documents/cscI0220/Robopety

# Review your app.yaml one more time
cat app.yaml

# Deploy the application
gcloud app deploy

# You'll be prompted:
# - "Do you want to continue (Y/n)?" → Press Y
# - This will take 3-5 minutes

# ⏳ Wait for: "Deployed service [default] to [https://YOUR_PROJECT_ID.uc.r.appspot.com]"
```

---

## Step 9: View Your Application

```bash
# Open the deployed app in your browser
gcloud app browse

# Or manually visit:
# https://YOUR_PROJECT_ID.uc.r.appspot.com
```

---

## 🔍 Verify Deployment

**Test the following:**

1. **Homepage** → Should redirect to `/login`
2. **Sign Up** → Create a new account
3. **Login** → Log in with your account
4. **User Dashboard** → Should see 50 available robot pets
5. **Select Robot** → Click "Select" on any robot
6. **My RoboPet** → Should show your selected robot with image
7. **Return Robot** → Click "Return" to return it
8. **Logout** → Should redirect to login page

---

## 📊 Monitor & Debug

```bash
# View application logs
gcloud app logs tail -s default

# View recent logs
gcloud app logs read

# Check Cloud SQL connections
gcloud sql operations list --instance=robo

# View App Engine versions
gcloud app versions list

# Check Cloud Storage bucket
gcloud storage ls gs://robo_images/
```

---

## 🛠️ Troubleshooting

### Issue: "App Engine not found"
```bash
gcloud app create --region=us-central1
```

### Issue: "Database connection failed"
```bash
# Verify Cloud SQL instance is running
gcloud sql instances describe robo --format="value(state)"
# Should output: RUNNABLE

# Test database connection
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" -e "SHOW DATABASES;"
```

### Issue: "Images not loading"
```bash
# Check bucket exists and is public
gcloud storage buckets describe gs://robo_images

# Verify images exist
gcloud storage ls gs://robo_images/ | head

# Test direct URL
curl -I https://storage.cloud.google.com/robo_images/pichu.png
```

### Issue: "JWT token errors"
- The JWT_SECRET in app.yaml is already configured
- Check browser console for token-related errors
- Clear sessionStorage: Open browser DevTools → Application → Session Storage → Clear

---

## 💰 Cost Management

These resources are within Google Cloud Free Tier limits for testing:

- **App Engine**: 28 instance hours/day free
- **Cloud SQL**: db-f1-micro instance (shared-core)
- **Cloud Storage**: 5GB free

**To avoid charges:**
```bash
# Stop App Engine (prevents new requests)
gcloud app versions stop <VERSION>

# Stop Cloud SQL instance (can restart later)
gcloud sql instances patch robo --activation-policy=NEVER

# Delete everything (permanent)
gcloud app versions delete <VERSION>
gcloud sql instances delete robo
gcloud storage rm -r gs://robo_images/
```

---

## ✅ Quick Reference

**Your Configuration:**
- Project ID: `YOUR_PROJECT_ID`
- Cloud SQL Instance: `robo`
- Connection Name: `YOUR_PROJECT_ID:us-central1:robo`
- Database Name: `ROBOPETY`
- Database User: `root`
- Database Password: `-6uB+6(7_bHPGmGu`
- Storage Bucket: `robo_images`
- Region: `us-central1`

**Key Commands:**
```bash
# Deploy app
gcloud app deploy

# View logs
gcloud app logs tail -s default

# Open in browser
gcloud app browse

# Stop SQL instance (save money)
gcloud sql instances patch robo --activation-policy=NEVER

# Restart SQL instance
gcloud sql instances patch robo --activation-policy=ALWAYS
```

---

## 🎉 Success!

Once deployed, your app will be live at:
**https://YOUR_PROJECT_ID.uc.r.appspot.com**

You now have a fully functional robot pet adoption platform running on Google Cloud! 🤖

