# Robopety 🤖

A secure web application for adopting robot pets, built with Flask and deployed on Google Cloud Platform.

## 🚀 Quick Deployment (Recommended)

**One command to deploy everything:**

```bash
cd csci0220_robopety
./deploy.sh
```

This automated script will:
- ✅ Install all dependencies (gcloud, MySQL, Python packages)
- ✅ Set up Google Cloud infrastructure (Cloud SQL, Storage, App Engine)
- ✅ Create database and populate 50 Pokemon robot pets
- ✅ Download and upload pet images
- ✅ Deploy your application

**Time:** 15-20 minutes | **Cost:** Free tier eligible

**Requirements:** macOS + Google Cloud account

---

## 📚 Documentation Guide

**Choose your path:**

| Document | When to Use | What's Inside |
|----------|-------------|---------------|
| **README.md** *(this file)* | Start here! | Quick deployment with `./deploy.sh`, architecture overview |
| **[deploy.sh](deploy.sh)** | Want automated setup | Run this script - installs everything & deploys automatically |
| **[DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)** | Want to learn / troubleshoot | Step-by-step manual deployment, understand what's happening |
| **[QUICKSTART.md](QUICKSTART.md)** | Need a command reference | Quick lookup for common gcloud commands & operations |

**New to this project?** → Just run `./deploy.sh` and you're done!  
**Want to understand deployment?** → Read DEPLOYMENT_GUIDE.md  
**Something broke?** → Check DEPLOYMENT_GUIDE.md troubleshooting section  
**Forgot a command?** → Look it up in QUICKSTART.md  

---

## ⚙️ Configuration Setup

**Important:** For security reasons, `app.yaml` (containing database credentials and secrets) is **not included** in this repository.

### Setup Steps:

1. **Copy the example configuration:**
   ```bash
   cp app.yaml.example app.yaml
   ```

2. **Edit `app.yaml` with your credentials:**
   ```yaml
   env_variables:
     CLOUD_SQL_USERNAME: your_username
     CLOUD_SQL_PASSWORD: your_password
     CLOUD_SQL_DATABASE_NAME: your_database_name
     CLOUD_SQL_CONNECTION_NAME: your_project:region:instance
     JWT_SECRET: "your_jwt_secret_key_here"
     BUCKET_NAME: "your_bucket_name"
   ```

3. **Where to get these values:**
   - **CLOUD_SQL_CONNECTION_NAME**: Google Cloud Console → SQL → Instance details (format: `project-id:region:instance-name`)
   - **JWT_SECRET**: Generate with `python -c "import secrets; print(secrets.token_urlsafe(32))"`
   - Other values: Set during Cloud SQL and Storage setup

4. **Download Cloud SQL Proxy** (for local development):
   ```bash
   # macOS (Intel)
   curl -o cloud-sql-proxy https://dl.google.com/cloudsql/cloud_sql_proxy.darwin.amd64
   chmod +x cloud-sql-proxy
   
   # macOS (Apple Silicon)
   curl -o cloud-sql-proxy https://dl.google.com/cloudsql/cloud_sql_proxy.darwin.arm64
   chmod +x cloud-sql-proxy
   ```

⚠️ **Never commit `app.yaml` or `cloud-sql-proxy` to version control!** (Already in `.gitignore`)

---

## 🏃 Run Locally (Development)

Clone the project

```bash
git clone https://github.com/CSCI0220/csci0220_robopety.git
cd csci0220_robopety
```

Install dependencies

```bash
pip install -r requirements.txt
```

Set environment variables (create `.env` or export)

```bash
export CLOUD_SQL_USERNAME="your_username"
export CLOUD_SQL_PASSWORD="your_password"
export CLOUD_SQL_DATABASE_NAME="ROBOPETY"
export JWT_SECRET="your_secret"
export BUCKET_NAME="your_bucket"
```

Start the server

```bash
python3 main.py
```

Visit `http://127.0.0.1:8080`


## 🏗️ Architecture

**Tech Stack:**
- **Backend:** Flask (Python 3.12)
- **Database:** MySQL (Google Cloud SQL)
- **Storage:** Google Cloud Storage
- **Hosting:** Google App Engine
- **Auth:** bcrypt + JWT tokens

**Key Features:**
- User authentication with password hashing
- JWT-based session management
- Robot pet selection/return system
- Transaction log for pet ownership
- Image serving from Cloud Storage
- Real-time availability tracking

---

## 🗄️ Database Schema

```sql
users (id, username, email, password)
robots (id, name, photo_url)
user_robots (id, user_id, robot_id, action)
```

The `user_robots` table acts as a transaction log, tracking "pick" and "return" actions.

---

## 🛠️ Manual Deployment (Optional)

Prefer to deploy manually? See **[DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)** for complete instructions.

**Quick overview of manual steps:**
```bash
# Install gcloud CLI
brew install --cask google-cloud-sdk

# Authenticate and set project
gcloud init
gcloud config set project YOUR_PROJECT_ID

# Enable APIs
gcloud services enable sqladmin.googleapis.com storage-api.googleapis.com appengine.googleapis.com

# Create resources (see guides for details)
gcloud sql instances create robo ...
gcloud storage buckets create gs://robo_images ...
gcloud app create --region=us-central1

# Deploy
gcloud app deploy
```

---

## 📊 Post-Deployment

**View your live app:**
```bash
gcloud app browse
```

**Monitor logs:**
```bash
gcloud app logs tail -s default
```

**Manage costs:**
```bash
# Stop Cloud SQL when not in use
gcloud sql instances patch robo --activation-policy=NEVER

# Restart when needed
gcloud sql instances patch robo --activation-policy=ALWAYS
```

---

## 🤝 Contributing

This is a CS course project for secure web applications on Google Cloud Platform.






