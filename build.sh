#!/bin/sh
# API_BASE_URL defaults to the local backend.
set -e
cd "$(dirname "$0")"
flutter build web --no-web-resources-cdn --dart-define=API_BASE_URL="${API_BASE_URL:-http://localhost:8085}"
