---
name: create-skill
description: Agent Skillの本文を型に合うテンプレートから作る。「スキルを作って」「skill化して」と言われたときに使う。
---

# Create Skill

Skill本文は手順型テンプレートに従い、`.agents/skills/<skill-name>/SKILL.md`へ書く。

- 手順型: `references/procedure-type.template.md`

1. テンプレートを読み、プレースホルダを埋める。
2. コメントを消し、Skill本文を書き出す。

記入式の成果物テンプレートだけが欲しいときは、このスキルではなく `write-template` を使い、`wiki/<ドメイン>/<name>.template.md` へ置く。Workflow のステップでは `read` でそのパスを指定する。テンプレートを抱えるだけの薄いスキルは作らない。
