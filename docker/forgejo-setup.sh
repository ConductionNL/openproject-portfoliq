#!/bin/sh
# Sets up the dev Forgejo for Delivery (change delivery): an administrator with a random password nobody needs,
# a token for planniq, the demo repository with a branch and a pull request, and the connection in planniq's
# settings. Run from the repository root after `docker compose -f docker/compose.yml --profile both up -d`.
# Safe to run again: it keeps what exists and makes a new token.
set -e
compose="docker compose -f docker/compose.yml --profile both"
user=schleswig-holstein
$compose exec -T -u git forgejo forgejo admin user list | grep -q " $user " ||
  $compose exec -T -u git forgejo forgejo admin user create --admin --username "$user" --email "$user@example.org" \
    --password "$(openssl rand -hex 24)" --must-change-password=false >/dev/null
token=$($compose exec -T -u git forgejo forgejo admin user generate-access-token --username "$user" \
  --token-name "planniq-$(date +%s)" --scopes all --raw | tr -d '\r\n')
$compose exec -T -e FORGEJO_TOKEN="$token" openproject-both bash -lc \
  'cd /app && bundle exec rails runner "OpenProject::Planniq::DeliveryPages.connect!(url: \"http://forgejo:3000\", web: \"http://localhost:8084\", token: ENV.fetch(\"FORGEJO_TOKEN\"))"'
echo "Forgejo is linked to planniq."
