#!/usr/bin/env bash
# Purpose : Test an OpenAI-compatible endpoint before adding it to GitHub Copilot (Custom Endpoint).
# Usage   : ./test-endpoint.sh <base-url> <model-id> <KEY_ENV_NAME> [effort] [top_p]
# Example : export DEEPSEEK_API_KEY="<your key>"
#           ./test-endpoint.sh https://api.deepseek.com deepseek-flash DEEPSEEK_API_KEY high
# Needs   : bash, curl. python3 is optional (pretty output). The key is read from the env var, never printed.
set -euo pipefail
if [ $# -lt 3 ]; then echo "Usage: $0 <base-url> <model-id> <KEY_ENV_NAME> [effort] [top_p]"; exit 1; fi
BASE="${1%/}"; MODEL="$2"; KEYENV="$3"; EFFORT="${4:-}"; TOPP="${5:-}"
KEY="${!KEYENV:-}"
if [ -z "$KEY" ]; then echo "Environment variable '$KEYENV' is empty. Set it first."; exit 1; fi

echo "== GET $BASE/models"
if LIST=$(curl -sf -m 60 -H "Authorization: Bearer $KEY" "$BASE/models"); then
  if command -v python3 >/dev/null; then
    printf '%s' "$LIST" | python3 -c "import json,sys;d=json.load(sys.stdin).get('data',[]);m=[x for x in d if x.get('id')==sys.argv[1]];print(len(d),'models');print(json.dumps(m[0],indent=2) if m else 'Model not in the list (the chat test below decides).')" "$MODEL"
  else echo "$LIST" | head -c 600; echo; fi
else echo "No model list (some providers have none)."; fi

EXTRA=""
[ -n "$EFFORT" ] && EXTRA="$EXTRA,\"reasoning_effort\":\"$EFFORT\""
[ -n "$TOPP" ] && EXTRA="$EXTRA,\"top_p\":$TOPP"
BODY="{\"model\":\"$MODEL\",\"max_tokens\":400,\"stream\":false,\"messages\":[{\"role\":\"user\",\"content\":\"Say OK\"}]$EXTRA}"
echo "== POST $BASE/chat/completions (model=$MODEL effort=$EFFORT)"
OUT=$(curl -s -m 180 -w '\n%{http_code}' -H "Authorization: Bearer $KEY" -H "Content-Type: application/json" -d "$BODY" "$BASE/chat/completions")
CODE="${OUT##*$'\n'}"; RESP="${OUT%$'\n'*}"
if [ "$CODE" = "200" ]; then
  if command -v python3 >/dev/null; then
    printf '%s' "$RESP" | python3 -c "import json,sys;r=json.load(sys.stdin);m=r['choices'][0]['message'];print('Answer:',m.get('content'));print('Thinking output:','yes' if m.get('reasoning_content') else 'no');u=r.get('usage') or {};print('Tokens: in',u.get('prompt_tokens'),'out',u.get('completion_tokens'))"
  else echo "$RESP" | head -c 600; echo; fi
  echo "OK - use the same id + url + options in Copilot."
else
  echo "Request failed (HTTP $CODE): $RESP"; echo "See the Troubleshooting table in README.md."; exit 2
fi
