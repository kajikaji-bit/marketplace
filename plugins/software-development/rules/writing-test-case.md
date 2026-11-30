---
name: writing-test-case
read:
  - wiki/software-development/glossary.md
  - wiki/software-development/templates/test-cases.md
  - wiki/software-development/samples/testing/test-case.md
checks:
  - uses-glossary
  - writing-policy
  - follows-template
---

- 「〜できる」「〜できない」を基本に、保証する振る舞いを書く。
- ドメインにおける重要性、次に業務でイベントが起きる順で並べる。
- 必要な条件・操作・結果が読み取れるように書く。
- 自明な条件は省略して操作と結果だけにしてよい。
- 操作から結果が明らかな場合は結果も省略してよい。
