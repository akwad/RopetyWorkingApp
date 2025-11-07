# 🚀 Robopety Deployment Guide (Windows)
## Complete Manual Deployment Instructions for Windows

> **💡 New to this project?** This guide provides **step-by-step instructions for Windows users**.

---

## 📖 About This Guide

This document provides **step-by-step manual deployment instructions** for **Windows 10/11** using PowerShell.

**Use this guide if you:**
- Are deploying from a Windows PC
- Want to learn how Google Cloud deployment works
- Prefer manual control over each step
- Need to troubleshoot deployment issues

---

## 📋 Prerequisites

- Windows 10 or 11
- PowerShell (built-in)
- Google Cloud account
- Billing enabled on your Google Cloud project
- Internet connection

---

## Step 1: Install Google Cloud SDK

### Option A: Using Chocolatey (Recommended)

```powershell
# Check if Chocolatey is installed
choco --version

# If not installed, install Chocolatey first:
Set-ExecutionPolicy Bypass -Scope Process -Force; [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072; iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))

# Install Google Cloud SDK
choco install gcloudsdk -y

# Refresh environment variables
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")

# Enable PowerShell scripts
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force

# Verify installation
gcloud --version
```

### Option B: Manual Installation

1. Download installer: https://dl.google.com/dl/cloudsdk/channels/rapid/GoogleCloudSDKInstaller.exe
2. Run the installer
3. Check "Start Cloud SDK Shell" when prompted
4. Restart PowerShell
5. Run: `gcloud --version`

---

## Step 2: Initialize Google Cloud & Set Project

```powershell
# Authenticate with Google Cloud (opens browser)
gcloud auth login

# Set up Application Default Credentials (also opens browser)
gcloud auth application-default login

# Set your project ID (from your app.yaml)
gcloud config set project csci0220group2-475616

# Verify your project
gcloud config get-value project

# Set default region
gcloud config set compute/region us-central1
```

---

## Step 3: Enable Required Google Cloud APIs

```powershell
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

```powershell
# Create MySQL instance named "robo"
# Root password: -6uB+6(7_bHPGmGu (from your app.yaml)
gcloud sql instances create robo `
  --database-version=MYSQL_8_0 `
  --tier=db-f1-micro `
  --region=us-central1 `
  --root-password="-6uB+6(7_bHPGmGu"

# ⏳ This takes 5-10 minutes. Wait for completion.

# Verify instance was created
gcloud sql instances list

# Confirm connection name
gcloud sql instances describe robo --format="value(connectionName)"
# Should output: csci0220group2-475616:us-central1:robo
```

---

## Step 5: Set Up Database Tables

### Download and Start Cloud SQL Proxy

```powershell
# Navigate to your project directory
cd "C:\Users\Security-LAB\Documents\Projects\CSCi0220\Response-Team"

# Download Cloud SQL Proxy for Windows (64-bit)
Invoke-WebRequest -Uri "https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.8.0/cloud-sql-proxy.x64.exe" -OutFile "cloud-sql-proxy.exe"

# Start the proxy (keep this window open)
.\cloud-sql-proxy.exe --port 3306 csci0220group2-475616:us-central1:robo

# You should see:
# [csci0220group2-475616:us-central1:robo] Listening on 127.0.0.1:3306
# The proxy has started successfully and is ready for new connections!
```

### Install MySQL Client

**Option A: Using Chocolatey**
```powershell
# Open a NEW PowerShell window (keep proxy running in the other)
choco install mysql -y

# Refresh PATH
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")
```

**Option B: Download MySQL Installer**
1. Download from: https://dev.mysql.com/downloads/installer/
2. Install MySQL Workbench or MySQL Command Line Client
3. Add to PATH: `C:\Program Files\MySQL\MySQL Server 8.0\bin`

### Connect to Database and Create Tables

```powershell
# Connect to Cloud SQL (password: -6uB+6(7_bHPGmGu)
mysql -h 127.0.0.1 -P 3306 -u root -p
```

**In the MySQL prompt, run these commands:**

```sql
-- Create the database
CREATE DATABASE IF NOT EXISTS robopety;

-- Switch to the database
USE robopety;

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

-- Create user_robots table (includes 'action' column)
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

### Alternative: Use SQL Files

```powershell
# Make sure cloud-sql-proxy is running in another window
cd "C:\Users\Security-LAB\Documents\Projects\CSCi0220\Response-Team"

# Run database schema
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" < database.sql

# Populate with robot data
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" < populate_DB.sql

# Verify data (should show 50 robots)
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" -e "USE robopety; SELECT COUNT(*) FROM robots;"
```

