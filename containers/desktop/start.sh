#!/bin/bash
# Start the desktop/chrome containers. Options must come before the profile.
#
#   ./start.sh                      chrome, direct internet, on 6080; CDP on 127.0.0.1:9223
#   ./start.sh chrome_with_tor      chrome via tor
#   ./start.sh desktop              ubuntu lxde desktop, on 10005
#   ./start.sh -p 10006             chrome web UI on port 10006
#   ./start.sh -p 10006 -c lan      same, with CDP open on all interfaces (no auth!)
#   ./start.sh -C 9333 chrome_with_tor  chrome via tor, CDP on port 9333
#   ./start.sh -h                   full usage
#
# With sudo:  sudo HOME=$HOME USER=$USER ./start.sh ...
# Creates ~/desktop-on-core/{chrome,desktop}/env from sample_{chrome,desktop}_env if missing
# Stop with:  ./stop.sh [same profile]

usage() {
    cat <<EOF
Usage: $(basename "$0") [-p port] [-c local|lan] [-C cdp_port] [profile]

  profile      chrome           chrome, direct internet (default)
               chrome_with_tor  chrome via tor
               desktop          ubuntu lxde desktop
  -p port      host port for the chrome web UI (default 6080)
  -c local|lan who can reach chrome's CDP port (default local)
               lan = all interfaces; CDP has no auth, so use with care
  -C cdp_port  host port for CDP (default 9223)
EOF
}

while getopts "p:c:C:h" opt; do
    case $opt in
        p) export CHROME_PORT=$OPTARG ;;
        c) case $OPTARG in
               local) export CDP_BIND=127.0.0.1 ;;
               lan)   export CDP_BIND=0.0.0.0 ;;
               *) echo "-c must be local or lan" >&2; usage >&2; exit 1 ;;
           esac ;;
        C) export CDP_PORT=$OPTARG ;;
        h) usage; exit 0 ;;
        *) usage >&2; exit 1 ;;
    esac
done
shift $((OPTIND - 1))
if [ $# -gt 1 ]; then
    echo "options must come before the profile" >&2; usage >&2; exit 1
fi

profile=${1:-chrome}
case $profile in
    chrome|chrome_with_tor|desktop|desktop_only) ;;
    *) echo "unknown profile: $profile" >&2; usage >&2; exit 1 ;;
esac

export USER=${USER:-$(id -un)}
mydir="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# compose needs the data dir and its env file; never overwrite an existing env
case $profile in
    chrome*)  kind=chrome ;;
    desktop*) kind=desktop ;;
esac
datadir="${HOME}/desktop-on-core/${kind}"
mkdir -p "$datadir" || exit 1
if [ ! -e "$datadir/env" ]; then
    cp "${mydir}/sample_${kind}_env" "$datadir/env" || exit 1
    echo "created $datadir/env with the sample password; edit it and re-run to change"
fi

docker compose --profile="${profile}" -f "${mydir}/docker-compose.yml" up -d
