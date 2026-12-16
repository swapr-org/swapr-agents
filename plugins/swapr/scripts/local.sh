#!/bin/bash
set -uo pipefail

usage() {
  cat >&2 <<'EOF'
Usage:
  local.sh start <service>... [--worktree <ticket>] [--log-level LEVEL] [--timeout SECONDS] [--web]
  local.sh start --web
  local.sh restart <service>... [same options as start]
  local.sh stop [<service>...]
  local.sh status [<service>...]
  local.sh logs [<service>...] [--level LEVEL]
  local.sh token [--delete <user-id>]
EOF
  exit 1
}

die() {
  echo "$*" >&2
  exit 1
}

SERVICES=(user-service listing-service trade-service chat-service feed-service)
declare -A PORT=([user-service]=8081 [listing-service]=8082 [trade-service]=8083 [chat-service]=8084 [feed-service]=8085)
declare -A PREFIX=([user-service]=user [listing-service]=listing [trade-service]=trade [chat-service]=chat [feed-service]=feed)
declare -A COLOR=([user-service]=36 [listing-service]=32 [trade-service]=33 [chat-service]=35 [feed-service]=34)
declare -A URL_VAR=([user-service]=USER_SERVICE_URL [listing-service]=LISTING_SERVICE_URL
  [trade-service]=TRADE_SERVICE_URL [chat-service]=CHAT_SERVICE_URL [feed-service]=FEED_SERVICE_URL)
declare -A RANK=([TRACE]=0 [DEBUG]=1 [INFO]=2 [WARN]=3 [ERROR]=4)
declare -A QA=()

case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*) WINDOWS=1 ;;
  *) WINDOWS= ;;
esac

if [ "${CLAUDE_CODE_REMOTE:-}" = true ]; then
  REMOTE=1
  ROOT=/home/user
  LOG_DIR=/tmp/swapr-logs
else
  REMOTE=
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
  LOG_DIR="$ROOT/.claude/logs"
fi

for candidate in "$HOME"/.jdks/jdk-25* /usr/lib/jvm/java-25-openjdk*; do
  if [ -d "$candidate" ]; then
    export JAVA_HOME="$candidate"
    break
  fi
done

[ $# -ge 1 ] || usage
COMMAND=$1
shift
WORKTREE=
LOG_LEVEL=
LEVEL=
TIMEOUT=180
WEB=
DELETE=
NAMES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --worktree) WORKTREE=${2:?}; shift 2 ;;
    --log-level) LOG_LEVEL=${2:?}; shift 2 ;;
    --level) LEVEL=${2:?}; shift 2 ;;
    --timeout) TIMEOUT=${2:?}; shift 2 ;;
    --web) WEB=1; shift ;;
    --delete) DELETE=${2:?}; shift 2 ;;
    -*) die "Unknown option $1" ;;
    *) NAMES+=("$1"); shift ;;
  esac
done
for level in "$LOG_LEVEL" "$LEVEL"; do
  if [ -n "$level" ] && [ -z "${RANK[$level]:-}" ]; then
    die "Unknown level '$level'. Known levels: TRACE, DEBUG, INFO, WARN, ERROR."
  fi
done
for name in "${NAMES[@]}"; do
  [ -n "${PORT[$name]:-}" ] || die "Unknown service '$name'. Known services: ${SERVICES[*]}."
done

port_pid() {
  if [ -n "$WINDOWS" ]; then
    netstat -ano -p tcp | tr -d '\r' | awk -v suffix=":$1" \
      '$4 == "LISTENING" && substr($2, length($2) - length(suffix) + 1) == suffix { print $5; exit }'
  else
    ss -ltnpH "sport = :$1" | sed -n 's/.*pid=\([0-9]*\).*/\1/p' | head -1
  fi
}

health() {
  local body
  body=$(curl -s --noproxy '*' -m 5 "http://localhost:$1/actuator/health") || return 0
  if [[ "$body" == *'"status":"UP"'* ]]; then
    echo UP
  else
    echo DOWN
  fi
}

