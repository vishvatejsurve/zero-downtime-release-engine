#!/bin/bash

set -e

IMAGE_TAG="${1:?Usage: ./scripts/deploy.sh <image-tag>}"

UPSTREAM_FILE="./nginx/active-upstream.conf"
NGINX_CONTAINER="autoops-nginx"

echo "Starting AutoOps deployment: $IMAGE_TAG"

# Detect active color
if grep -q "app-blue:8080" "$UPSTREAM_FILE"; then
    ACTIVE="blue"
    IDLE="green"
else
    ACTIVE="green"
    IDLE="blue"
fi

echo "Active: $ACTIVE"
echo "Deploying to: $IDLE"

# Start the idle container with the new image
IMAGE_TAG="$IMAGE_TAG" docker compose up -d --no-deps "app-$IDLE"

# Find the Docker network used by Nginx
NETWORK=$(docker inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}}{{end}}' "$NGINX_CONTAINER")

# Health check
echo "Waiting for app-$IDLE to become healthy..."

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
    echo "Deployment failed: Health check unsuccessful."

    docker compose stop "app-$IDLE"

    exit 1
fi

echo "Health check passed."

# Switch Nginx traffic
echo "Switching traffic to $IDLE..."

cat > "$UPSTREAM_FILE" <<EOF
upstream active_backend {
    server app-$IDLE:8080;
}
EOF

if ! docker exec "$NGINX_CONTAINER" nginx -t; then
    echo "Nginx configuration invalid. Rolling back."

    cat > "$UPSTREAM_FILE" <<EOF
upstream active_backend {
    server app-$ACTIVE:8080;
}
EOF

    exit 1
fi

docker exec "$NGINX_CONTAINER" nginx -s reload

# Allow old requests to drain
echo "Waiting for old requests to drain..."
sleep 10

# Stop previous container
docker compose stop "app-$ACTIVE"

echo "Deployment successful!"
echo "Active version: $IMAGE_TAG"
echo "Serving color: $IDLE"
