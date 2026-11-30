# スキーマの事例

## 項目は、ほかの要素でも使える形まで抽象化し、区別が消えるところまではしない

```json
{
  "type": "linuc-topic",
  "title": "2.06.2 Docker コンテナとコンテナイメージの管理",
  "importance": 3,
  "summary": [
    "- Docker コンテナを実行できる。"
  ],
  "details": [
    "- Docker コンテナに接続してプロセスを実行する。",
    "  - docker attach, docker exec"
  ]
}
```

見出しは `title`、入れ子の文章はアウトラインの `lines` と、ほかの要素にもある形で持つ。形が広く使えると、読み書きの仕方が要素をまたいでそろい、新しい要素も既存の形の組み合わせで作れる。その要素に固有なのは、重要度や、概要と詳細の区別のような、形では表せない意味だけになる。

```json
{
  "type": "linuc-topic",
  "number": "2.06.2",
  "name": "Docker コンテナとコンテナイメージの管理",
  "importance": 3,
  "summary": [
    "Docker コンテナを実行できる。"
  ],
  "details": [
    {
      "description": "Docker コンテナに接続してプロセスを実行する。",
      "keywords": ["docker attach", "docker exec"]
    }
  ]
}
```

目の前のスライドに合わせて項目を特殊化すると、その要素でしか使えない形が増える。番号と名前、説明と用語という分け方はこの出題範囲の見た目に合わせたもので、見出しや入れ子というほかの要素と同じ中身を別の形で持つことになる。入れ子も一段に固定され、深い階層が出てきたときに書けない。

```json
{
  "type": "text",
  "lines": [
    "2.06.2 Docker コンテナとコンテナイメージの管理",
    "重要度: 3",
    "Docker コンテナを実行できる。",
    "Docker コンテナに接続してプロセスを実行する。",
    "docker attach, docker exec"
  ]
}
```

反対に、すべてを文章とみなすところまで抽象化すると、見出し・重要度・概要・詳細の区別が消える。形は一つで済むが、読む側がどの行が何かを見分けられず、項目を持たせた意味がなくなる。

## 吹き出しは装飾として扱い、中の文章だけを持つ

```json
[
  {
    "type": "terminal-transcript",
    "lines": ["ubuntu@kubeonubu:~$ kubectl run nginx001 --image=nginx:latest --port=80"]
  },
  {
    "type": "text",
    "lines": ["docker でのコンテナ起動と同じような操作"]
  }
]
```

吹き出しの形は、強調の枠や色と同じく見せ方である。伝えている内容は中の文章にあり、文章の要素で持てば足りる。

```json
[
  {
    "type": "terminal-transcript",
    "lines": ["ubuntu@kubeonubu:~$ kubectl run nginx001 --image=nginx:latest --port=80"]
  },
  {
    "type": "callout",
    "lines": ["docker でのコンテナ起動と同じような操作"]
  }
]
```

見せ方ごとに要素の種類を作ると、同じ文章が見た目の違いだけで別の形になる。読む側は種類が違っても同じ文章として扱うことになり、種類を分けた意味がない。

## 説明は一語にし、欲しくなったら足す

```json
{
  "level": {
    "type": "integer",
    "description": "レベルの番号"
  }
}
```

委譲レベルのスキーマを作るとき、最初は各項目に一文の説明と examples を添えていた。読み手がスキーマだけで意味を取れるようにという意図だったが、「もっと切り詰めて。欲しくなったら後で足す」と判断された。説明は項目が何かを示す一語で足り、句点も付けない。

```json
{
  "level": {
    "type": "integer",
    "description": "レベルの番号。小さいほど委譲する側に決定権が残り、大きいほど受ける側に委ねられる。",
    "examples": [
      6
    ]
  }
}
```

作った時点で必要かどうか分からない説明を先回りして書くと、読む量が増える割に、どの説明が実際に読み違いを防いだのかが分からない。足りなくて困ったときに、困った分だけ足す。

## 構造の定義以外の機能は使わない

```json
{
  "type": "object",
  "properties": {
    "level": {
      "type": "integer"
    }
  }
}
```

同じスキーマで、level に minimum と maximum、オブジェクトに required と additionalProperties を付けていた。JSON Schema が用意する検証の機能を素直に使った形だったが、「構造の定義としての機能以外は使わない」と判断された。残すのは type と properties、それに title と description だけになる。

```json
{
  "type": "object",
  "additionalProperties": false,
  "required": ["level"],
  "properties": {
    "level": {
      "type": "integer",
      "minimum": 1,
      "maximum": 7
    }
  }
}
```

スキーマの役目は、その JSON がどんな形をしているかを示すことにある。値の範囲や項目の必須、余分な項目の禁止は形ではなく制約で、それを混ぜるとスキーマを読む目的が「形を知る」と「通るかを知る」の二つに割れる。

## 従うスキーマはファイル名で示す

```text
wiki/delegation/schemas/concept.json
wiki/delegation/concepts/delegation-level.json
```

概念の JSON に `"$schema": "./concept.schema.json"` を持たせ、スキーマ側にも `$schema` の項目を定義していた。実体から従うスキーマを辿れるようにという意図だったが、「schema はファイル名に移動しよう」と判断された。実体は `<名前>.<種類>.json`、スキーマは `<種類>.schema.json` とし、本文には中身だけを書く。

```json
{
  "$schema": "./concept.schema.json",
  "name": "Delegation Level",
  "description": "決定 1 つずつに割り当てる 7 段階の委譲レベル"
}
```

従うスキーマは実体の中身ではなく、実体の種類の話である。本文に持たせると、すべてのスキーマに `$schema` の定義が要り、実体を移すたびに相対パスを直すことになる。ファイル名に種類があれば、検証する側は名前の組で対応を引ける。
