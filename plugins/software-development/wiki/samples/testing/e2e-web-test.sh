#!/usr/bin/env bash
set -euo pipefail

BLOG_API_URL="${BLOG_API_URL:-http://localhost:3000}"
BLOG_WEB_URL="${BLOG_WEB_URL:-http://localhost:8080}"
BLOG_DB_SERVICE="${BLOG_DB_SERVICE:-blog}"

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


# 前提: API, DB, Web 画面のサーバーが起動している
if ! curl -s -o /dev/null "$BLOG_API_URL/posts"; then
  echo "NG  API のサーバーが起動していない: $BLOG_API_URL"
  exit 1
fi

if ! psql "service=${BLOG_DB_SERVICE}" -v ON_ERROR_STOP=1 -q -c 'SELECT 1' >/dev/null; then
  echo "NG  DB に繋がらない: service=${BLOG_DB_SERVICE}"
  exit 1
fi

if ! curl -s -o /dev/null "$BLOG_WEB_URL/posts"; then
  echo "NG  Web 画面のサーバーが起動していない: $BLOG_WEB_URL"
  exit 1
fi

trap 'playwright-cli close >/dev/null 2>&1 || true' EXIT


# 1. Web 画面で投稿一覧を取得する
playwright-cli open --browser=chromium "${BLOG_WEB_URL}/posts?api=${BLOG_API_URL}" >&2

result=$(playwright-cli eval "el => el.children.length" "#posts" | parse_result playwright)
assert_equal "投稿の件数" "0" "$(jq -r '.' <<<"$result")"


# 2. Web 画面で記事を投稿する
playwright-cli click "text=新規投稿" >&2
playwright-cli fill "input[name=title]" "はじめての投稿" >&2
playwright-cli fill "textarea[name=body]" "Web 画面から本文を書く" >&2
playwright-cli click "button[type=submit]" >&2


# 3. Web 画面で投稿一覧を取得する
playwright-cli click "text=投稿一覧" >&2

result=$(playwright-cli eval "el => el.children.length" "#posts" | parse_result playwright)
assert_equal "投稿の件数" "1" "$(jq -r '.' <<<"$result")"

result=$(playwright-cli eval "el => el.textContent" "#posts li:first-child a" | parse_result playwright)
post_title=$(jq -r '.' <<<"$result")
assert_equal "投稿一覧の 1 件目のタイトル" "はじめての投稿" "$post_title"


# 4. 投稿一覧の投稿から辿って閲覧する
playwright-cli click "#posts a >> text=${post_title}" >&2

result=$(playwright-cli eval "el => el.textContent" "#title" | parse_result playwright)
assert_equal "投稿詳細のタイトル" "はじめての投稿" "$(jq -r '.' <<<"$result")"

result=$(playwright-cli eval "el => el.textContent" "#body" | parse_result playwright)
assert_equal "投稿詳細の本文" "Web 画面から本文を書く" "$(jq -r '.' <<<"$result")"
