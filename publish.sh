#!/usr/bin/env bash
set -euo pipefail

# Get date-based semver tag (e.g. 2024.06.10)
DATE_TAG=$(date +%Y.%m.%d)
IMAGE_NAME="zeppelinen/codex-universal"
PLATFORMS="linux/amd64,linux/arm64"

# Login if needed (uncomment if required)
# echo "$DOCKER_PASSWORD" | docker login -u "$DOCKER_USERNAME" --password-stdin

# Buildx setup
docker buildx create --use --name codex-universal-builder 2>/dev/null || docker buildx use codex-universal-builder

# Build and push multi-arch image
docker buildx build \
  --platform "$PLATFORMS" \
  -t "${IMAGE_NAME}:latest" \
  -t "${IMAGE_NAME}:${DATE_TAG}" \
  --push \
  .

echo "Pushed ${IMAGE_NAME}:latest and ${IMAGE_NAME}:${DATE_TAG}"
