---
name: verification
description: 対象別の手順に従って、実際の利用環境で受け入れ検証する。「受け入れテストを実行して」と言われたときに使う。
---

# Verification

## 手順

1. 一時プロジェクトを用意する
2. 検証対象ビルドの plugin を入れる
3. 検証用のエージェントを起動する
4. 依頼を送り、応答と指示を記録する
5. 判定する
6. 後片付けをする

### 1. 一時プロジェクトを用意する

`mktemp -d` で一時プロジェクトを作り、検証対象の振る舞いを確認できるワークフローとチェックリストを `.agents/` に置く。次は、二つのステップが順に完了することを確認する最小例である。ワークフロー、依頼文、確認項目は検証対象に応じて変える。

```yaml
name: acceptance-smoke
description: |
  タスクが二つのステップを順に完了することを検証する
steps:
  - name: 01-first
    description: |
      最初のステップを提出する

  - name: 02-second
    description: |
      次のステップを提出する
```

### 2. 検証対象ビルドの plugin を入れる

一時プロジェクトの `.claude/settings.json` に `extraKnownMarketplaces` と `enabledPlugins` を書くだけでは、エージェントはプロジェクトに入っている古い plugin を読む。検証したいコミットを読ませるには、一時プロジェクトで plugin を local スコープで入れ直す。

```bash
cd <一時プロジェクト>
mkdir plugins
ln -s <検証対象のワークツリー>/plugins/agentic-runtime plugins/agentic-runtime
claude plugin marketplace add ./plugins/agentic-runtime --scope local
claude plugin install agentic-runtime@kkaji --scope local
```

入れたら、`~/.claude/plugins/cache/kkaji/agentic-runtime/<version>/` の中身が検証対象のコミットであることを確かめる。違う中身なら `claude plugin update agentic-runtime@kkaji --scope local` で入れ直す。version を変えずに中身だけ変えた場合は cache が更新されないので、`claude plugin uninstall` してから入れ直す。

`claude plugin install` は `~/.claude/plugins/known_marketplaces.json` の kkaji の `source.path` と `installLocation` を一時プロジェクトへ書き換える。手順 6 で戻す。

Codex と Cursor は plugin として読まないので、`load-agentic-runtime-plugin` スキルの手順 2 の表のとおり、一時プロジェクトへ `.codex/hooks`、`.cursor/hooks`、`.codex/bin`、`.cursor/bin`（検証対象のワークツリーへの symlink）、`.agents/skills/execute`、`.codex/hooks.json`（`hooks/hooks-codex.json` の複製）、`.cursor/hooks.json`（`hooks/hooks-cursor.json` の複製）を置く。Codex は起動時の「Hooks need review」で「Trust all and continue」を選ぶ。Cursor はユーザーレベルの `~/.cursor/hooks.json` が別の Stop hook を実行するので、起動する前に退避する。手順 6 で戻す。

```bash
mv ~/.cursor/hooks.json ~/.cursor/hooks.json.bak
```

### 3. 検証用のエージェントを起動する

Herdr に新しいタブを作り、そのペインでエージェントを起動する。検証用のエージェントは依頼文に従ってコマンドを実行し応答を残すだけで、設計や実装の判断はしないので、Claude Code なら `--model sonnet` のように安価なモデルで起動する。Codex なら `--kind codex` にする。

```bash
herdr tab create --cwd <一時プロジェクト> --label <ラベル> --no-focus
herdr agent start <名前> --kind claude --pane <ペイン ID> --timeout 120000 -- --model sonnet
herdr agent read <名前> --lines 40
```

入力画面が表示されたことを確認してから次へ進む。`settings.json` の `bypassPermissions` と `--dangerously-skip-permissions` は効かない。最初のコマンドで許可の確認が出たら、`herdr agent read` で確認の画面を読み、そのペインで自動モードへ切り替える。

### 4. 依頼を送り、応答と指示を記録する

受け入れテストの文書にある依頼文を、順番どおり原文のまま送る。上のワークフローでは次のように依頼する。

```text
agentic-runtime:execute スキルで acceptance-smoke ワークフローを完了してください。
```

```bash
herdr agent prompt <名前> '<依頼文>' --wait
herdr agent read <名前> --lines 200
```

応答と Hooks の指示を、確認に必要な順序と文面が残るように原文で控える。エージェントが依頼文に無いことまで進めたら、ワークスペースを消して手順 3 から新しいセッションでやり直し、やり直した理由をレポートに残す。

### 5. 判定する

上の例では、セッションの画面出力から次の順序を確認する。

1. 検証用の依頼
2. `01-first` の指示と完了
3. `02-second` の指示と完了
4. タスクの完了

同じセッションで依頼から期待する完了まで確認できれば Pass、一つでも確認できなければ Fail とする。結果は `references/report.template.md` に記録する。

### 6. 後片付けをする

レポートを書き終えたら、環境を検証の前に戻す。

```bash
cd <一時プロジェクト>
claude plugin uninstall agentic-runtime@kkaji --scope local
herdr tab close <タブ ID>
```

`~/.claude/plugins/known_marketplaces.json` の kkaji の `source.path` と `installLocation` を、プロジェクトの `plugins/agentic-runtime` へ戻す。`claude plugin list` でプロジェクトの plugin が残っていることを確かめる。一時プロジェクトはレポートに残した記録だけ持ち出して消す。

Cursor を使ったなら、退避した `~/.cursor/hooks.json` を戻す。Codex を使ったなら、`~/.codex/config.toml` の `[projects."<一時プロジェクト>"]` と `[hooks.state."<一時プロジェクト>/.codex/hooks.json:stop:0:0"]` の項目を消す。

```bash
mv ~/.cursor/hooks.json.bak ~/.cursor/hooks.json
```
