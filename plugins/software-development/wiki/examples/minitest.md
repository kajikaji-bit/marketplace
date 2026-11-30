# Minitest の事例

## テスト名には保証する振る舞いを書く

テスト名は、利用者の目的や業務で守る約束にとって重要な振る舞いを表す。条件や結果は、その振る舞いを区別するために必要な場合に含める。

タスクの作成を保証するケースは `test_create_a_task` とする。`test_create` だけでは、何を作成する約束なのかが読み取れない。

## ケースの準備は各ケースに書く

ケースの準備をそのケースに書くと、条件・操作・期待値をその場で読み、他のケースの前提を変えずに修正できる。準備が重複しても、この独立性を優先する。

```ruby
require 'fileutils'
require 'minitest/autorun'
require 'tmpdir'
require_relative '../../lib/agentic_runtime/catalog'
require_relative '../../lib/agentic_runtime/task/task'

class TestTask < Minitest::Test
  def test_create_a_task
    Dir.mktmpdir do |project|
      workflows = File.join(project, '.agents', 'workflows')
      FileUtils.mkdir_p(workflows)
      File.write(File.join(workflows, 'review.yaml'), <<~YAML)
        name: review
        steps:
          - name: 01-inspect
            description: 変更点を確認する
      YAML
      workflow = AgenticRuntime::Catalog.new(root: project).find('review')

      task = AgenticRuntime::Task::Task.create(name: 'example', goal: '変更を確認する', workflow: workflow)

      assert_equal 'example', task.name
      assert_equal 'created', task.progress.task_status
    end
  end
end
```

ケース固有の準備を共通ヘルパーへ隠すと、前提の理解に別の場所を読む必要があり、一つのケースに合わせた初期値の変更が他のケースにも波及する。テストクラスのコンストラクタや setup に準備を集めた場合も同じ問題がある。対象オブジェクトをケース内で生成すること自体を避ける原則ではない。

```ruby
class TestTask < Minitest::Test
  def test_create_a_task
    Dir.mktmpdir do |project|
      task = create_task(project)

      assert_equal 'example', task.name
      assert_equal 'created', task.progress.task_status
    end
  end

  private

  def create_task(project)
    workflows = File.join(project, '.agents', 'workflows')
    FileUtils.mkdir_p(workflows)
    File.write(File.join(workflows, 'review.yaml'), <<~YAML)
      name: review
      steps:
        - name: 01-inspect
          description: 変更点を確認する
    YAML
    workflow = AgenticRuntime::Catalog.new(root: project).find('review')
    AgenticRuntime::Task::Task.create(name: 'example', goal: '変更を確認する', workflow: workflow)
  end
end
```

## 保証する振る舞いに必要な最小限のデータを用意する

データの数や種類は、保証する振る舞いを確かめるために必要な範囲に絞る。結果に関係しない条件を増やすと、何を確かめるケースなのかが読み取りにくくなり、準備を変更する負担も増える。

全てのステップを完了した後のクローズを確かめるなら、1ステップのワークフローを使う。

```yaml
name: review
steps:
  - name: 01-inspect
    description: 変更点を確認する
```

次のステップへ順に進むことを確かめるなら、2ステップを用意する。前提を削ることで保証したい違いが失われる場合は、その前提を残す。

```yaml
name: review
steps:
  - name: 01-inspect
    description: 変更点を確認する
  - name: 02-summarize
    description: 確認結果をまとめる
```

## 使用するファイルを明示して読み込む

依存するファイルを列挙すると、テストが何を使うかが分かり、必要なファイルの不足も読み込み時に検出できる。

```ruby
require_relative '../../lib/agentic_runtime/task/task'
require_relative '../../lib/agentic_runtime/catalog'
```

ディレクトリ内のファイルを一括で読み込むと、依存先がコードから分からなくなり、無関係なファイルの追加や読み込み順にもテストが影響される。

```ruby
Dir[File.expand_path('../../lib/**/*.rb', __dir__)].sort.each { |path| require path }
```

## 協調先が組み立てた値は、対象の責務の範囲だけを確かめる

StepDirectory が保存したワークフローから指示を取得することを保証するなら、承認が必要なステップの指示に「承認を依頼する」節があることまでを確かめる。

```ruby
directive = directory.directive

assert_includes directive.body, '## 承認を依頼する'
```

節の文言や完了コマンドに付く引数は、指示を組み立てる Directive の責務である。取得のケースでそこまで確かめると、文言を直すたびに取得のケースも壊れ、どちらの責務が失敗したのか読み取れなくなる。

```ruby
directive = directory.directive

assert_includes directive.body, "## 承認を依頼する\nこのステップの完了には承認が必要。ユーザーへ承認を求め、ターンを終了する。"
assert_includes directive.body, "steering step complete example 01-inspect --approval-evidence '<承認者本人の発言>'"
```

取得のケースでは、正しい対象から取得できたと区別できる目印だけを見る。協調先の組み立ての詳細は、その協調先のケースか公開入口からの確認で保証する。

## 2 行以上の文字列はヒアドキュメントで書く

ファイルへ書く内容が 2 行以上になるときは、`"\n"` を並べた 1 行の文字列ではなくヒアドキュメントで書く。読み手がファイルの中身をそのままの形で読め、行の追加や修正も差分で追える。

```ruby
File.write(reviewer, <<~MARKDOWN)
  ---
  name: reviewer
  description: 公開前の確認を担う
  ---
  変更点ごとに公開してよい理由を書く
MARKDOWN
```

1 行に `"\n"` で詰めると、frontmatter と本文の区切りや行数を目で数える必要がある。

```ruby
File.write(reviewer, "---\nname: reviewer\ndescription: 公開前の確認を担う\n---\n変更点ごとに公開してよい理由を書く\n")
```

## 固定のパスは 1 つの文字列に繋げる

`File.join` の引数のうち固定の文字列が 2 つ以上続くときは、`/` で繋いだ 1 つの文字列にする。パスが 1 つの文字列として読め、実際のファイルの場所と同じ形で探せる。

```ruby
workflows = File.join(project, '.agents/workflows')

refute_includes directive.body, File.join(project, 'workspace/example/01-inspect/notes.md')
```

区切りごとに引数を分けると、1 つのパスを組み立て直しながら読むことになり、引数の数だけ長くなる。

```ruby
workflows = File.join(project, '.agents', 'workflows')

refute_includes directive.body, File.join(project, 'workspace', 'example', '01-inspect', 'notes.md')
```

## 経緯を知らないと意図が分からない期待値は、確かめたら消す

保存形式の廃止のように、以前の実装の名残が無いことを確かめる期待値は、実装が変わって通ったら消す。残しておくと、廃止の経緯を知らない読み手には何を保証しているのか分からず、ケースが守る振る舞いもぼやける。

```ruby
saved = AgenticRuntime::Workspace.new(root: project).find('example')
completed_step = saved.plan.steps.find { |step| step.name == '01-inspect' }
assert_equal 'completed', completed_step.status
assert_nil saved.progress.current_step_name
assert_equal '02-summarize', saved.progress.next_step_name
```

ステップの状態を steps.json からログへ移した実装が通ったあとも、廃止した steps.json が無いという期待値を残すと、読み手はその名前が何だったのかを過去の計画まで遡らないと理解できない。

```ruby
assert_equal '02-summarize', saved.progress.next_step_name
refute_path_exists File.join(project, 'workspace/example/steps.json')
```

廃止を確かめるのは、実装を変えるサイクルの Red と Green の間だけでよい。通った時点で消し、テストにはそのときの振る舞いだけを残す。
