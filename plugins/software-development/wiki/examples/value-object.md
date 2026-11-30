# 値オブジェクトの事例

## 値の組み立ては値オブジェクトの名前付きコンストラクタに置く

```ruby
class TaskId
  def self.of(name:, date:)
    new("#{date.strftime('%Y%m%d')}-#{name}")
  end
end
```

値の形を知っているのは値自身である。組み立てを値へ寄せると、利用者は材料を渡すだけで、形を変えるときに直す場所も値の中だけで済む。

```ruby
class Task
  def self.create(name:, date:, workflow:, root:, assets:)
    id = TaskId.parse("#{date.strftime('%Y%m%d')}-#{name}")
    new(id: id, plan: Plan.new(task_id: id, workflow: workflow, root: root, assets: assets))
  end
end
```

利用者が形を組み立てると、同じ組み立てが利用者の数だけ散る。値を受け取る側が値の作り方まで知っていることになり、形を変えるには利用者を探して回る必要がある。

## 値オブジェクトは自身の値を答え、置き場を組み立てない

```ruby
class TaskId
  def to_s
    @value
  end
end

class Workspace
  def find(task_id)
    path = File.join(@root, 'workspace', task_id.to_s.slice(0, 6), task_id.to_s)
  end
end
```

ディレクトリの形は、値の意味ではなく置き場を持つ側の都合である。置き場を持つオブジェクトが組み立てると、ファイルの配置を変えるときに読む場所は置き場の側だけになる。

```ruby
class TaskId
  def directory
    File.join(@value.slice(0, 6), @value)
  end
end
```

値が置き場を知ると、ファイルの配置を変えるだけで値オブジェクトを直すことになる。置き場と関わらない利用者にも、保存の形が見えてしまう。

## 不変条件はコンストラクタで確かめる

```ruby
def self.parse(value)
  new(value)
end

private

def initialize(value)
  raise ArgumentError, "タスク ID の形ではありません: #{value}" unless /\A\d{8}-[a-z0-9-]+\z/.match?(value)

  @value = value.dup.freeze
  freeze
end
```

コンストラクタは、どの名前付きコンストラクタから来た値も必ず通る。不変条件をそこで確かめると、入口が増えても、組み立てられたオブジェクトが条件を満たすことを一箇所で保証できる。

```ruby
def self.parse(value)
  raise ArgumentError, "タスク ID の形ではありません: #{value}" unless /\A\d{8}-[a-z0-9-]+\z/.match?(value)

  new(value)
end

def self.of(name:, date:)
  parse("#{date.strftime('%Y%m%d')}-#{name}")
end
```

入口ごとに検証を書くと、入口を足したときに検証を通らない経路ができる。検証を通すために名前付きコンストラクタから別の名前付きコンストラクタを呼ぶと、文脈を表すはずの名前が検証の通り道になる。