state_file() {
  echo "$LOG_DIR/$1.state"
}

read_state() {
  S_PID=
  S_DIR=
  local file
  file=$(state_file "$1")
  if [ -f "$file" ]; then
    S_PID=$(sed -n 's/^pid=//p' "$file")
    S_DIR=$(sed -n 's/^dir=//p' "$file")
  fi
}

alive() {
  if [ -n "$WINDOWS" ]; then
    [ -e "/proc/$1/winpid" ]
  else
    kill -0 -- "-$1" 2>/dev/null
  fi
}

kill_tree() {
  if [ -n "$WINDOWS" ]; then
    taskkill //PID "$(cat "/proc/$1/winpid")" //T //F >/dev/null 2>&1
    return
  fi
  kill -TERM -- "-$1" 2>/dev/null
  for _ in $(seq 20); do
    alive "$1" || return
    sleep 0.5
  done
  kill -KILL -- "-$1" 2>/dev/null
}

kill_pid() {
  if [ -n "$WINDOWS" ]; then
    taskkill //PID "$1" //F >/dev/null 2>&1
  else
    kill -KILL "$1" 2>/dev/null
  fi
}

compose_down() {
  if [ -f "$2/docker-compose.yml" ]; then
    COMPOSE_PROJECT_NAME="$1" docker compose -f "$2/docker-compose.yml" down -v >/dev/null 2>&1
  fi
}

source_dir() {
  if [ -n "$WORKTREE" ]; then
    if [ -d "$ROOT/$1/worktrees/$WORKTREE" ]; then
      echo "$ROOT/$1/worktrees/$WORKTREE"
      return
    fi
    echo "$1: worktree '$WORKTREE' not found, falling back to the main checkout" >&2
  fi
  echo "$ROOT/$1"
}

update_main_checkout() {
  local name=$1 running=$2 repo="$ROOT/$1" branch before after
  branch=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  if [ "$branch" != main ]; then
    echo "$name: not pulled, the main checkout is on branch '$branch'" >&2
    return
  fi
  if [ -n "$(git -C "$repo" status --porcelain --untracked-files=no)" ]; then
    echo "$name: not pulled, the main checkout has uncommitted changes" >&2
    return
  fi
  before=$(git -C "$repo" rev-parse HEAD)
  if ! git -C "$repo" pull --ff-only -q >/dev/null 2>&1; then
    echo "$name: git pull --ff-only failed; starting with the current code" >&2
    return
  fi
  after=$(git -C "$repo" rev-parse HEAD)
  if [ "$before" = "$after" ]; then
    echo "$name: up to date"
    return
  fi
  echo "$name: pulled $(git -C "$repo" rev-list --count "$before..$after") commit(s)"
  if [ -n "$running" ]; then
    echo "$name: it is already running the older code; use restart to run the pulled commits" >&2
  fi
}

ensure_docker() {
  docker info >/dev/null 2>&1 && return
  if [ -n "$WINDOWS" ] || ! command -v dockerd >/dev/null; then
    die "Docker is not running. Start Docker Desktop and try again."
  fi
  echo "docker: starting dockerd"
  setsid dockerd >/var/log/dockerd.log 2>&1 </dev/null &
  for _ in $(seq 30); do
    docker info >/dev/null 2>&1 && return
    sleep 1
  done
  die "dockerd did not start within 30 seconds; see /var/log/dockerd.log"
}

load_qa() {
  local file="$ROOT/.claude/qa.env" svc var value
  for svc in "${SERVICES[@]}"; do
    var=${URL_VAR[$svc]}
    value=
    if [ -f "$file" ]; then
      value=$(sed -n "s/^$var=//p" "$file" | tr -d '\r' | head -1)
    fi
    QA[$svc]=${value:-${!var:-}}
  done
}

