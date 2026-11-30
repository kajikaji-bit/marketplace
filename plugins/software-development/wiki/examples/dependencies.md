# 依存の初期化の事例

## 依存は初期化時にインスタンス変数へ置く

```ruby
class NoteCommands
  def initialize(notebook:)
    @notebook = notebook
    freeze
  end

  def view(name:, stdout:)
    note = @notebook.find(name: name)
    stdout.puts(note.text)
  end
end
```

依頼先を初期化時に固定すると、仕事を実行する責務へ依存の組み立て方が入り込まない。生成後に依存を設定する操作も不要になり、そのまま使えるオブジェクトが成立する。Notebook はメモを取得する役で、構築だけでは取得を始めない。

```ruby
class NoteCommands
  def initialize(path:)
    @path = path
  end

  def view(name:, stdout:)
    notebook = Notebook.new(path: @path)
    note = notebook.find(name: name)
    stdout.puts(note.text)
  end
end
```

実行のたびに依頼先を組み立てると、依頼先の構築方法や選び方の変更が仕事の処理にも波及する。

## 呼び出しごとの情報を依存として保持しない

最初の例の name・stdout・note は今回の入力・出力先・取得結果なので、呼び出しごとに受け取り、局所変数として扱う。これらをインスタンス変数へ残すと、次の呼び出しが前の仕事の情報に影響される。

対象が入力によって決まるオブジェクトは、生成する役を初期化時に固定し、対象の生成は入力を受け取った後に行う。

```ruby
class ShowStep
  def initialize(root:, step_directory:)
    @root = root.dup.freeze
    @step_directory = step_directory
    freeze
  end

  def show(task_name:, step_name:, stdout:)
    directory = @step_directory.new(root: @root, task_name: task_name, step_name: step_name)
    stdout.puts(directory.directive.body)
  end
end
```

対象を固定してから取得するリポジトリでも、生成する役と今回の対象を分ければ、前の仕事の情報を保持せずに依存を初期化時に揃えられる。step_directory には `new(root:, task_name:, step_name:)` を持つクラスを渡す。取得したリポジトリは `directive.body` で指示を返す。
