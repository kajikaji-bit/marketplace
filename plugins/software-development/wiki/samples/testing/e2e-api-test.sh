#!/usr/bin/env bash
set -euo pipefail

BLOG_API_URL="${BLOG_API_URL:-http://localhost:3000}"
BLOG_DB_SERVICE="${BLOG_DB_SERVICE:-blog}"

call_api() {
  local method=$1 url=$2
  shift 2
  local options=("$@")

  local request_body=null i
  for i in "${!options[@]}"; do
    if [ "${options[i]}" = -d ]; then
      request_body=${options[i + 1]}
    fi
  done

  jq -c -n --arg method "$method" --arg url "$url" --argjson body "$request_body" \
    '{request: {method: $method, url: $url, body: $body}}' >&2

  local raw
  raw=$(curl -sS -w '\n%{http_code}' -X "$method" "${options[@]}" "$url")

  local response
  response=$(jq -c -n \
    --argjson status "$(echo "$raw" | tail -n 1)" \
    --argjson body "$(echo "$raw" | sed '$d')" \
    '{status: $status, body: $body}')

  echo "$response" | jq -c '{response: .}' >&2
  echo "$response"
}

assert_equal() {
  if [ "$2" = "$3" ]; then
    echo "ok  $1"
  else
    echo "NG  $1: 期待する値 '$2'、実際の値 '$3'"
    exit 1
  fi
}


# 前提: API, DB が起動している
if ! curl -s -o /dev/null "$BLOG_API_URL/posts"; then
  echo "NG  API のサーバーが起動していない: $BLOG_API_URL"
  exit 1
fi

if ! psql "service=${BLOG_DB_SERVICE}" -v ON_ERROR_STOP=1 -q -c 'SELECT 1' >/dev/null; then
  echo "NG  DB に繋がらない: service=${BLOG_DB_SERVICE}"
  exit 1
fi


# 1. 投稿一覧を取得する
response=$(call_api GET "${BLOG_API_URL}/posts")

assert_equal "投稿の件数" "0" "$(echo "$response" | jq -r '.body | length')"


# 2. 記事を投稿する
response=$(call_api POST "${BLOG_API_URL}/posts" \
  -H 'Content-Type: application/json' \
  -d "$(cat <<'JSON'
{
  "title": "はじめての投稿",
  "body": "ここに本文を書く"
}
JSON
)")

assert_equal "記事を投稿するステータスコード" "201" "$(echo "$response" | jq -r '.status')"


# 3. 投稿一覧を取得する
response=$(call_api GET "${BLOG_API_URL}/posts")

assert_equal "投稿の件数" "1" "$(echo "$response" | jq -r '.body | length')"
assert_equal "投稿一覧の 1 件目のタイトル" "はじめての投稿" "$(echo "$response" | jq -r '.body[0].title')"

post_id=$(echo "$response" | jq -r '.body[0].id')


# 4. 投稿詳細を取得する
response=$(call_api GET "${BLOG_API_URL}/posts/${post_id}")

assert_equal "投稿詳細のタイトル" "はじめての投稿" "$(echo "$response" | jq -r '.body.title')"
assert_equal "投稿詳細の本文" "ここに本文を書く" "$(echo "$response" | jq -r '.body.body')"
