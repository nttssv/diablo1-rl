#!/bin/bash
# Build and start the Diablo 1 RL setup on an Apple Silicon Mac (needs Docker and git).
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
UPSTREAM=https://github.com/rouming/DevilutionX-AI.git
UPSTREAM_COMMIT=224f2afbc381914b5615ea2aff121a4d0d92528d

# 1. upstream source, pinned to the commit this setup was made with
if [ ! -d DevilutionX-AI ]; then
  git clone "$UPSTREAM" DevilutionX-AI
  git -C DevilutionX-AI checkout "$UPSTREAM_COMMIT"
  git -C DevilutionX-AI apply "$ROOT/patches/apple-silicon.patch"
fi

# 2. build from a clean copy: exFAT drives add "._*" files that break docker build
CTX=$(mktemp -d)
trap 'rm -rf "$CTX"' EXIT
rsync -a --exclude='._*' --exclude='.git' --exclude='build' --exclude='ai/models' DevilutionX-AI/ "$CTX/"
cp docker/Dockerfile.arm64 "$CTX/Dockerfile.arm64"
docker build -f "$CTX/Dockerfile.arm64" -t devilutionx-ai:arm64-cpu "$CTX"
docker build -t devilutionx-ai:view - < docker/Dockerfile.view

# 3. container: game screen on port 6080, dashboard on port 6006
mkdir -p models logs
docker rm -f dx 2>/dev/null || true
docker run -dit --name dx --shm-size=2g -p 6080:6080 -p 6006:6006 \
  -v "$ROOT/models:/root/devel/DevilutionX-AI/ai/models" \
  -v "$ROOT/logs:/logs" -v "$ROOT/view:/view" devilutionx-ai:view

# 4. training + on-screen player + dashboard: MODEL LEVELS ENV_RUNNERS
docker exec dx /view/start-all.sh live1 1 16
echo "Open http://localhost:6006"
