#!/bin/bash

set -e

# === Configuration ===
APP_NAME="frontend-ui"
GITHUB_USER="Cohe-rent"
REPO_URL="https://github.com/$GITHUB_USER/$APP_NAME.git"
DOCKER_IMAGE="$APP_NAME:latest"
DOCKER_CONTAINER="frontend-container"
HOST_PORT=4000

# === 1. Check required tools ===
command -v gh >/dev/null || { echo "❌ GitHub CLI (gh) not found. Please install: https://cli.github.com/"; exit 1; }
command -v npm >/dev/null || { echo "❌ npm not found. Please install Node.js and npm."; exit 1; }
command -v docker >/dev/null || { echo "❌ Docker not found. Please install Docker Desktop."; exit 1; }

# === 2. Authenticate GitHub CLI ===
if ! gh auth status &>/dev/null; then
  echo "🔐 Logging in to GitHub..."
  gh auth login
fi

# === 3. Create GitHub Repository (if it doesn’t exist) ===
if ! gh repo view "$GITHUB_USER/$APP_NAME" &>/dev/null; then
  echo "📦 Creating GitHub repository '$APP_NAME'..."
  gh repo create "$GITHUB_USER/$APP_NAME" --public --confirm
else
  echo "✅ GitHub repo already exists: $REPO_URL"
fi

# === 4. Clean current directory except .git ===
echo "🧹 Cleaning current folder (except .git)..."
find . -mindepth 1 ! -regex '^./\.git\(/.*\)?' -exec rm -rf {} + || true

# === 5. Create Vite + React App in current directory ===
echo "⚙️ Creating Vite + React app in current directory..."
npm create vite@latest . -- --template react

# === 6. Initialize Git ===
if [ ! -d ".git" ]; then
  echo "🔧 Initializing Git..."
  git init
fi
git remote remove origin 2>/dev/null || true
git remote add origin "$REPO_URL"
git add .
git commit -m "Initial commit - frontend setup"
git branch -M main
git pull --rebase origin main || true
git push -u origin main

# === 7. Install dependencies & build ===
echo "📦 Installing dependencies..."
npm install

echo "⚒️ Building the app..."
npm run build

# === 8. Create Dockerfile ===
echo "🐳 Creating Dockerfile..."
cat <<EOF > Dockerfile
FROM nginx:alpine
COPY dist /usr/share/nginx/html
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
EOF

# === 9. Create .dockerignore ===
echo "📂 Creating .dockerignore..."
cat <<EOF > .dockerignore
node_modules
.dockerignore
Dockerfile
.git
.gitignore
EOF

# === 10. Build Docker Image ===
echo "🐳 Building Docker image: $DOCKER_IMAGE..."
docker build -t "$DOCKER_IMAGE" .

# === 11. Remove old container if exists ===
if docker ps -a --format '{{.Names}}' | grep -Eq "^$DOCKER_CONTAINER\$"; then
  echo "🧹 Removing old Docker container..."
  docker rm -f "$DOCKER_CONTAINER"
fi

# === 12. Run Docker Container ===
echo "🚀 Running Docker container at http://localhost:$HOST_PORT ..."
docker run -d -p "$HOST_PORT:80" --name "$DOCKER_CONTAINER" "$DOCKER_IMAGE"

# === Done ===
echo "✅ Deployment complete!"
echo "🌐 Visit your app at: http://localhost:$HOST_PORT"
echo "🔗 GitHub: $REPO_URL"
