#!/bin/bash
#
# Robopety Complete Deployment Script
# This script installs dependencies and automates Google Cloud deployment
#

set -e  # Exit on error

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration from app.yaml
PROJECT_ID="csci0220-472715"
SQL_INSTANCE="robo"
SQL_PASSWORD="-6uB+6(7_bHPGmGu"
BUCKET_NAME="robo_images"
REGION="us-central1"
CONNECTION_NAME="csci0220-472715:us-central1:robo"

echo -e "${GREEN}╔════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║   Robopety Deployment Script          ║${NC}"
echo -e "${GREEN}║   Complete Setup & Deployment         ║${NC}"
echo -e "${GREEN}╚════════════════════════════════════════╝${NC}"
echo ""

# Function to check if Homebrew is installed
check_homebrew() {
    echo -e "\n${BLUE}[1/9] Checking Homebrew...${NC}"
    if ! command -v brew &> /dev/null; then
        echo -e "${YELLOW}! Homebrew not found. Installing...${NC}"
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        
        # Add Homebrew to PATH for Apple Silicon Macs
        if [[ $(uname -m) == 'arm64' ]]; then
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zshrc
            eval "$(/opt/homebrew/bin/brew shellenv)"
        fi
        echo -e "${GREEN}✓ Homebrew installed${NC}"
    else
        echo -e "${GREEN}✓ Homebrew found${NC}"
    fi
}

# Function to install Google Cloud SDK
install_gcloud() {
    echo -e "\n${BLUE}[2/9] Checking Google Cloud SDK...${NC}"
    if ! command -v gcloud &> /dev/null; then
        echo -e "${YELLOW}! gcloud CLI not found. Installing...${NC}"
        brew install --cask google-cloud-sdk
        
        # Source the gcloud path
        if [ -f "/opt/homebrew/Caskroom/google-cloud-sdk/latest/google-cloud-sdk/path.zsh.inc" ]; then
            source "/opt/homebrew/Caskroom/google-cloud-sdk/latest/google-cloud-sdk/path.zsh.inc"
        elif [ -f "/usr/local/Caskroom/google-cloud-sdk/latest/google-cloud-sdk/path.zsh.inc" ]; then
            source "/usr/local/Caskroom/google-cloud-sdk/latest/google-cloud-sdk/path.zsh.inc"
        fi
        
        echo -e "${GREEN}✓ gcloud CLI installed${NC}"
    else
        echo -e "${GREEN}✓ gcloud CLI found${NC}"
    fi
}

# Function to install MySQL client
install_mysql_client() {
    echo -e "\n${BLUE}[3/9] Checking MySQL client...${NC}"
    if ! command -v mysql &> /dev/null; then
        echo -e "${YELLOW}! MySQL client not found. Installing...${NC}"
        brew install mysql-client
        
        # Add MySQL client to PATH
        MYSQL_PATH="/opt/homebrew/opt/mysql-client/bin"
        if [ ! -d "$MYSQL_PATH" ]; then
            MYSQL_PATH="/usr/local/opt/mysql-client/bin"
        fi
        
        if [ -d "$MYSQL_PATH" ]; then
            echo "export PATH=\"$MYSQL_PATH:\$PATH\"" >> ~/.zshrc
            export PATH="$MYSQL_PATH:$PATH"
        fi
        
        echo -e "${GREEN}✓ MySQL client installed${NC}"
    else
        echo -e "${GREEN}✓ MySQL client found${NC}"
    fi
}

# Function to install Python dependencies
install_python_deps() {
    echo -e "\n${BLUE}[4/9] Installing Python dependencies...${NC}"
    
    # Check if python3 exists
    if ! command -v python3 &> /dev/null; then
        echo -e "${YELLOW}! Python 3 not found. Installing...${NC}"
        brew install python@3.12
    fi
    
    # Upgrade pip
    python3 -m pip install --upgrade pip --quiet
    
    # Install requirements from requirements.txt
    if [ -f "requirements.txt" ]; then
        echo -e "${YELLOW}Installing packages from requirements.txt...${NC}"
        pip3 install -r requirements.txt --quiet
        echo -e "${GREEN}✓ Python dependencies installed${NC}"
    else
        echo -e "${RED}✗ requirements.txt not found${NC}"
        exit 1
    fi
    
    # Also install requests for image download script
    pip3 install requests --quiet
}

