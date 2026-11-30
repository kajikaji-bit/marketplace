---
name: general
using:
  - collaborate-with-human
  - sharing-glossary
read:
  - wiki/general/templates/task.md
checks:
  - writing-policy
  - uses-glossary
  - follows-template
  - task-resumable
---

- 承認を依頼するときは diff の提示とレビューコメントの監視を行う
- 他リポジトリの worktree はワークスペースの `worktrees/<リポジトリ名>` に作成すること
- ターンを終えるときは作業ディレクトリをプロジェクトの root に置いたままにする。他のディレクトリで実行するコマンドは絶対パスか `git -C` で指定する
- ステップを完了する前に、ワークスペースの `task.md` をテンプレートに従って更新する
- 進行中のステップがあるワークスペースの変更は、そのステップが完了するまでコミットしない
