# 🚀 deploy.sh — Automated Dockerized App Deployment Script

`deploy.sh` is a **production-grade Bash automation script** that sets up, deploys, and configures a Dockerized application on a **remote Linux server** — all in one go.

It handles:
- Repository cloning,
- Remote environment setup,
- Docker container deployment,
- Nginx reverse proxy configuration,
- And optional cleanup.

---

## Features

✅ Interactive prompts for user inputs  
✅ Secure SSH connection validation  
✅ Automatic installation of Docker, Docker Compose, and Nginx  
✅ Smart idempotency (safe to re-run without breaking setup)  
✅ Automatic logging (`deploy_YYYYMMDD_HHMMSS.log`)  
✅ Works with both `Dockerfile` and `docker-compose.yml`  
✅ Cleanup mode (`--cleanup`) to remove old deployments  

---

## Prerequisites

Before running the script, ensure:

1. You are on a **Linux or macOS** system with:
   - Bash 4+
   - Git
   - SSH client
   - `scp` and `curl`

2. You have access to:
   - A **remote Linux server** (Ubuntu recommended)
   - **SSH key-based authentication**
   - A **Git repository** containing your Dockerized project

---

## Required Inputs

During runtime, you’ll be prompted for:

| Prompt | Description |
|--------|--------------|
| Git repository URL | HTTPS URL of your repo |
| Personal Access Token (PAT) | For private repos (leave blank if public) |
| Branch name | Defaults to `main` if not provided |
| SSH username | User with sudo privileges on remote server |
| Server IP address | Remote server IP |
| SSH key path | Full path to your private key (e.g. `~/.ssh/id_rsa`) |
| Application port | Port used by your container (internal port) |

---

## How to Use

### 1. Make the script executable

```bash
chmod +x deploy.sh
```
### 2. Run the script interactively

```bash
./deploy.sh
```
### 3. (Optional) Cleanup deployed resources

```bash
./deploy.sh --cleanup
```

📂 Deployment Flow Summary

- Collect Parameters
Prompts for Git, SSH, and app details. Validates inputs.

- Clone Repository
Uses PAT for authentication and switches to the specified branch.

- Check Project Files
Ensures Dockerfile or docker-compose.yml exists.

- Test SSH Connection
Confirms remote server is reachable.

- Prepare Remote Environment
Updates system, installs Docker, Compose, and Nginx, and enables services.

- Deploy Application
Copies files to the remote host, builds containers, and starts the app.

- Configure Nginx
Sets up reverse proxy to the container’s port and reloads Nginx.

- Validate Deployment
Checks running containers and tests endpoint accessibility.

- Cleanup (optional)
Removes app, Docker containers, and Nginx config cleanly.

🧾 Logging

All activity is logged to a file in the current directory:

```bash
deploy_YYYYMMDD_HHMMSS.log
```