# E2E テストの事例

## 接続先もヘッダーも呼ぶ側から渡す

```bash
response=$(call_api POST "${BLOG_API_URL}/posts" \
  -H 'Content-Type: application/json' \
  -d "$request_body")
```

API を呼ぶ関数は、受け取ったメソッド・URL・オプションをそのまま curl へ渡す。API キーが要るサービスは `-H` を足し、別のサーバーは URL を変えるだけで呼べる。呼び先の違いを呼ぶ側に置くと、関数は呼び先が増えても変わらない。

```bash
BLOG_API_URL="${BLOG_API_URL:-http://localhost:3000}"
BLOG_API_HEADERS=(-H 'Content-Type: application/json')

call_api() {
  local service=$1 method=$2 path=$3
  local -n base_url="${service}_URL" headers="${service}_HEADERS"
```

サービス名から接続先とヘッダーを引くと、関数が呼び先の持ち方まで決めることになる。呼ぶ側は関数が用意した変数の形に合わせて書くしかなく、その形で表せないものは渡せない。

## 取得の操作ではステータスコードを確かめない

```bash
# 1. 投稿一覧を取得する
response=$(call_api GET "${BLOG_API_URL}/posts")

assert_equal "投稿の件数" "0" "$(echo "$response" | jq -r '.body | length')"
```

操作が保証することだけを確かめる。取得は返す内容で結果が読み取れるので、ステータスコードを重ねて確かめると、同じ保証を二か所で確かめることになる。作成のように、受け付けられたことがステータスコードでしか分からない操作では確かめる。

## 一度しか使わない値には名前を付けない

```bash
assert_equal "投稿詳細のタイトル" "はじめての投稿" "$(echo "$response" | jq -r '.body.title')"
```

名前を付けるのは、後の手順で使い回す値だけにする。次の行で使うだけの名前は、読む側にこの先で使われると思わせる。

## 判定は標準出力へ、実行の記録は標準エラー出力へ出す

```bash
jq -c -n --arg method "$method" --arg url "$url" --argjson body "$request_body" \
  '{request: {method: $method, url: $url, body: $body}}' >&2
```

標準出力を判定だけにすると、実行した人はそのまま成否を読める。失敗したときに要る、何を送って何が返ったかは標準エラー出力の記録から追える。記録を 1 行 1 件の JSON で出すのは、後から機械で絞り込めるようにするためである。

## コメントは手順の区切りだけに書く

```bash
# 3. 投稿一覧を取得する
response=$(call_api GET "${BLOG_API_URL}/posts")
```

手順の番号と説明は、テストケース詳細のどの手順かを示す。コードを読めば分かることは書かない。