# Function to download Cloud SQL Proxy
install_sql_proxy() {
    echo -e "\n${BLUE}[5/9] Checking Cloud SQL Proxy...${NC}"
    
    if [ ! -f "./cloud-sql-proxy" ]; then
        echo -e "${YELLOW}! Cloud SQL Proxy not found. Downloading...${NC}"
        
        # Detect architecture
        ARCH=$(uname -m)
        if [ "$ARCH" == "arm64" ]; then
            PROXY_URL="https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.8.0/cloud-sql-proxy.darwin.arm64"
        else
            PROXY_URL="https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.8.0/cloud-sql-proxy.darwin.amd64"
        fi
        
        curl -o cloud-sql-proxy "$PROXY_URL"
        chmod +x cloud-sql-proxy
        echo -e "${GREEN}✓ Cloud SQL Proxy downloaded${NC}"
    else
        echo -e "${GREEN}✓ Cloud SQL Proxy found${NC}"
    fi
}

# Function to authenticate and set project
authenticate_gcloud() {
    echo -e "\n${BLUE}[6/14] Authenticating with Google Cloud...${NC}"
    
    # Force fresh login to avoid token issues
    echo -e "${YELLOW}Logging in to Google Cloud...${NC}"
    echo -e "${YELLOW}This will open your browser for authentication...${NC}"
    
    if gcloud auth login --quiet 2>/dev/null; then
        ACCOUNT=$(gcloud auth list --filter=status:ACTIVE --format="value(account)" | head -n 1)
        echo -e "${GREEN}✓ Authenticated as ${ACCOUNT}${NC}"
    else
        echo -e "${RED}✗ Authentication failed. Please try again.${NC}"
        exit 1
    fi
    
    # Revoke and refresh Application Default Credentials to avoid quota/token issues
    echo -e "\n${YELLOW}Setting up Application Default Credentials...${NC}"
    echo -e "${YELLOW}(Required for Cloud Storage API and image serving)${NC}"
    
    # Remove old ADC if exists to prevent token conflicts
    if [ -f "$HOME/.config/gcloud/application_default_credentials.json" ]; then
        echo -e "${YELLOW}Removing old credentials to prevent conflicts...${NC}"
        rm -f "$HOME/.config/gcloud/application_default_credentials.json"
    fi
    
    echo -e "${YELLOW}This will open your browser for API authorization...${NC}"
    if gcloud auth application-default login --quiet 2>/dev/null; then
        echo -e "${GREEN}✓ Application Default Credentials configured${NC}"
    else
        echo -e "${RED}✗ Failed to set up Application Default Credentials${NC}"
        echo -e "${YELLOW}Continuing anyway - this may cause issues with Cloud Storage${NC}"
    fi
    
    # Set quota project for ADC to match the active project (optional step)
    # Note: This prevents a warning but isn't required for deployment to work
    echo -e "\n${YELLOW}Setting quota project to avoid billing warnings...${NC}"
    # Skip this if it hangs - it's not critical
    timeout 10 gcloud auth application-default set-quota-project $PROJECT_ID --quiet 2>/dev/null || {
        echo -e "${YELLOW}! Skipped quota project setup (not critical)${NC}"
    }
    
    # Set project
    echo -e "\n${YELLOW}Setting active project to ${PROJECT_ID}...${NC}"
    
    if gcloud config set project $PROJECT_ID 2>/dev/null; then
        echo -e "${GREEN}✓ Project set to: ${PROJECT_ID}${NC}"
    else
        echo -e "${RED}✗ Failed to set project${NC}"
        echo -e "${YELLOW}Retrying with fresh auth...${NC}"
        gcloud auth login --quiet
        gcloud config set project $PROJECT_ID
    fi
    
    # Verify project is set correctly
    CURRENT_PROJECT=$(gcloud config get-value project 2>/dev/null)
    if [ "$CURRENT_PROJECT" = "$PROJECT_ID" ]; then
        echo -e "${GREEN}✓ Verified: Active project is ${PROJECT_ID}${NC}"
    else
        echo -e "${RED}✗ Project verification failed${NC}"
        echo -e "${RED}Expected: ${PROJECT_ID}, Got: ${CURRENT_PROJECT}${NC}"
        exit 1
    fi
    
    # Final verification - list active account and project
    echo -e "\n${GREEN}Authentication Summary:${NC}"
    echo -e "  Account: ${BLUE}$(gcloud config get-value account 2>/dev/null)${NC}"
    echo -e "  Project: ${BLUE}${CURRENT_PROJECT}${NC}"
}

