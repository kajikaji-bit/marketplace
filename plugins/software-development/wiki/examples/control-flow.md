# 条件分岐の事例

## 条件がそのまま読めるなら、比較結果に別名を付けない

```ruby
if decision == :done
  task.close
end
```

短い条件から意味を読み取れるなら、条件を直接書く。比較結果に別名を付けると、読み手は変数の定義へ戻って意味を確かめる必要がある。

```ruby
closing = decision == :done
if closing
  task.close
end
```

複雑な条件に業務上の意味を与える場合や、状態変更前の判断を保持する必要がある場合は、変数へ置く理由になる。変数を使わないこと自体を目的にはしない。

## 本流へ進まない場合の処理をまとめて早期リターンする

```ruby
if decision == :done
  task.close
  @workspace.save(task)
  return respond(stdout, "タスク #{task.name} をクローズした。")
end

task.plan.advance
@workspace.save(task)
```

その分岐で必要な操作と終了をまとめると、後続の処理は本流だけに集中できる。保存の呼び出しが重複しても、各経路の「変更・保存・通知」の順序を一か所で読めることを優先する。

```ruby
if decision == :done
  task.close
else
  task.plan.advance
end
@workspace.save(task)
return respond(stdout, "タスク #{task.name} をクローズした。") if decision == :done
```

共通の1行をまとめるために同じ条件を後で再判定すると、分岐の行き先を追い続けなければならない。重複の少なさだけで構造を選ばず、一つの経路を読み終えられるかで判断する。

## 本流へ進めない条件の判定を別メソッドへ抽出しない

```ruby
def start(task_name:)
  task = @workspace.find(task_name)
  raise ArgumentError, 'クローズ済みのタスクです' if task.progress.task_status == 'closed'

  following = task.plan.next_step
  raise ArgumentError, '開始できるステップがありません' unless following

  step_assets = @assets.for_step(definition: following)
  task.plan.advance
  @workspace.save(task, step_assets: step_assets)
  task
end
```

開始できない条件と開始の手配を一つのメソッドで読めると、どの条件で止まり、通過したら何をするかを上から順に追える。止める条件は、そのメソッドが引き受けた仕事の一部である。

```ruby
def start(task_name:)
  task = @workspace.find(task_name)
  step_assets = @assets.for_step(definition: following_step(task))
  task.plan.advance
  @workspace.save(task, step_assets: step_assets)
  task
end

private

def following_step(task)
  raise ArgumentError, 'クローズ済みのタスクです' if task.progress.task_status == 'closed'

  following = task.plan.next_step
  raise ArgumentError, '開始できるステップがありません' unless following

  following
end
```

条件だけを別メソッドへ移すと、本流は短くなるが、止まる条件を知るために private メソッドへ移動して戻る必要がある。抽出するのは、元のメソッドの責務ではない処理に限る。文の数を減らすためだけに抽出せず、検査の指摘は除外で扱う。

## 初期化で持つ値の組み立てを別メソッドへ抽出しない

```ruby
def initialize(path:, body:)
  @name = File.basename(path, '.md').freeze
  @path = path.dup.freeze
  @body = body.dup.freeze
  @checks = body.scan(/^\s*- \[([ xX])\] *(.*)$/).map do |mark, content|
    { checked: mark.casecmp?('x'), content: content.strip.freeze }.freeze
  end.freeze
  freeze
end
```

オブジェクトが持つ値を初期化の中で組み立てると、受け取った引数から何を保持するかを一箇所で読める。組み立てに使う正規表現は、その場でしか使わないなら定数や変数に置かず、組み立ての式に書く。

```ruby
def initialize(path:, body:)
  @name = File.basename(path, '.md').freeze
  @path = path.dup.freeze
  @body = body.dup.freeze
  @checks = read_checks
  freeze
end

def read_checks
  @body.scan(/^\s*- \[([ xX])\] *(.*)$/).map do |mark, content|
    { checked: mark.casecmp?('x'), content: content.strip.freeze }.freeze
  end.freeze
end
```

組み立てだけを別メソッドへ移すと、保持する値の形を知るために private メソッドへ移動して戻る必要がある。文の数の指摘は除外で扱う。

## 正規表現を定数に定義しない

```ruby
def self.parse(text, path:)
  matched = /\A---[ \t]*\r?\n(.*?)^---[ \t]*\r?\n?/m.match(text)
  raise ArgumentError, "frontmatter がありません: #{path}" unless matched

  new(frontmatter: Frontmatter.of(matched[1], path: path), body: matched.post_match)
end
```

正規表現は、それで何を切り出すかを使う場所で読める。使う式にそのまま書くと、読み手は定数の定義へ戻らずに、何にマッチさせているかを追える。

```ruby
PATTERN = /\A---[ \t]*\r?\n(.*?)^---[ \t]*\r?\n?/m.freeze
private_constant :PATTERN

def self.parse(text, path:)
  matched = PATTERN.match(text)
  raise ArgumentError, "frontmatter がありません: #{path}" unless matched

  new(frontmatter: Frontmatter.of(matched[1], path: path), body: matched.post_match)
end
```

