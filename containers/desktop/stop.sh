#!/bin/bash
# Usage: stop.sh [profile]   (same profiles as start.sh, default chrome_only)
profile=${1:-chrome_only}
export USER=${USER:-$(id -un)}
mydir="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
docker compose --profile="${profile}" -f "${mydir}/docker-compose.yml" down