is_local() {
  local name
  for name in "${NAMES[@]}"; do
    [ "$name" = "$1" ] && return 0
  done
  [ -n "$(port_pid "${PORT[$1]}")" ]
}

address() {
  if is_local "$1"; then
    echo "http://localhost:${PORT[$1]}"
  else
    echo "${QA[$1]}"
  fi
}

warm_qa() {
  local name=$1 url=$2 deadline=$((SECONDS + TIMEOUT)) code
  while [ $SECONDS -lt $deadline ]; do
    code=$(curl -s -o /dev/null -m 30 -w '%{http_code}' "$url/actuator/health")
    if [ "$code" = 200 ]; then
      echo "$name: QA awake"
      return 0
    fi
    sleep 3
  done
  echo "$name: QA not awake after $TIMEOUT seconds" >&2
  return 1
}

launch() {
  local name=$1 dir=$2 log="$LOG_DIR/$1.log" state run_arg=
  state=$(state_file "$name")
  if [ -n "$LOG_LEVEL" ]; then
    run_arg="-Dspring-boot.run.arguments=--logging.level.app.swapr=$LOG_LEVEL"
  fi
  rm -f "$state"
  if [ -n "$WINDOWS" ]; then
    (cd "$dir" && ./mvnw spring-boot:run $run_arg) >"$log" 2>&1 </dev/null &
    printf 'pid=%s\ndir=%s\n' "$!" "$dir" >"$state"
    return
  fi
  setsid bash -c 'printf "pid=%s\ndir=%s\n" $$ "$2" > "$1"; cd "$2" && exec ./mvnw spring-boot:run $3' \
    _ "$state" "$dir" "$run_arg" >"$log" 2>&1 </dev/null &
  for _ in $(seq 50); do
    [ -s "$state" ] && return
    sleep 0.1
  done
}

show_log_tail() {
  local log="$LOG_DIR/$1.log"
  if [ -f "$log" ]; then
    echo "---- last 20 lines of $log ----"
    tail -n 20 "$log"
  fi
}

print_addresses() {
  local svc key
  echo "Suite addresses:"
  for svc in "${SERVICES[@]}"; do
    echo "export ${URL_VAR[$svc]}=$(address "$svc")"
  done
  if [ -n "$WEB" ] && [ -f "$ROOT/swapr-web/public/config.example.json" ]; then
    echo "SPA config (public/config.json):"
    for key in $(grep -o '"[a-z]*ServiceUrl"' "$ROOT/swapr-web/public/config.example.json" | tr -d '"'); do
      echo "  \"$key\": \"$(address "${key%ServiceUrl}-service")\""
    done
  fi
}