定数にすると名前が付くが、名前は正規表現の中身を説明しきれず、定義と使う場所の 2 箇所を読むことになる。同じ正規表現を複数の場所で使うときも、定数ではなくそれを使う 1 つのメソッドにまとめる。

## 読み取りの手順を private なクラスメソッドへ分けない

```ruby
def self.parse(source)
  data = YAML.safe_load(source)
  raise ArgumentError, 'ワークフローには名前とステップが必要です' unless data.is_a?(Hash)

  entries = data.fetch('steps')
  raise ArgumentError, 'ステップが必要です' unless entries.is_a?(Array) && entries.any?

  names = entries.map { |entry| entry['name'] }
  raise ArgumentError, 'ステップ名が重複しています' unless names.uniq == names

  steps = entries.each_with_object([]) do |entry, previous|
    read = entry.fetch('read', [])
    raise ArgumentError, '読むものには配列が必要です' unless read.is_a?(Array)

    reading_list = read.map do |path|
      step_name, file = path.split('/', 2)
      next Asset::Knowledge.at(path) unless names.include?(step_name)

      Step::Artifact.of(step_name: step_name, file: file)
    end
    previous << Step::StepDefinition.new(name: entry.fetch('name'), read: reading_list)
  end
  new(name: data.fetch('name'), steps: steps, source: source)
end
```

原文から定義を組み立てる手順は、一つの読み取りメソッドに上から下へ書く。読み手は、どの順で何を確かめ、何を組み立てるかをそのメソッドだけで追える。

```ruby
def self.parse(source)
  data = YAML.safe_load(source)
  raise ArgumentError, 'ワークフローには名前とステップが必要です' unless data.is_a?(Hash)

  new(name: data.fetch('name'), steps: definitions(data), source: source)
end

def self.definitions(attributes)
  entries = attributes.fetch('steps')
  raise ArgumentError, 'ステップが必要です' unless entries.is_a?(Array) && entries.any?

  names = step_names(entries)
  entries.each_with_object([]) do |entry, previous|
    previous << definition(entry, reading_list(entry, names, previous))
  end
end

def self.step_names(entries)
  names = entries.map { |entry| entry['name'] }
  raise ArgumentError, 'ステップ名が重複しています' unless names.uniq == names

  names
end

def self.reading_list(entry, names, previous)
  read = entry.fetch('read', [])
  raise ArgumentError, '読むものには配列が必要です' unless read.is_a?(Array)

  read.map { |path| reading_item(path, names, previous) }
end
```

手順を private なクラスメソッドへ分けると、引数の受け渡しが増え、読み手は呼び出しの順にメソッドを行き来する。複雑さの指摘は無効化コメントと除外で扱う。

## 同じ検証を繰り返す組み立ても初期化に書く

```ruby
def initialize(path:, markdown:)
  @name = File.basename(path, '.md').freeze
  document = Markdown.parse(markdown, path: path)
  frontmatter = document.frontmatter
  using = frontmatter.fetch('using', [])
  raise ArgumentError, "ルールのスキル名には配列が必要です: #{@name}" unless using.is_a?(Array)

  @using = using.uniq.map do |name|
    raise ArgumentError, "スキル名が不正です: #{name}" unless name.is_a?(String) && /\S/.match?(name)

    name.dup.freeze
  end.freeze
  read = frontmatter.fetch('read', [])
  raise ArgumentError, "ルールの読むものには配列が必要です: #{@name}" unless read.is_a?(Array)

  @read = read.uniq.map { |path| Knowledge.at(path) }.freeze
  checks = frontmatter.fetch('checks', [])
  raise ArgumentError, "ルールのチェックリスト名には配列が必要です: #{@name}" unless checks.is_a?(Array)

  @checks = checks.uniq.map do |name|
    raise ArgumentError, "チェックリスト名が不正です: #{name}" unless name.is_a?(String) && /\S/.match?(name)

    name.dup.freeze
  end.freeze
  @body = document.body.strip.freeze
  freeze
end
```

保持する値ごとに、受け取った形の検証と組み立てを初期化の中に順に書く。読み手は、どの項目をどう確かめて何を保持するかを上から順に追える。似た検証が繰り返されても、その値のところで読めるほうを選ぶ。

```ruby
def initialize(path:, markdown:)
  @name = File.basename(path, '.md').freeze
  document = Markdown.parse(markdown, path: path)
  frontmatter = document.frontmatter
  @using = names(frontmatter.fetch('using', []), 'スキル名')
  @read = knowledge_list(frontmatter.fetch('read', []))
  @checks = names(frontmatter.fetch('checks', []), 'チェックリスト名')
  @body = document.body.strip.freeze
  freeze
end

def names(values, label)
  raise ArgumentError, "ルールの#{label}には配列が必要です: #{@name}" unless values.is_a?(Array)

  values.uniq.map do |name|
    raise ArgumentError, "#{label}が不正です: #{name}" unless name.is_a?(String) && /\S/.match?(name)

    name.dup.freeze
  end.freeze
end
```

繰り返しをまとめて private メソッドへ移すと、初期化は短くなるが、保持する値の形と検証を知るためにラベルの引数を追って private メソッドへ移動して戻る必要がある。文の数と長さの指摘は除外で扱う。
