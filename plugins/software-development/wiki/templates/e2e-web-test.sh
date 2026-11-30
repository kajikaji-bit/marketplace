#!/usr/bin/env bash
set -euo pipefail

# 画面が呼ぶ接続先と、画面を配る接続先は環境変数で上書きできるようにする
# 変数名はサービス名を大文字のスネークケースにして _URL を付ける。呼ぶサービスが複数あるときは、この行をサービスの数だけ並べる
#
# 例:
#   BLOG_API_URL="${BLOG_API_URL:-http://localhost:3000}"
#   BLOG_WEB_URL="${BLOG_WEB_URL:-http://localhost:8080}"
{接続先の変数名}="${{接続先の変数名}:-{ベース URL}}"

# DB へ繋ぐときは、接続情報をスクリプトへ書かず、~/.pg_service.conf のサービス名で渡す
# 変数名はサービス名を大文字のスネークケースにして _DB_SERVICE を付ける。DB を使わないときは消す
#
# 例:
#   BLOG_DB_SERVICE="${BLOG_DB_SERVICE:-blog}"
{DB サービスの変数名}="${{DB サービスの変数名}:-{サービス名}}"

# assert_equal と parse_result はこのまま写す
# テストケースごとに変えるのは、下のアクションと期待値だけにする
assert_equal() {
  if [ "$2" = "$3" ]; then
    echo "ok  $1"
  else
    echo "NG  $1: 期待する値 '$2'、実際の値 '$3'"
    exit 1
  fi
}

parse_result() {
  case $1 in
    playwright)
      awk '/^### / { section = $0; if (section == "### Error") error = 1; next }
        section == "### Result" { print }
        section == "### Error" { print > "/dev/stderr" }
        END { exit error }'
      ;;
    *)
      echo "usage: parse_result playwright < output" >&2
      return 1
      ;;
  esac
}


# 前提は、テストケース詳細の前提ごとに一つ書き、依存先のクライアントで直接確かめる。API と画面は curl、DB は psql を使う
# 満たさなければ、テスト対象の失敗と区別できるように前提の名前を NG に出して終了する
#
# 例:
#   # 前提: API, DB, Web 画面のサーバーが起動している
#   if ! curl -s -o /dev/null "$BLOG_WEB_URL/posts"; then
#     echo "NG  Web 画面のサーバーが起動していない: $BLOG_WEB_URL"
#     exit 1
#   fi
# 前提: {前提}
if ! {前提を確かめるコマンド}; then
  echo "NG  {満たしていない前提}: {確かめた接続先}"
  exit 1
fi

# 開いたブラウザーは、成否にかかわらず終了時に閉じる
trap 'playwright-cli close >/dev/null 2>&1 || true' EXIT


# アクションと期待値の組を、テストケース詳細の手順の数だけ空行 2 つで区切って並べる
# 最初の手順でブラウザーを開き、画面が呼ぶ接続先は開く URL のクエリーで渡す
# 画面の操作は playwright-cli のコマンドを利用者が操作する順に並べ、出力は実行の記録として標準エラー出力へ流す
# 操作が失敗すると playwright-cli が 0 以外で終わり、set -e で止まるので、操作の成功は確かめない
#
# 例:
#   # 1. Web 画面で投稿一覧を取得する
#   playwright-cli open --browser=chromium "${BLOG_WEB_URL}/posts?api=${BLOG_API_URL}" >&2
#
#   # 2. Web 画面で記事を投稿する
#   playwright-cli click "text=新規投稿" >&2
#   playwright-cli fill "input[name=title]" "はじめての投稿" >&2
# {手順の番号}. {アクションの説明}
playwright-cli {操作} {操作の引数} >&2

# 期待値はテストケース詳細の期待値ごとに一つ書き、確かめる値の説明、期待する値、実際の値の順で渡す
# 実際の値は、playwright-cli eval で要素から一つ取り出し、parse_result で ### Result を取り出してから jq で読む
# 後の手順で使い回す値だけに名前を付け、次のアクションの引数へ渡す
#
# 例:
#   result=$(playwright-cli eval "el => el.children.length" "#posts" | parse_result playwright)
#   assert_equal "投稿の件数" "1" "$(jq -r '.' <<<"$result")"
#
#   result=$(playwright-cli eval "el => el.textContent" "#posts li:first-child a" | parse_result playwright)
#   post_title=$(jq -r '.' <<<"$result")
#   assert_equal "投稿一覧の 1 件目のタイトル" "はじめての投稿" "$post_title"
#
#   playwright-cli click "#posts a >> text=${post_title}" >&2
result=$(playwright-cli eval "{要素から値を返す関数}" "{要素のセレクター}" | parse_result playwright)
assert_equal "{確かめる値の説明}" "{期待する値}" "$(jq -r '{jq のフィルター}' <<<"$result")"
