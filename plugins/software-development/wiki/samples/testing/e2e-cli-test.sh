#!/usr/bin/env bash
set -euo pipefail

export BLOG_API_URL="${BLOG_API_URL:-http://localhost:3000}"
BLOG_DB_SERVICE="${BLOG_DB_SERVICE:-blog}"
BLOG_CLI="${BLOG_CLI:-$(dirname "$0")/../cli/blog}"

run_cli() {
  jq -c -n '{command: $ARGS.positional}' --args -- "$@" >&2

  local output exit_status=0
  output=$("$BLOG_CLI" "$@") || exit_status=$?

  local result
  result=$(jq -c -n \
    --argjson exit_status "$exit_status" \
    --argjson output "${output:-null}" \
    '{exit_status: $exit_status, output: $output}')

  echo "$result" | jq -c '{result: .}' >&2
  echo "$result"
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
result=$(run_cli index)

assert_equal "投稿の件数" "0" "$(echo "$result" | jq -r '.output | length')"


# 2. 記事を投稿する
result=$(run_cli create --title "はじめての投稿" --body "ここに本文を書く")

assert_equal "記事を投稿する終了ステータス" "0" "$(echo "$result" | jq -r '.exit_status')"


# 3. 投稿一覧を取得する
result=$(run_cli index)

assert_equal "投稿の件数" "1" "$(echo "$result" | jq -r '.output | length')"
assert_equal "投稿一覧の 1 件目のタイトル" "はじめての投稿" "$(echo "$result" | jq -r '.output[0].title')"

post_id=$(echo "$result" | jq -r '.output[0].id')


# 4. 投稿詳細を取得する
result=$(run_cli show "$post_id")

assert_equal "投稿詳細のタイトル" "はじめての投稿" "$(echo "$result" | jq -r '.output.title')"
assert_equal "投稿詳細の本文" "ここに本文を書く" "$(echo "$result" | jq -r '.output.body')"
