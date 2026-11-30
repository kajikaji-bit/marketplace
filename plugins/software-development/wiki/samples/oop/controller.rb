# frozen_string_literal: true

# 同じメモへの作成と表示を、一つのコントローラの別アクションにまとめる。
# 継承による拡張は前提にしない。操作名の振り分け・ヘルプ・プロセスの終了は外側の責務。
class NoteCommands
  # 引数は操作名を除いた配列。引用符の解釈はシェル側で終わっている。
  # 今回の名前と本文だけを受け取り、出力先は構築時に注入した依存を使う。
  def create(arguments:)
    # 外部入力の不備と、呼び出し側の実装ミス・実行時の障害を分ける。
    # 文字コードによる解析エラーを入力不備として扱えるよう、正規表現の前提を確かめる。
    unless arguments.is_a?(Array) && arguments.size == 2 && arguments.all? { |value| value.is_a?(String) && value.valid_encoding? && value.encoding.ascii_compatible? && value.match?(/\S/) }
      @error_output.puts("使い方: note create NAME TEXT（名前と本文は空白だけにできません）")
      return 2
    end

    name, text = arguments
    # コマンドラインの配列や出力先を渡さず、仕事に必要な値だけをサービスへ渡す。
    # 値の生成・保存の手順は委任先の責務。途中の例外を成功扱いしない。
    @save_note.execute(name: name, text: text)

    # 保存の完了後に通知する。表示の失敗で、完了した保存まで取り消されるわけではない。
    @output.puts("メモを保存しました")
    # 副作用と終了状態を持つ CLI の入口は、厳密な CQS のコマンドとは異なる。
    # 内部の保存操作は答えを返さず、終了状態の意味はこの境界だけで扱う。
    0
  end

  def view(arguments:)
    unless arguments.is_a?(Array) && arguments.size == 1 && arguments.all? { |value| value.is_a?(String) && value.valid_encoding? && value.encoding.ascii_compatible? && value.match?(/\S/) }
      @error_output.puts("使い方: note view NAME（名前は空白だけにできません）")
      return 2
    end

    # 対象なしだけを利用者向けの失敗へ対応付ける。
    # 保存内容の不正や取得障害まで捕捉して「見つからない」に置き換えない。
    begin
      note = @notebook.find(name: arguments.first)
    rescue Notebook::NoteNotFound
      @error_output.puts("メモが見つかりません")
      return 1
    end

    # 外部の文字列を端末の制御命令として解釈させず、引用付きの表現で表示する。
    # dump は日本語や改行もエスケープするため、本文そのままの表示とは異なる。
    @output.puts("名前: #{note.name.dump}", "本文: #{note.text.dump}")
    # 内部の取得はクエリーだが、表示には副作用がある。view 全体をクエリーとは呼ばない。
    0
  end

  private

  # 依存は初期化時にインスタンス変数へ置き、アクション内で組み立て直さない。
  # 依頼先を固定することで、入力の受付と依存の組み立てを別々に変更できる。
  # 今回の入力や取得結果は局所変数とし、次の呼び出しへ持ち越さない。
  # サービスロケータではなく、実際に仕事を依頼する相手を必須で受け取る。
  # save_note.execute(name:, text:) はメモを保存し、正常終了は nil、失敗は例外。
  # notebook.find(name:) は name・text を持つイミュータブルなメモを返す。
  # 未登録は Notebook::NoteNotFound、その他の取得障害は別の例外とする。
  # 依存先の実装はこのパターンの対象外。同名の扱いも保存側の契約に委ねる。
  # 出力先は、仕事ごとのデータではなく書き込みを依頼する相手として固定する。
  # 同じ出力先で複数のアクションを扱う。別の出力先を使うときは別のコントローラを構築する。
  def initialize(save_note:, notebook:, output:, error_output:)
    # 組み立て側が依存契約を保証する。出力先は puts を持ち、出力障害は例外とする。
    @save_note = save_note
    @notebook = notebook
    @output = output
    @error_output = error_output
    # 生成時には保存・取得・出力を始めず、今回の名前・本文・結果は自身の状態へ残さない。
    # 参照の固定は、保存データの変更や出力先への書き込みを禁止するものではない。
    freeze
  end
end
