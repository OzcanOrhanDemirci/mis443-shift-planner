#!/bin/zsh
# Starts the whole demo on this Mac: PocketBase (127.0.0.1:8190), the engine
# (127.0.0.1:8191) and the macOS app. Nothing depends on another machine.
#
#   scripts/macos/start.sh            live language model (needs internet)
#   scripts/macos/start.sh --offline  MockLLM, no network needed at all
#   scripts/macos/start.sh --no-app   servers only
#   scripts/macos/start.sh --rehearsal  serve a fresh copy of the demo data,
#                                       so a rehearsal leaves the real data
#                                       (Oğuz's pending absence) untouched
#
# The live model reads ANTHROPIC_API_KEY from server/model.local.env
# (gitignored, never printed). Without that file, or when the model's API
# cannot be reached at start, the engine runs on its MockLLM and says so.
# Servers keep running after the Terminal window closes; stop.sh stops them.
# Messages are Turkish: this is what the presenter reads.

set -u
ROOT="${0:A:h:h:h}"
PB_PORT=8190
ENGINE_PORT=8191
LOGS="$ROOT/server/logs/mac"
KEYFILE="$ROOT/server/model.local.env"
APP="$ROOT/app/build/macos/Build/Products/Release/Vardiya.app"

offline=0; open_app=1; rehearsal=0
for a in "$@"; do
  case "$a" in
    --offline) offline=1 ;;
    --no-app) open_app=0 ;;
    --rehearsal) rehearsal=1 ;;
    *) echo "Bilinmeyen seçenek: $a"; exit 2 ;;
  esac
done

listening() { lsof -nP -iTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1 }
wait_http() {  # url seconds
  local i=0
  while (( i < $2 )); do
    curl -fs -m 2 "$1" >/dev/null 2>&1 && return 0
    sleep 1; (( i++ ))
  done
  return 1
}

mkdir -p "$LOGS"

if listening $PB_PORT || listening $ENGINE_PORT; then
  echo "Sunucular zaten çalışıyor (yeniden başlatmak için önce stop.sh)."
else
  if [[ ! -x "$ROOT/server/bin/pocketbase" ]]; then
    echo "HATA: server/bin/pocketbase yok."; exit 1
  fi

  data="$ROOT/server/pb_data/dev"
  if (( rehearsal )); then
    data="$ROOT/server/pb_data/rehearsal"
    rm -rf "$data"; mkdir -p "$data"
    cp "$ROOT/server/pb_data/dev/"*.db "$data/"
    echo "PROVA: verinin bir kopyası açılıyor; gerçek demo verisi değişmez."
  fi

  # Decide the model before starting the engine.
  mode="mock"
  if (( ! offline )) && [[ -f "$KEYFILE" ]]; then
    if curl -s -m 6 -o /dev/null https://api.anthropic.com/v1/models; then
      mode="live"
    else
      echo "UYARI: İnternet yok ya da Anthropic'e ulaşılamıyor; yapay zekâ yedek modda (Mock) açılıyor."
    fi
  fi

  "$ROOT/server/bin/pocketbase" serve --http 127.0.0.1:$PB_PORT \
      --dir "$data" --migrationsDir "$ROOT/server/pb_migrations" \
      >"$LOGS/pocketbase.log" 2>&1 &!
  echo $! >"$LOGS/pocketbase.pid"

  (
    cd "$ROOT/service" || exit 1
    export PB_URL="http://127.0.0.1:$PB_PORT" PYTHONIOENCODING=utf-8
    if [[ $mode == live ]]; then
      set -a; source "$KEYFILE"; set +a
    else
      unset ANTHROPIC_API_KEY
    fi
    exec "$ROOT/engine/.venv/bin/python" -m uvicorn app:app \
        --host 127.0.0.1 --port $ENGINE_PORT --no-access-log
  ) >"$LOGS/engine.log" 2>&1 &!
  echo $! >"$LOGS/engine.pid"

  wait_http "http://127.0.0.1:$PB_PORT/api/health" 30 \
    || { echo "HATA: Veritabanı (PocketBase) açılmadı. Kayıt: $LOGS/pocketbase.log"; exit 1; }
  wait_http "http://127.0.0.1:$ENGINE_PORT/health" 60 \
    || { echo "HATA: Yapay zekâ motoru açılmadı. Kayıt: $LOGS/engine.log"; exit 1; }
fi

health=$(curl -fs -m 2 "http://127.0.0.1:$ENGINE_PORT/health" || true)
if [[ $health == *'"llm":"configured"'* || $health == *'"llm": "configured"'* ]]; then
  echo "Hazır. Yapay zekâ: GERÇEK MODEL (Claude)."
else
  echo "Hazır. Yapay zekâ: YEDEK MOD (Mock, internetsiz)."
fi

if (( open_app )); then
  if [[ -d "$APP" ]]; then
    open "$APP"
  else
    echo "HATA: Uygulama derlenmemiş: scripts/macos/build.sh"; exit 1
  fi
fi