# Function to enable APIs
enable_apis() {
    echo -e "\n${BLUE}[7/14] Enabling required Google Cloud APIs...${NC}"
    echo -e "${YELLOW}This may take a minute...${NC}"
    
    gcloud services enable sqladmin.googleapis.com --quiet
    gcloud services enable storage-api.googleapis.com --quiet
    gcloud services enable appengine.googleapis.com --quiet
    gcloud services enable sql-component.googleapis.com --quiet
    
    echo -e "${GREEN}✓ All APIs enabled${NC}"
}

# Function to create Cloud SQL instance
create_sql_instance() {
    echo -e "\n${BLUE}[8/14] Creating Cloud SQL instance '${SQL_INSTANCE}'...${NC}"
    
    # Check if instance already exists
    if gcloud sql instances describe $SQL_INSTANCE &> /dev/null; then
        echo -e "${YELLOW}! Cloud SQL instance already exists${NC}"
        return
    fi
    
    echo -e "${YELLOW}⏳ This will take 5-10 minutes (Cloud SQL is slow)...${NC}"
    gcloud sql instances create $SQL_INSTANCE \
        --database-version=MYSQL_8_0 \
        --tier=db-f1-micro \
        --region=$REGION \
        --root-password="$SQL_PASSWORD" \
        --no-backup
    
    echo -e "${GREEN}✓ Cloud SQL instance created${NC}"
}

# Function to create database and tables
setup_database() {
    echo -e "\n${BLUE}[9/14] Setting up database tables...${NC}"
    
    read -p "Have you already set up the database? (y/n) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo -e "${GREEN}✓ Skipping database setup${NC}"
        return
    fi
    
    echo -e "${YELLOW}Starting Cloud SQL Proxy in background...${NC}"
    ./cloud-sql-proxy --port 3306 $CONNECTION_NAME &
    PROXY_PID=$!
    
    # Wait for proxy to be ready
    echo -e "${YELLOW}Waiting for proxy to be ready...${NC}"
    sleep 5
    
    # Test connection
    for i in {1..30}; do
        if mysql -h 127.0.0.1 -P 3306 -u root -p"$SQL_PASSWORD" -e "SELECT 1" &> /dev/null; then
            echo -e "${GREEN}✓ Connected to Cloud SQL${NC}"
            break
        fi
        echo -n "."
        sleep 2
    done
    echo ""
    
    # Run schema file
    echo -e "${YELLOW}Creating database tables...${NC}"
    mysql -h 127.0.0.1 -P 3306 -u root -p"$SQL_PASSWORD" < database.sql
    
    # Run populate file
    echo -e "${YELLOW}Populating robot data...${NC}"
    mysql -h 127.0.0.1 -P 3306 -u root -p"$SQL_PASSWORD" < populate_DB.sql
    
    # Verify data
    ROBOT_COUNT=$(mysql -h 127.0.0.1 -P 3306 -u root -p"$SQL_PASSWORD" -N -e "USE ROBOPETY; SELECT COUNT(*) FROM robots;")
    echo -e "${GREEN}✓ Database setup complete ($ROBOT_COUNT robots loaded)${NC}"
    
    # Stop proxy
    kill $PROXY_PID 2>/dev/null || true
}

# Function to create storage bucket
create_bucket() {
    echo -e "\n${BLUE}[10/14] Creating Cloud Storage bucket...${NC}"
    
    # Check if bucket exists
    if gcloud storage buckets describe gs://$BUCKET_NAME &> /dev/null; then
        echo -e "${YELLOW}! Bucket '${BUCKET_NAME}' already exists${NC}"
        return
    fi
    
    echo -e "${YELLOW}Creating bucket '${BUCKET_NAME}'...${NC}"
    gcloud storage buckets create gs://$BUCKET_NAME \
        --location=$REGION \
        --uniform-bucket-level-access
    
    # Make bucket public
    echo -e "${YELLOW}Making bucket publicly readable...${NC}"
    gcloud storage buckets add-iam-policy-binding gs://$BUCKET_NAME \
        --member=allUsers \
        --role=roles/storage.objectViewer
    
    echo -e "${GREEN}✓ Bucket created and made public${NC}"
}

