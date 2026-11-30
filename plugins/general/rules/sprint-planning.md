---
name: sprint-planning
read:
  - wiki/general/glossary/asset.md
  - wiki/general/templates/goal.md
  - wiki/agentic-runtime-development/templates/workflow.yaml
  - wiki/agentic-core/concepts/standard-approach-bias.md
---

- 目的を定める、目標を設定する、取り組み方を示すの 3 つのうち、いま必要な 1 つだけを行う
  - 目的を定めるときは、達成したい状態と対象範囲を合意して goal.md に書く
  - 目標を設定するときは、目的に向けてステップを追加・変更・削除する
    - 先のことまで無理に決めずいま見通せるところまでを決める
    - ステップは定型の工程を当てはめずこの課題に合わせて考える
      - ゴールから逆にたどって、その手前に何が揃っている必要があるかを考える
      - いま手元にあるものから、何を確かめれば次が見えるかを考える
  - 取り組み方を示すときは、取り組む目標についてルールやスキルなどステップで指定するアセットを具体化する
- 一つ終えたあとに続けて別の一つを行うときや、先で計画を見直したい地点があるときは、そこに次の planning ステップを置く
- planning ステップを置くときは、`rules` に `sprint-planning` を付け、`description` には三つのうちどれを行うかを書く