start_services() {
  [ ${#NAMES[@]} -gt 0 ] || [ -n "$WEB" ] || die "Name the services to start, or pass --web. Known services: ${SERVICES[*]}."
  mkdir -p "$LOG_DIR"
  load_qa

  local name dir svc var needs_docker= pid
  for name in "${NAMES[@]}"; do
    [ -f "$(source_dir "$name" 2>/dev/null)/docker-compose.yml" ] && needs_docker=1
  done
  [ -n "$needs_docker" ] && ensure_docker

  export CORS_ALLOWED_ORIGINS="${CORS_ALLOWED_ORIGINS:-http://localhost:5173}"
  for svc in "${SERVICES[@]}"; do
    var=${URL_VAR[$svc]}
    if is_local "$svc" || [ -n "${QA[$svc]}" ]; then
      export "$var=$(address "$svc")"
    else
      echo "$svc: no QA address in $ROOT/.claude/qa.env or $var; leaving $var as it is" >&2
    fi
  done

  local warmers=()
  for svc in "${SERVICES[@]}"; do
    if ! is_local "$svc" && [ -n "${QA[$svc]}" ]; then
      warm_qa "$svc" "${QA[$svc]}" &
      warmers+=($!)
    fi
  done

  local pending=() failed=()
  for name in "${NAMES[@]}"; do
    dir=$(source_dir "$name")
    pid=$(port_pid "${PORT[$name]}")
    if [ -n "$pid" ]; then
      read_state "$name"
      if [ "${S_DIR:-$ROOT/$name}" != "$dir" ]; then
        echo "$name: running from ${S_DIR:-$ROOT/$name}, restarting from $dir"
        stop_service "$name" >/dev/null
        pid=
      fi
    fi
    if [ -z "$REMOTE" ] && [ "$dir" = "$ROOT/$name" ]; then
      update_main_checkout "$name" "$pid"
    fi
    if [ -n "$pid" ]; then
      if [ "$(health "${PORT[$name]}")" = UP ]; then
        echo "$name: already running from $dir"
      else
        echo "$name: port ${PORT[$name]} is in use but not healthy yet; waiting for it"
        pending+=("$name")
      fi
      continue
    fi
    if [ "$dir" != "$ROOT/$name" ] && [ ! -f "$dir/.env" ] && [ -f "$ROOT/$name/.env" ]; then
      cp "$ROOT/$name/.env" "$dir/.env"
      echo "$name: copied .env from the main checkout into the worktree"
    fi
    export COMPOSE_PROJECT_NAME="$name"
    compose_down "$name" "$dir"
    launch "$name" "$dir"
    echo "$name: starting from $dir"
    pending+=("$name")
  done
  unset COMPOSE_PROJECT_NAME

  local deadline=$((SECONDS + TIMEOUT)) still
  while [ ${#pending[@]} -gt 0 ]; do
    still=()
    for name in "${pending[@]}"; do
      read_state "$name"
      if [ "$(health "${PORT[$name]}")" = UP ]; then
        echo "$name: UP on port ${PORT[$name]}"
      elif [ -n "$S_PID" ] && ! alive "$S_PID"; then
        echo "$name: exited before reporting healthy" >&2
        show_log_tail "$name"
        failed+=("$name")
      elif [ $SECONDS -ge $deadline ]; then
        echo "$name: not healthy after $TIMEOUT seconds" >&2
        show_log_tail "$name"
        failed+=("$name")
      else
        still+=("$name")
      fi
    done
    pending=("${still[@]}")
    [ ${#pending[@]} -gt 0 ] && sleep 2
  done

  for pid in "${warmers[@]}"; do
    wait "$pid" || failed+=("QA")
  done

  print_addresses
  [ ${#failed[@]} -eq 0 ] || die "Failed to start: ${failed[*]}. Full logs are in $LOG_DIR."
}

stop_service() {
  local name=$1 stopped= pid
  read_state "$name"
  if [ -n "$S_PID" ] && alive "$S_PID"; then
    kill_tree "$S_PID"
    stopped=1
  fi
  pid=$(port_pid "${PORT[$name]}")
  if [ -n "$pid" ]; then
    kill_pid "$pid"
    stopped=1
  fi
  compose_down "$name" "${S_DIR:-$ROOT/$name}"
  rm -f "$(state_file "$name")"
  if [ -n "$stopped" ]; then
    echo "$name: stopped"
  else
    echo "$name: was not running"
  fi
}

show_status() {
  local name pid source health
  printf '%-16s %-5s %-8s %-7s %s\n' Service Port Running Health Source
  for name in "$@"; do
    pid=$(port_pid "${PORT[$name]}")
    read_state "$name"
    source=-
    health=-
    if [ -n "$pid" ]; then
      health=$(health "${PORT[$name]}")
      if [ -z "$S_DIR" ]; then
        source="unknown (not started by this script)"
      elif [[ "$S_DIR" == */worktrees/* ]]; then
        source="worktree ${S_DIR##*/}"
      else
        source="main checkout"
      fi
    fi
    printf '%-16s %-5s %-8s %-7s %s\n' "$name" "${PORT[$name]}" "$([ -n "$pid" ] && echo yes || echo no)" \
      "${health:--}" "$source"
  done
}

watch_logs() {
  local name min=${RANK[${LEVEL:-TRACE}]}
  trap 'kill $(jobs -p) 2>/dev/null; exit 0' INT TERM
  for name in "$@"; do
    [ -f "$LOG_DIR/$name.log" ] || continue
    tail -n 20 -F "$LOG_DIR/$name.log" 2>/dev/null | awk -v prefix="[${PREFIX[$name]}]" -v color="${COLOR[$name]}" \
      -v min="$min" '
      BEGIN { split("TRACE DEBUG INFO WARN ERROR", names, " "); for (i in names) rank[names[i]] = i - 1; level = "INFO" }
      {
        sub(/\r$/, "")
        if (match($0, /^[^ \t]+[ \t]+(TRACE|DEBUG|INFO|WARN|ERROR)[ \t]/)) {
          split(substr($0, RSTART, RLENGTH), parts, /[ \t]+/)
          level = parts[2]
        }
        if (rank[level] >= min) { printf "\033[%sm%-10s\033[0m%s\n", color, prefix, $0; fflush() }
      }' &
  done
  wait
}

setting() {
  local value=${!1:-} file="$ROOT/integration-test-suite/.env"
  if [ -z "$value" ] && [ -f "$file" ]; then
    value=$(sed -n "s/^$1=//p" "$file" | tr -d '\r' | head -1)
  fi
  [ -n "$value" ] || die "Missing $1: set it as an environment variable or in $file"
  echo "${value%/}"
}

supabase() {
  local response code
  response=$(curl -sS -A swapr-local-token -w '\n%{http_code}' "$@") || die "Request to Supabase failed"
  code=${response##*$'\n'}
  response=${response%$'\n'*}
  [[ "$code" == 2* ]] || die "Supabase returned $code: $response"
  echo "$response"
}

token() {
  local url secret publishable email password created session id access
  url=$(setting SUPABASE_URL)
  secret=$(setting SUPABASE_SECRET_KEY)
  if [ -n "$DELETE" ]; then
    supabase -X DELETE "$url/auth/v1/admin/users/$DELETE" -H "apikey: $secret" >/dev/null
    echo "Deleted user $DELETE"
    return
  fi
  publishable=$(setting SUPABASE_PUBLISHABLE_KEY)
  email="e2e+manual-$(od -An -N6 -tx1 /dev/urandom | tr -d ' \n')@example.com"
  password=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
  created=$(supabase -X POST "$url/auth/v1/admin/users" -H "apikey: $secret" -H 'Content-Type: application/json' \
    -d "{\"email\":\"$email\",\"password\":\"$password\",\"email_confirm\":true}") || exit 1
  session=$(supabase -X POST "$url/auth/v1/token?grant_type=password" -H "apikey: $publishable" \
    -H 'Content-Type: application/json' -d "{\"email\":\"$email\",\"password\":\"$password\"}") || exit 1
  id=$(grep -o '"id":"[^"]*"' <<<"$created" | head -1 | cut -d'"' -f4)
  access=$(grep -o '"access_token":"[^"]*"' <<<"$session" | cut -d'"' -f4)
  printf '{\n  "id": "%s",\n  "email": "%s",\n  "password": "%s",\n  "token": "%s"\n}\n' \
    "$id" "$email" "$password" "$access"
}

ALL_OR_NAMES=("${NAMES[@]}")
[ ${#ALL_OR_NAMES[@]} -gt 0 ] || ALL_OR_NAMES=("${SERVICES[@]}")

case "$COMMAND" in
  start) start_services ;;
  restart)
    for name in "${NAMES[@]}"; do stop_service "$name"; done
    start_services
    ;;
  stop) for name in "${ALL_OR_NAMES[@]}"; do stop_service "$name"; done ;;
  status) show_status "${ALL_OR_NAMES[@]}" ;;
  logs) watch_logs "${ALL_OR_NAMES[@]}" ;;
  token) token ;;
  *) usage ;;
esac
