#!/bin/bash
set -Eeuo pipefail

IMAGE_NAME="${1:?Usage: ./scripts/deploy.sh <image-name> <image-tag>}"
IMAGE_TAG="${2:?Usage: ./scripts/deploy.sh <image-name> <image-tag>}"

UPSTREAM_FILE="./nginx/active-upstream.conf"
NGINX_CONTAINER="autoops-nginx"

echo "Starting AutoOps deployment..."

if grep -q "app-blue:8080" "$UPSTREAM_FILE"; then
    ACTIVE="blue"
    IDLE="green"
else
    ACTIVE="green"
    IDLE="blue"
fi

echo "Active: $ACTIVE"
echo "Deploying to: $IDLE"

# Pull the new image
IMAGE_NAME="$IMAGE_NAME" IMAGE_TAG="$IMAGE_TAG" \
docker compose pull "app-$IDLE"

# Start the inactive application
IMAGE_NAME="$IMAGE_NAME" IMAGE_TAG="$IMAGE_TAG" \
docker compose up -d --no-deps "app-$IDLE"

NETWORK=$(docker inspect -f \
'{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}' \
"$NGINX_CONTAINER")

# Check application health
echo "Waiting for app-$IDLE health..."

HEALTHY=false

for i in {1..30}; do
    if docker run --rm --network "$NETWORK" \
        curlimages/curl:8.12.1 \
        -fsS "http://app-$IDLE:8080/health" >/dev/null 2>&1; then
        HEALTHY=true
        break
    fi
    sleep 2
done

if [ "$HEALTHY" != true ]; then
    echo "Health check failed. Stopping new container."
    docker compose stop "app-$IDLE"
    exit 1
fi

echo "Health check passed."

# Update Nginx upstream
write_upstream() {
    cat > "$UPSTREAM_FILE" <<EOF
upstream active_backend {
    server app-$1:8080;
}
EOF
}

write_upstream "$IDLE"

# Validate Nginx configuration
if ! docker exec "$NGINX_CONTAINER" nginx -t; then
    echo "Invalid Nginx configuration. Restoring previous upstream."
    write_upstream "$ACTIVE"
    docker compose stop "app-$IDLE"
    exit 1
fi

# Reload Nginx
if ! docker exec "$NGINX_CONTAINER" nginx -s reload; then
    echo "Nginx reload failed. Rolling back."
    write_upstream "$ACTIVE"
    docker exec "$NGINX_CONTAINER" nginx -t
    docker exec "$NGINX_CONTAINER" nginx -s reload
    docker compose stop "app-$IDLE"
    exit 1
fi

echo "Traffic successfully switched to $IDLE."

# Allow existing requests to finish
sleep 10

# Stop previous application
docker compose stop "app-$ACTIVE"

echo "Deployment successful!"
echo "Active version: $IMAGE_TAG"
echo "Serving color: $IDLE"

