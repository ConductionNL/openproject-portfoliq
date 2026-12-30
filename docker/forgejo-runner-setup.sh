#!/bin/sh
# Registers the demo's Forgejo runner (change delivery), so pipelines really run. Run from the repository root after
# docker/forgejo-setup.sh. Safe to run again: a registered runner is left alone. The token is used once and not kept.
set -e
compose="docker compose -f docker/compose.yml --profile both"
$compose up -d forgejo-runner
if $compose exec -T forgejo-runner test -f /data/.runner; then
  echo "The runner is registered."
  exit 0
fi
token=$($compose exec -T -u git forgejo forgejo actions generate-runner-token | tr -d '\r\n')
$compose exec -T forgejo-runner forgejo-runner register --no-interactive --instance http://forgejo:3000 \
  --token "$token" --name planniq-demo --labels host:host >/dev/null
echo "The runner is registered."
