#!/usr/bin/env bash
set -euo pipefail

install -d -m 700 ~/.ssh
umask 077
printf '%s\n' "$SSH_KEY" > ~/.ssh/deploy_key
printf '%s\n' "$KNOWN_HOSTS" > ~/.ssh/known_hosts
cat > ~/.ssh/config <<EOF
Host deploy-target
  HostName $SERVER_HOST
  User $SERVER_USER
  IdentityFile ~/.ssh/deploy_key
  IdentitiesOnly yes
  BatchMode yes
  StrictHostKeyChecking yes
EOF

# Pull the tested digest onto the VPS using the runner's registry credentials.
printf '%s\n' "$GHCR_TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
docker --host ssh://deploy-target pull "$IMAGE_REF"

repo="${GITHUB_REPOSITORY##*/}"
ssh deploy-target "set -e
  mkdir -p ~/projects/$repo
  cd ~/projects/$repo
  install -d -o 10001 -g 10001 tasks
  IMAGE_REF='$IMAGE_REF' docker compose -f - up -d --pull never
  curl --fail --silent --show-error --retry 12 --retry-connrefused --retry-all-errors --retry-delay 2 --max-time 5 --output /dev/null http://127.0.0.1:5151/
" < compose.deploy.yaml
