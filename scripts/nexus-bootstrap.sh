#!/usr/bin/env bash
# Creates the PyPI repositories in Nexus. Safe to run more than once.
set -euo pipefail

NEXUS_URL="${NEXUS_URL:-http://localhost:8081}"
AUTH="admin:${NEXUS_ADMIN_PASSWORD:?Load .env first}"
API="$NEXUS_URL/service/rest/v1/repositories"

# Accept the Community Edition EULA: Nexus blocks package downloads until it's accepted
EULA_URL="$NEXUS_URL/service/rest/v1/system/eula"
EULA=$(curl -sS --fail-with-body -u "$AUTH" "$EULA_URL")
if echo "$EULA" | grep -q '"accepted" *: *true'; then
  echo "eula:    already accepted"
else
  # Send back the exact disclaimer text with accepted=true, as the API requires
  echo "$EULA" \
    | python3 -c 'import sys,json; d=json.load(sys.stdin); print(json.dumps({"accepted": True, "disclaimer": d["disclaimer"]}))' \
    | curl -sS --fail-with-body -u "$AUTH" -H 'Content-Type: application/json' -X POST "$EULA_URL" -d @-
  echo "eula:    accepted"
fi

create_repo() {
  local name="$1" type="$2" body="$3"
  # Ask Nexus whether the repo already exists (200 = yes, 404 = no)
  local status
  status=$(curl -s -o /dev/null -w '%{http_code}' -u "$AUTH" "$API/$name")
  if [ "$status" = "200" ]; then
    echo "exists:  $name"
    return
  fi
  curl -sS --fail-with-body -u "$AUTH" -H 'Content-Type: application/json' \
    -X POST "$API/pypi/$type" -d "$body"
  echo "created: $name"
}

STORAGE='"storage":{"blobStoreName":"default","strictContentTypeValidation":true'

# Cache of public PyPI
create_repo pypi-proxy proxy "{\"name\":\"pypi-proxy\",\"online\":true,$STORAGE},
  \"proxy\":{\"remoteUrl\":\"https://pypi.org/\",\"contentMaxAge\":1440,\"metadataMaxAge\":1440},
  \"negativeCache\":{\"enabled\":true,\"timeToLive\":1440},
  \"httpClient\":{\"blocked\":false,\"autoBlock\":true}}"

# Release repo: allow_once = a version can never be overwritten
create_repo pypi-hosted hosted "{\"name\":\"pypi-hosted\",\"online\":true,$STORAGE,\"writePolicy\":\"allow_once\"}}"

# Shadow repo for the parallel run in phase 7
create_repo pypi-shadow hosted "{\"name\":\"pypi-shadow\",\"online\":true,$STORAGE,\"writePolicy\":\"allow_once\"}}"

# One URL that serves both your packages and the PyPI cache
create_repo pypi-group group "{\"name\":\"pypi-group\",\"online\":true,$STORAGE},
  \"group\":{\"memberNames\":[\"pypi-hosted\",\"pypi-proxy\"]}}"
