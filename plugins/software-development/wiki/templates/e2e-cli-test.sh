#!/usr/bin/env bash
set -euo pipefail

# CLI が呼ぶ接続先は環境変数で上書きできるようにし、CLI へ渡すために export する
# 変数名はサービス名を大文字のスネークケースにして _URL を付ける。呼ぶサービスが複数あるときは、この行をサービスの数だけ並べる
#
# 例:
#   export BLOG_API_URL="${BLOG_API_URL:-http://localhost:3000}"
export {接続先の変数名}="${{接続先の変数名}:-{ベース URL}}"

# DB へ繋ぐときは、接続情報をスクリプトへ書かず、~/.pg_service.conf のサービス名で渡す
# 変数名はサービス名を大文字のスネークケースにして _DB_SERVICE を付ける。DB を使わないときは消す
#
# 例:
#   BLOG_DB_SERVICE="${BLOG_DB_SERVICE:-blog}"
{DB サービスの変数名}="${{DB サービスの変数名}:-{サービス名}}"

# 実行する CLI は、このスクリプトからの相対パスを既定にし、環境変数で差し替えられるようにする
#
# 例:
#   BLOG_CLI="${BLOG_CLI:-$(dirname "$0")/../cli/blog}"
{CLI の変数名}="${{CLI の変数名}:-$(dirname "$0")/{CLI への相対パス}}"

# run_cli と assert_equal はこのまま写す。写すときは {CLI の変数名} だけを置き換える
# テストケースごとに変えるのは、下のアクションと期待値だけにする
run_cli() {
  jq -c -n '{command: $ARGS.positional}' --args -- "$@" >&2

  local output exit_status=0
  output=$("${CLI の変数名}" "$@") || exit_status=$?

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
# CLI のサブコマンドと引数は、利用者が打つとおりに run_cli へ並べる
#
# 例:
#   # 2. 記事を投稿する
#   result=$(run_cli create --title "はじめての投稿" --body "ここに本文を書く")
# {手順の番号}. {アクションの説明}
result=$(run_cli {サブコマンド} {引数})

# 期待値はテストケース詳細の期待値ごとに一つ書き、確かめる値の説明、期待する値、実際の値の順で渡す
# 実際の値は、直前のアクションが返した result から jq で取り出す。終了ステータスは .exit_status、標準出力の JSON は .output にある
#
# 例:
#   assert_equal "投稿の件数" "1" "$(echo "$result" | jq -r '.output | length')"
assert_equal "{確かめる値の説明}" "{期待する値}" "$(echo "$result" | jq -r '{jq のフィルター}')"