---

## Step 6: Create Cloud Storage Bucket & Upload Images

```powershell
# Create bucket named "roborobo_3_images" (from your app.yaml)
gcloud storage buckets create gs://roborobo_3_images `
  --location=us-central1 `
  --uniform-bucket-level-access

# Make bucket publicly readable (required for images)
gcloud storage buckets add-iam-policy-binding gs://roborobo_3_images `
  --member=allUsers `
  --role=roles/storage.objectViewer

# Verify bucket was created
gcloud storage buckets list
```

### Download Pokemon Images

```powershell
# Install Python if not already installed
choco install python -y

# Refresh PATH
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")

# Install requests library
pip install requests

# Run the image download script
python download_images.py

# This creates 'robot_images/' folder with 50 Pokemon sprites
```

### Upload Images to Cloud Storage

```powershell
# Upload all images to Cloud Storage
gcloud storage cp robot_images/*.png gs://roborobo_3_images/

# Verify uploads (should show 50 files)
gcloud storage ls gs://roborobo_3_images/

# Test one image is publicly accessible
Write-Host "Test URL: https://storage.cloud.google.com/roborobo_3_images/pichu.png"
```

---

## Step 7: Create App Engine Application

```powershell
# Create App Engine app in us-central1 region
gcloud app create --region=us-central1

# If you get "already exists" error, that's fine - skip this step
```

---

## Step 8: Verify app.yaml Configuration

```powershell
# Display your app.yaml
Get-Content app.yaml

# Make sure it has these settings:
# CLOUD_SQL_USERNAME: root
# CLOUD_SQL_PASSWORD: -6uB+6(7_bHPGmGu
# CLOUD_SQL_DATABASE_NAME: robopety
# CLOUD_SQL_CONNECTION_NAME: csci0220group2-475616:us-central1:robo
# JWT_SECRET: ccafe9d9706afe5259f63ad6f916ef15976345d1d82d3fa57e260946ed83fdb8
# BUCKET_NAME: roborobo_3_images
```

---

## Step 9: Deploy to App Engine

```powershell
# Navigate to project directory
cd "C:\Users\Security-LAB\Documents\Projects\CSCi0220\Response-Team"

# Deploy the application
gcloud app deploy --quiet

# ⏳ Wait 3-5 minutes for deployment
# You'll see: "Deployed service [default] to [https://csci0220group2-475616.uc.r.appspot.com]"
```

---

## Step 10: View Your Application

```powershell
# Open the deployed app in your browser
gcloud app browse

# Or manually visit:
Start-Process "https://csci0220group2-475616.uc.r.appspot.com"
```

---

## 🔍 Verify Deployment

**Test the following:**

1. ✅ **Homepage** → Should redirect to `/login`
2. ✅ **Sign Up** → Create a new account at `/signup`
3. ✅ **Login** → Log in with your account
4. ✅ **User Dashboard** → Should see available robot pets
5. ✅ **Select Robot** → Click "Select" on any robot
6. ✅ **My RoboPet** → Should show your selected robot with image
7. ✅ **Return Robot** → Click "Return" to return it
8. ✅ **Logout** → Should redirect to login page

---

## 📊 Monitor & Debug

```powershell
# View live application logs
gcloud app logs tail -s default

# View recent logs
gcloud app logs read --limit=50

# Check Cloud SQL connections
gcloud sql operations list --instance=robo

# View App Engine versions
gcloud app versions list

# Check Cloud Storage bucket contents
gcloud storage ls gs://roborobo_3_images/
```

---

## 🛠️ Troubleshooting

### Issue: "gcloud not recognized"

```powershell
# Reload PATH
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path","User")

# Or restart PowerShell
```

### Issue: "Cannot execute binary file" (Cloud SQL Proxy)

```powershell
# Download correct Windows version
Remove-Item cloud-sql-proxy.exe -ErrorAction SilentlyContinue
Invoke-WebRequest -Uri "https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.8.0/cloud-sql-proxy.x64.exe" -OutFile "cloud-sql-proxy.exe"

# Run it
.\cloud-sql-proxy.exe csci0220group2-475616:us-central1:robo
```

### Issue: "Database connection failed"

```powershell
# Verify Cloud SQL instance is running
gcloud sql instances describe robo --format="value(state)"
# Should output: RUNNABLE

# Make sure Cloud SQL Proxy is running
# Check if port 3306 is listening
netstat -an | Select-String "3306"

# Test database connection
mysql -h 127.0.0.1 -P 3306 -u root -p"-6uB+6(7_bHPGmGu" -e "SHOW DATABASES;"
```

