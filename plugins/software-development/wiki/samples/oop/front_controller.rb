# frozen_string_literal: true

require "pstore"

# 継承による拡張は前提にせず、対象はこの入口、公開アクションは各コントローラで限定する。
# この例では共通の依存の組み立ても初期化時に担う。フロントコントローラに必須の役割ではない。
# ARGV と出力先の取得、プロセスの終了は外側の責務。
class DeskConsole
  # 実行ファイル名を除いた引数列を受け取る。引用符の解釈はシェル側で終わっている。
  # 出力先は今回の呼び出しに属し、別の呼び出しへ持ち越さない。
  # 呼び出し側が puts を持つ出力先を渡し、出力障害は例外で伝わる契約。
  def dispatch(arguments:, stdout:, stderr:)
    # 呼び出し側の契約違反と、利用者が指定した未知の操作を区別する。
    raise ArgumentError, "引数には文字列の配列を指定してください" unless arguments.is_a?(Array) && arguments.all? { |value| value.is_a?(String) }

    controller_name, action_name, *action_arguments = arguments

    # 振り分けに使う外部入力だけをここで検証し、個別の入力検証は転送先へ残す。
    unless [controller_name, action_name].all? { |name| name.is_a?(String) && name.valid_encoding? && name.encoding.ascii_compatible? }
      stderr.puts("使い方: desk CONTROLLER ACTION [ARGUMENTS]")
      return 2
    end

    # 共通の依存は初期化時に固定する。出力先を持つコントローラは今回の文脈に合わせて生成する。
    # 呼び出しごとの出力先を以前のコントローラへ上書きせず、前の呼び出しから独立させる。
    # 外部の名前から任意のクラスを探さず、扱う対象とその依存をここで限定する。
    # 生成の失敗は操作名の不備ではない。捕捉して「操作不明」に置き換えない。
    # PStore は信頼できる保存ファイルだけに使う。配置先の準備・権限管理は外側の責務。
    controller =
      case controller_name
      when "note"
        NoteCommands.new(
          save_note: @save_note, notebook: @notebook,
          output: stdout, error_output: stderr
        )
      when "todo"
        # TodoCommands の実装は省略。確認済みの依存を保持し、構築中は表示・追加を始めない。
        # add(arguments:) は空白だけでない本文一件、list(arguments:) は引数なしを受け付ける。
        # 個別入力の検証・表示は転送先の責務。正常0、仕事の拒否1、入力の不正2を返す契約。
        # 空の一覧は正常、入力は変更しない。取得・保存・出力の実行障害は例外とする。
        TodoCommands.new(
          add_todo: @add_todo, todo_list: @todo_list,
          output: stdout, error_output: stderr
        )
      end

    # この例では、クラス自身が定義する公開メソッドをすべてアクションとする契約。
    # 単なる respond_to? では継承した class・send なども通るため、公開範囲を狭める。
    # 公開の補助メソッドや継承したアクションが必要になったら、明示的な登録へ切り替える。
    unless controller && controller.class.public_instance_methods(false).map(&:to_s).include?(action_name)
      # 未知の文字列をそのまま端末へ出さず、入口で受け付ける操作だけを案内する。
      stderr.puts("使い方: desk note create NAME TEXT / desk note view NAME / desk todo add TEXT / desk todo list")
      return 2
    end

    # 入力の所有者は呼び出し側。配列を破壊的に取り出さず、転送先も入力を変更しない契約。
    # 個別入力が足りなくても委任し、入力検証や結果表示をこの入口へ複製しない。
    # 表示・一覧も端末出力を伴うため、転送全体は CQS のクエリーではない。
    # 終了状態を返す境界の例外とし、転送先の失敗を成功扱いしたり再試行したりしない。
    controller.public_method(action_name).call(arguments: action_arguments)
  end

  private

  # 完全な初期化: 必要な設定を必須にし、構築時にはファイルの読み書きや転送を始めない。
  # 保存パスは信頼できる起動設定であり、操作の引数から選ばせない。
  def initialize(notes_path:, todos_path:)
    unless [notes_path, todos_path].all? { |path| path.is_a?(String) && path.valid_encoding? && path.encoding.ascii_compatible? && path.match?(/\S/) && !path.include?("\0") }
      raise ArgumentError, "保存先には空白だけでない有効なパスを指定してください"
    end

    # 同じ保存先を使う依頼先を初期化時に揃え、振り分けのたびに組み立て直さない。
    # Notebook は store:、SaveNote は notebook: を受け取る。保存は execute(name:, text:)、取得は find(name:)。
    # TodoList は store:、AddTodo は todo_list: を受け取る。保存は execute(text:)、一覧の取得は all。
    # サービスの保存操作は正常時 nil、取得した情報はイミュータブル、実行障害は例外で伝える。
    @notebook = Notebook.new(store: PStore.new(notes_path.dup.freeze))
    @save_note = SaveNote.new(notebook: @notebook)
    @todo_list = TodoList.new(store: PStore.new(todos_path.dup.freeze))
    @add_todo = AddTodo.new(todo_list: @todo_list)
    # 今回の入力・出力先・取得結果は自身の状態へ残さない。
    freeze
  end
end