# Function to download images
download_images() {
    echo -e "\n${BLUE}[11/14] Downloading Pokemon images...${NC}"
    
    # Expected number of Pokemon images
    EXPECTED_COUNT=50
    
    if [ -d "robot_images" ]; then
        CURRENT_COUNT=$(ls robot_images/*.png 2>/dev/null | wc -l | xargs)
        if [ "$CURRENT_COUNT" -eq "$EXPECTED_COUNT" ]; then
            echo -e "${GREEN}✓ Images already downloaded ($CURRENT_COUNT/$EXPECTED_COUNT files)${NC}"
            return
        elif [ "$CURRENT_COUNT" -gt 0 ]; then
            echo -e "${YELLOW}! Found only $CURRENT_COUNT/$EXPECTED_COUNT images. Re-downloading...${NC}"
            # Don't return - continue to download missing images
        fi
    fi
    
    echo -e "${YELLOW}Downloading 50 Pokemon sprites from PokeAPI...${NC}"
    python3 download_images.py
    
    IMAGE_COUNT=$(ls robot_images/*.png 2>/dev/null | wc -l | xargs)
    if [ "$IMAGE_COUNT" -eq "$EXPECTED_COUNT" ]; then
        echo -e "${GREEN}✓ Downloaded ${IMAGE_COUNT}/${EXPECTED_COUNT} images${NC}"
    else
        echo -e "${YELLOW}⚠️  Downloaded ${IMAGE_COUNT}/${EXPECTED_COUNT} images (some may have failed)${NC}"
    fi
}

# Function to upload images
upload_images() {
    echo -e "\n${BLUE}[12/14] Uploading images to Cloud Storage...${NC}"
    
    # Expected number of Pokemon images
    EXPECTED_COUNT=50
    
    if [ ! -d "robot_images" ]; then
        echo -e "${RED}✗ robot_images folder not found${NC}"
        exit 1
    fi
    
    # Check if images already uploaded
    CLOUD_COUNT=$(gcloud storage ls gs://$BUCKET_NAME/ 2>/dev/null | grep ".png" | wc -l | xargs)
    LOCAL_COUNT=$(ls robot_images/*.png 2>/dev/null | wc -l | xargs)
    
    if [ "$CLOUD_COUNT" -eq "$EXPECTED_COUNT" ]; then
        echo -e "${GREEN}✓ Images already uploaded ($CLOUD_COUNT/$EXPECTED_COUNT files in Cloud Storage)${NC}"
        return
    elif [ "$CLOUD_COUNT" -gt 0 ] && [ "$CLOUD_COUNT" -lt "$EXPECTED_COUNT" ]; then
        echo -e "${YELLOW}! Found only $CLOUD_COUNT/$EXPECTED_COUNT images in Cloud Storage. Uploading missing files...${NC}"
    fi
    
    echo -e "${YELLOW}Uploading $LOCAL_COUNT images...${NC}"
    gcloud storage cp robot_images/*.png gs://$BUCKET_NAME/ 2>/dev/null || true
    
    # Verify upload
    FINAL_COUNT=$(gcloud storage ls gs://$BUCKET_NAME/ 2>/dev/null | grep ".png" | wc -l | xargs)
    if [ "$FINAL_COUNT" -eq "$EXPECTED_COUNT" ]; then
        echo -e "${GREEN}✓ ${FINAL_COUNT}/${EXPECTED_COUNT} images in Cloud Storage${NC}"
    else
        echo -e "${YELLOW}⚠️  ${FINAL_COUNT}/${EXPECTED_COUNT} images in Cloud Storage (some uploads may have failed)${NC}"
    fi
}

# Function to create App Engine app
create_app_engine() {
    echo -e "\n${BLUE}[13/14] Creating App Engine application...${NC}"
    
    if gcloud app describe &> /dev/null; then
        echo -e "${YELLOW}! App Engine app already exists${NC}"
        return
    fi
    
    echo -e "${YELLOW}Creating App Engine app in ${REGION}...${NC}"
    gcloud app create --region=$REGION
    echo -e "${GREEN}✓ App Engine app created${NC}"
}

# Function to deploy
deploy_app() {
    echo -e "\n${BLUE}[14/14] Deploying application to App Engine...${NC}"
    echo -e "${YELLOW}⏳ This will take 3-5 minutes...${NC}"
    echo -e "${YELLOW}Uploading code and building container...${NC}"
    
    gcloud app deploy --quiet
    
    echo -e "${GREEN}✓ Application deployed successfully!${NC}"
}

# Function to show final info
show_info() {
    echo -e "\n${GREEN}╔══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║                                                          ║${NC}"
    echo -e "${GREEN}║        🎉  Deployment Complete Successfully! 🎉          ║${NC}"
    echo -e "${GREEN}║                                                          ║${NC}"
    echo -e "${GREEN}╚══════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}Your Robopety app is now live at:${NC}"
    echo -e "${BLUE}    https://${PROJECT_ID}.uc.r.appspot.com${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
    echo -e "${YELLOW}📊 Resources Created:${NC}"
    echo -e "  ✓ Cloud SQL Instance:    ${BLUE}${SQL_INSTANCE}${NC}"
    echo -e "  ✓ Database:              ${BLUE}${CONNECTION_NAME}${NC}"
    echo -e "  ✓ Storage Bucket:        ${BLUE}gs://${BUCKET_NAME}${NC}"
    echo -e "  ✓ App Engine Service:    ${BLUE}default${NC}"
    echo ""
    echo -e "${YELLOW}🛠️  Useful Commands:${NC}"
    echo -e "  ${GREEN}View live logs:${NC}"
    echo -e "    ${BLUE}gcloud app logs tail -s default${NC}"
    echo ""
    echo -e "  ${GREEN}Open in browser:${NC}"
    echo -e "    ${BLUE}gcloud app browse${NC}"
    echo ""
    echo -e "  ${GREEN}Redeploy after changes:${NC}"
    echo -e "    ${BLUE}gcloud app deploy${NC}"
    echo ""
    echo -e "  ${GREEN}Stop Cloud SQL (save money):${NC}"
    echo -e "    ${BLUE}gcloud sql instances patch robo --activation-policy=NEVER${NC}"
    echo ""
    echo -e "  ${GREEN}Restart Cloud SQL:${NC}"
    echo -e "    ${BLUE}gcloud sql instances patch robo --activation-policy=ALWAYS${NC}"
    echo ""
    echo -e "${YELLOW}🧪 Test Your App:${NC}"
    echo -e "  1. Sign up for a new account"
    echo -e "  2. Browse and select a robot pet"
    echo -e "  3. View 'My RoboPet' section"
    echo -e "  4. Return and select different robots"
    echo ""
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${GREEN}🤖 Happy Robot Pet Adopting! 🤖${NC}"
    echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo ""
}

# Main execution
main() {
    echo -e "\n${YELLOW}═══════════════════════════════════════════════${NC}"
    echo -e "${YELLOW}This script will:${NC}"
    echo -e "  1. Install all required dependencies (gcloud, MySQL, etc.)"
    echo -e "  2. Set up Google Cloud infrastructure"
    echo -e "  3. Deploy Robopety to App Engine"
    echo -e "${YELLOW}═══════════════════════════════════════════════${NC}"
    echo ""
    echo -e "${YELLOW}Estimated time: 15-20 minutes${NC}"
    echo -e "${YELLOW}You may be prompted for:${NC}"
    echo -e "  - System password (for Homebrew installations)"
    echo -e "  - Google Cloud login (opens browser)"
    echo -e "  - Confirmation prompts${NC}"
    echo ""
    read -p "Continue? (y/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo -e "${YELLOW}Deployment cancelled${NC}"
        exit 0
    fi
    
    # Installation phase
    check_homebrew
    install_gcloud
    install_mysql_client
    install_python_deps
    install_sql_proxy
    
    # Google Cloud setup phase
    authenticate_gcloud
    enable_apis
    create_sql_instance
    setup_database
    
    # Storage and deployment phase
    create_bucket
    download_images
    upload_images
    create_app_engine
    deploy_app
    
    show_info
}

# Run main function
main "$@"