### Issue: "Images not loading"

```powershell
# Check bucket exists
gcloud storage buckets describe gs://roborobo_3_images

# Verify images exist
gcloud storage ls gs://roborobo_3_images/ | Select-Object -First 10

# Test direct URL in browser
Start-Process "https://storage.cloud.google.com/roborobo_3_images/pichu.png"

# Make sure bucket is public
gcloud storage buckets add-iam-policy-binding gs://roborobo_3_images `
  --member=allUsers `
  --role=roles/storage.objectViewer
```

### Issue: "PowerShell scripts disabled"

```powershell
# Enable script execution
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
```

### Issue: "YAML syntax error"

```powershell
# Make sure there's a space after each colon in app.yaml
# Correct:   KEY: value
# Incorrect: KEY:value

# Use this to check for syntax errors:
python -c "import yaml; yaml.safe_load(open('app.yaml'))"
```

---

## 💰 Cost Management

These resources are within Google Cloud Free Tier limits for testing:

- **App Engine**: 28 instance hours/day free
- **Cloud SQL**: db-f1-micro instance (shared-core)
- **Cloud Storage**: 5GB free

**To avoid charges after testing:**

```powershell
# Stop Cloud SQL instance (can restart later)
gcloud sql instances patch robo --activation-policy=NEVER

# Restart SQL instance when needed
gcloud sql instances patch robo --activation-policy=ALWAYS

# Delete everything (permanent)
gcloud app versions delete <VERSION>
gcloud sql instances delete robo --quiet
gcloud storage rm -r gs://roborobo_3_images/
```

---

## ✅ Quick Reference

**Your Configuration:**
- Project ID: `csci0220group2-475616`
- Cloud SQL Instance: `robo`
- Connection Name: `csci0220group2-475616:us-central1:robo`
- Database Name: `robopety`
- Database User: `root`
- Database Password: `-6uB+6(7_bHPGmGu`
- Storage Bucket: `roborobo_3_images`
- Region: `us-central1`
- JWT Secret: `ccafe9d9706afe5259f63ad6f916ef15976345d1d82d3fa57e260946ed83fdb8`

**Key Commands:**

```powershell
# Deploy app
gcloud app deploy --quiet

# View logs
gcloud app logs tail -s default

# Open in browser
gcloud app browse

# Start Cloud SQL Proxy (for local database access)
.\cloud-sql-proxy.exe csci0220group2-475616:us-central1:robo

# Connect to database
mysql -h 127.0.0.1 -P 3306 -u root -p

# Stop SQL instance (save money)
gcloud sql instances patch robo --activation-policy=NEVER

# Restart SQL instance
gcloud sql instances patch robo --activation-policy=ALWAYS
```

---

## 🎯 Common Windows-Specific Tips

### Using PowerShell Effectively

```powershell
# Run PowerShell as Administrator (for some installations)
# Right-click PowerShell → "Run as Administrator"

# Navigate to project directory quickly
Set-Location "C:\Users\Security-LAB\Documents\Projects\CSCi0220\Response-Team"

# Or create an alias
New-Alias -Name cdr -Value "Set-Location C:\Users\Security-LAB\Documents\Projects\CSCi0220\Response-Team"

# Check if a command exists
Get-Command gcloud -ErrorAction SilentlyContinue

# View file contents with syntax highlighting
code app.yaml  # Opens in VS Code
# Or
notepad app.yaml  # Opens in Notepad
```

### Managing Background Processes

```powershell
# Start Cloud SQL Proxy in background
Start-Process powershell -ArgumentList "-Command", ".\cloud-sql-proxy.exe csci0220group2-475616:us-central1:robo" -WindowStyle Minimized

# View running processes
Get-Process | Where-Object {$_.ProcessName -like "*cloud-sql-proxy*"}

# Stop Cloud SQL Proxy
Get-Process | Where-Object {$_.ProcessName -like "*cloud-sql-proxy*"} | Stop-Process
```

---

## 🎉 Success!

Once deployed, your app will be live at:
**https://csci0220group2-475616.uc.r.appspot.com**

You now have a fully functional robot pet adoption platform running on Google Cloud! 🤖

### Next Steps:
1. Test all features thoroughly
2. Share the URL with others
3. Monitor logs for any errors
4. Remember to stop Cloud SQL when not in use to save costs

**Happy deploying! 🚀**


