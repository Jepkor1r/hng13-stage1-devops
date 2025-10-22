#!/usr/bin/env bash
# deploy.sh - Automates Dockerized app deployment to a remote server


set -e  # exit if any command fails
set -u  # treat unset variable as error
set -o pipefail # return the exit code of the first failed command in the pipeline
IFS=$'\n\t' # Internal Field Separator (newline + tab only)

LOG_FILE="deploy_$(date +%Y%m%d_%H%M%S).log"
touch "$LOG_FILE"
exec > >(tee -a "$LOG_FILE") 2>&1

# Trap unexpected errors
trap 'echo "Error occurred on line $LINENO. Check $LOG_FILE for details."; exit 1' ERR

echo "Starting Deployment Process..."

# Collect user input
echo "Collecting deployment parameters..."
read -p "Enter Git repository URL: " GIT_URL
read -s -p "Enter Personal Access Token (PAT): " PAT
read -p "Enter branch name [default: main]: " BRANCH
BRANCH=${BRANCH:-main}
read -p "Enter SSH username: " SSH_USER
read -p "Enter Server IP address: " SERVER_IP
read -p "Enter SSH key path: " SSH_KEY
read -p "Enter application port(Inside docker container): " APP_PORT

# Simple validation
if [[ -z "$GIT_URL" || -z "$PAT" || -z "$SSH_USER" || -z "$SERVER_IP" || -z "$SSH_KEY" || -z "$APP_PORT" ]]; then
    echo "Missing required information. Exiting..."
    exit 1
fi

echo "Parameters collected successfully."

# Clone repository
REPO_NAME=$(basename "$GIT_URL" .git)

if [[ -d "$REPO_NAME" ]]; then
    echo "Repository already exists. Pulling latest changes..."
    cd "$REPO_NAME"
    git pull origin "$BRANCH"
else
    echo "Cloning repository..."
    git clone "https://${PAT}@${GIT_URL#https://}"
    cd "$REPO_NAME"
    git checkout "$BRANCH"
fi

# Verify Dockerfile or docker-compose.yml exists
if [[ ! -f "Dockerfile" && ! -f "docker-compose.yml" ]]; then
    echo "No Dockerfile or docker-compose.yml found. Exiting."
    exit 1
fi

echo "Repository ready."
cd ..

# Test ssh connection
echo "Testing SSH connectivity to $SERVER_IP..."
if ssh -i "$SSH_KEY" -o BatchMode=yes -o ConnectTimeout=5 "$SSH_USER@$SERVER_IP" "echo SSH connection successful" &>/dev/null; then
    echo "SSH connection successful."
else
    echo "SSH connection failed. Exiting."
    exit 2
fi

# Prepare the remote environment
echo "Preparing remote server environment..."
ssh -i "$SSH_KEY" "$SSH_USER@$SERVER_IP" <<EOF
  set -e
  echo "Updating packages..."
  sudo apt update -y
  sudo apt install -y docker.io docker-compose nginx
  sudo systemctl enable docker nginx
  sudo systemctl start docker nginx
  echo "Remote environment ready."
EOF

# Transfer files
echo "Transferring project files to remote server..."
scp -i "$SSH_KEY" -r . "$SSH_USER@$SERVER_IP:/home/$SSH_USER/app"

# Deploy dockerized applicaton
echo "Deploying Dockerized application..."
ssh -i "$SSH_KEY" "$SSH_USER@$SERVER_IP" <<EOF
  set -e
  cd /home/$SSH_USER/app
  if [[ -f "docker-compose.yml" ]]; then
      echo "Using docker-compose..."
      docker-compose down || true
      docker-compose up -d
  else
      echo "Using Dockerfile..."
      docker build -t app_image .
      docker stop app_container || true
      docker rm app_container || true
      docker run -d --name app_container -p ${APP_PORT}:${APP_PORT} app_image
  fi
  echo "Application deployed successfully."
EOF

# Configure nginx as a reverse proxy
echo "Configuring Nginx reverse proxy..."
ssh -i "$SSH_KEY" "$SSH_USER@$SERVER_IP" <<EOF
  sudo bash -c 'cat > /etc/nginx/sites-available/app.conf <<NGINX
server {
    listen 80;
    server_name _;
    location / {
        proxy_pass http://127.0.0.1:${APP_PORT};
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
    }
}
NGINX'
  sudo ln -sf /etc/nginx/sites-available/app.conf /etc/nginx/sites-enabled/
  sudo nginx -t && sudo systemctl reload nginx
  echo "Nginx reverse proxy configured."
EOF

# Validate deployment
echo "Validating deployment..."
ssh -i "$SSH_KEY" "$SSH_USER@$SERVER_IP" <<EOF
  echo "Checking running containers..."
  docker ps
  echo "Testing app accessibility..."
  curl -I http://localhost:${APP_PORT} || true
EOF

echo "Deployment validation complete!"

# Idempotency and Cleanup
if [[ "${1:-}" == "--cleanup" ]]; then
    echo "Cleaning up deployment..."
    ssh -i "$SSH_KEY" "$SSH_USER@$SERVER_IP" <<EOF
      docker-compose down || true
      sudo rm -rf /home/$SSH_USER/app
      sudo rm -f /etc/nginx/sites-enabled/app.conf /etc/nginx/sites-available/app.conf
      sudo systemctl reload nginx
EOF
    echo "Cleanup complete."
    exit 0
fi

echo "Deployment completed successfully! Logs saved to $LOG_FILE"
exit 0