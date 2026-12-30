# AutoOps — Zero-Downtime Release Engine

A DevSecOps deployment automation project that builds, scans, publishes, and deploys Dockerized applications using GitHub Actions, Trivy, GHCR, Docker Compose, and Nginx-based Blue/Green deployment.

## Overview

AutoOps demonstrates how to build a secure and repeatable application delivery workflow.

It automates application building, testing, security scanning, and Docker image publishing through GitHub Actions. It also includes a Blue/Green deployment mechanism that deploys a new application version to an inactive environment, verifies its health, and switches incoming traffic using Nginx.

The project uses a Spring Boot application as its demonstration workload.

## Architecture

```text
             Developer
                 |
                 v
          GitHub Repository
                 |
                 v
          GitHub Actions
                 |
          +------+------+
          |             |
       Maven Build   Unit Tests
          |             |
          +------+------+
                 |
                 v
          Trivy FS Scan
                 |
                 v
          Docker Build
                 |
                 v
         Trivy Image Scan
                 |
           Scan Passed?
                 |
                 v
          Publish to GHCR
                 |
                 v
       Versioned Docker Image
                 |
                 v
         Deployment Script
                 |
          Pull New Image
                 |
                 v
          Inactive Container
             /        \
          Blue        Green
             \        /
                 |
           Health Check
                 |
                 v
          Update Nginx
                 |
                 v
          Reload Nginx
                 |
                 v
          Traffic Switching
                 |
                 v
          Stop Old Container
```

## Key Features

- **CI Pipeline:** Automated Maven build and verification using GitHub Actions.
- **Containerization:** Multi-stage Docker build using Java 21.
- **Container Hardening:** Runs the application as a non-root user.
- **Security Scanning:** Trivy filesystem and Docker image vulnerability scanning.
- **Security Gate:** Fails the configured scan when HIGH or CRITICAL findings with available fixes are detected.
- **Image Registry:** Publishes Docker images to GitHub Container Registry (GHCR).
- **Versioned Images:** Uses Git commit SHA tags for image traceability.
- **Blue/Green Deployment:** Maintains two application environments.
- **Reverse Proxy:** Uses Nginx to route traffic to the active environment.
- **Health Checks:** Verifies the new application before switching traffic.
- **Deployment Rollback:** Restores the previous Nginx upstream when configuration validation or reload fails.

## Technology Stack

| Category | Technologies |
|---|---|
| Backend | Java 21, Spring Boot |
| Build Tool | Maven |
| Containerization | Docker, Docker Compose |
| CI/CD | GitHub Actions |
| Security | Trivy |
| Container Registry | GitHub Container Registry |
| Reverse Proxy | Nginx |
| Scripting | Bash |
| Deployment Strategy | Blue/Green |

## Project Structure

```text
autoops-deploy/
│
├── app/
│   ├── src/
│   │   └── main/
│   │       └── java/
│   │           └── com/autoops/demo/
│   ├── pom.xml
│   └── Dockerfile
│
├── nginx/
│   ├── nginx.conf
│   └── active-upstream.conf
│
├── scripts/
│   └── deploy.sh
│
├── .github/
│   └── workflows/
│       └── ci-cd.yml
│
├── docker-compose.yml
├── .gitignore
└── README.md
```

## CI Pipeline

The GitHub Actions workflow performs the following tasks:

1. Checks out the repository.
2. Sets up Java 21.
3. Builds and verifies the application using Maven.
4. Scans the project filesystem using Trivy.
5. Builds the Docker image.
6. Scans the Docker image for vulnerabilities.
7. Authenticates with GitHub Container Registry.
8. Publishes the scanned image using its Git commit SHA.

The pipeline uses the GitHub Actions `GITHUB_TOKEN` for GHCR authentication.

## Security Implementation

### Docker Security

- Multi-stage Docker build.
- Non-root application user.
- Minimal runtime environment.
- Unnecessary runtime binary removed.
- Runtime OS package updates.

### Trivy Security Scanning

Two types of scans are configured:

**Filesystem Scan**
- Dependency vulnerabilities.
- Configuration issues.
- Exposed secrets.

**Docker Image Scan**
- Operating system package vulnerabilities.
- Application dependency vulnerabilities.

The pipeline is configured to fail on HIGH and CRITICAL findings when fixes are available.

## Blue/Green Deployment

AutoOps uses two application containers:

- `app-blue`
- `app-green`

Nginx forwards incoming traffic to the currently active container.

### Deployment Process

1. Identify the inactive environment.
2. Pull the requested Docker image.
3. Start the inactive container.
4. Verify application health through `/health`.
5. Update the Nginx upstream configuration.
6. Validate the Nginx configuration.
7. Reload Nginx to switch traffic.
8. Stop the previous application after a short drain period.

This approach reduces deployment downtime by keeping the existing application available while the new version starts.

## Application Endpoints

| Endpoint | Description |
|---|---|
| `GET /health` | Application health check |
| `GET /api/info` | Application information |

## Local Setup

### Prerequisites

- Git
- Docker Desktop
- Docker Compose
- Git Bash (Windows users)

### 1. Clone the repository

```bash
git clone <YOUR_GITHUB_REPOSITORY_URL>
cd autoops-deploy
```

### 2. Start the local environment

```bash
docker compose up -d
```

### 3. Verify the application

```bash
curl http://localhost/health
```

Expected response:

```json
{
  "status": "UP"
}
```

## Deploy an Image from GHCR

The deployment script accepts an image name and image tag.

```bash
chmod +x scripts/deploy.sh
```

Example:

```bash
./scripts/deploy.sh \
ghcr.io/vishvatejsurve/zero-downtime-release-engine \
<COMMIT_SHA>
```

Replace `<COMMIT_SHA>` with an image tag published by GitHub Actions.

The script pulls the image, deploys it to the inactive environment, performs a health check, and switches Nginx traffic.

## Useful Docker Commands

```bash
# List running containers
docker compose ps

# View container logs
docker compose logs -f

# Stop the environment
docker compose down

# View local images
docker images

# Pull a published image
docker pull ghcr.io/vishvatejsurve/zero-downtime-release-engine:<TAG>
```

## Future Improvements

- Fully automated deployment from GitHub Actions to AWS EC2.
- Automatic rollback after post-deployment verification.
- Improved graceful shutdown and connection draining.
- Application monitoring and alerting.
- HTTPS configuration with a custom domain.
- Deployment notifications.

## What I Learned

- Building CI pipelines with GitHub Actions.
- Docker multi-stage builds and container hardening.
- Container image vulnerability scanning using Trivy.
- Publishing versioned Docker images to GHCR.
- Implementing Blue/Green deployment.
- Configuring Nginx as a reverse proxy.
- Automating deployments using Bash scripts.
- Understanding practical DevSecOps workflows.

---

**Project:** AutoOps — Zero-Downtime Release Engine  
**Focus:** DevOps | DevSecOps | CI/CD | Docker | Blue/Green Deployment

