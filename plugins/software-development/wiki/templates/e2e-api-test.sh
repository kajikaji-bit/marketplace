#!/usr/bin/env bash
set -euo pipefail

# 接続先は環境変数で上書きできるようにする。変数名はサービス名を大文字のスネークケースにして _URL を付ける
# 呼ぶサービスが複数あるときは、この行をサービスの数だけ並べる
#
# 例:
#   BLOG_API_URL="${BLOG_API_URL:-http://localhost:3000}"
{接続先の変数名}="${{接続先の変数名}:-{ベース URL}}"

# DB へ繋ぐときは、接続情報をスクリプトへ書かず、~/.pg_service.conf のサービス名で渡す
# 変数名はサービス名を大文字のスネークケースにして _DB_SERVICE を付ける。DB を使わないときは消す
#
# 例:
#   BLOG_DB_SERVICE="${BLOG_DB_SERVICE:-blog}"
{DB サービスの変数名}="${{DB サービスの変数名}:-{サービス名}}"

# call_api と assert_equal はこのまま写す。テストケースごとに変えるのは、下のアクションと期待値だけにする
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


# 前提は、テストケース詳細の前提ごとに一つ書き、依存先のクライアントで直接確かめる。API は curl、DB は psql を使う
# 満たさなければ、テスト対象の失敗と区別できるように前提の名前を NG に出して終了する
#
# 例:
#   # 前提: API, DB が起動している
#   if ! curl -s -o /dev/null "$BLOG_API_URL/posts"; then
#     echo "NG  API のサーバーが起動していない: $BLOG_API_URL"
#     exit 1
#   fi
#
#   if ! psql "service=${BLOG_DB_SERVICE}" -v ON_ERROR_STOP=1 -q -c 'SELECT 1' >/dev/null; then
#     echo "NG  DB に繋がらない: service=${BLOG_DB_SERVICE}"
#     exit 1
#   fi
# 前提: {前提}
if ! {前提を確かめるコマンド}; then
  echo "NG  {満たしていない前提}: {確かめた接続先}"
  exit 1
fi


# アクションと期待値の組を、テストケース詳細の手順の数だけ空行 2 つで区切って並べる
# ヘッダーが要るときは -H、リクエストの本文が要るときは -d を、この呼び出しへ並べる
#
# 例:
#   # 2. 記事を投稿する
#   response=$(call_api POST "${BLOG_API_URL}/posts" \
#     -H 'Content-Type: application/json' \
#     -d "$(cat <<'JSON'
#   {
#     "title": "はじめての投稿",
#     "body": "ここに本文を書く"
#   }
#   JSON
#   )")
# {手順の番号}. {アクションの説明}
response=$(call_api {メソッド} "${{接続先の変数名}}{パス}")

# 期待値はテストケース詳細の期待値ごとに一つ書き、確かめる値の説明、期待する値、実際の値の順で渡す
# 実際の値は、直前のアクションが返した response から jq で取り出す。ステータスコードは .status、レスポンスの本文は .body にある
#
# 例:
#   assert_equal "投稿の件数" "1" "$(echo "$response" | jq -r '.body | length')"
assert_equal "{確かめる値の説明}" "{期待する値}" "$(echo "$response" | jq -r '{jq のフィルター}')"
