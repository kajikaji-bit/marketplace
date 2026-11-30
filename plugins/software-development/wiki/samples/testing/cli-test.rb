# frozen_string_literal: true

require "minitest/autorun"
require "open3"
require "tmpdir"

# bin/desk は実装済みとする。元サンプルの DeskConsole とその依存を読み込み、
# ARGV・標準出力・標準エラー出力を dispatch に渡し、戻り値でプロセスを終了する入口。
# 保存先は DESK_NOTES_PATH・DESK_TODOS_PATH から取得するという起動設定を前提とする。
# これらの実行ファイル・設定の読み込みは元サンプルでは省略されている。

# 「作成したメモを名前で指定して読み返せる」を、この統合テストで絶対に守りたい結果とする。
# テストは外部の呼び出し側として CLI を実行し、内部のオブジェクトを組み立てたり呼び出したりしない。
# 実ファイルへ保存し、表示も CLI を通す。内部クラスごとに同じ保証を繰り返さない。
class DeskCliTest < Minitest::Test
  def test_a_created_note_can_be_read_by_name
    # 準備をその場で読み取れるようにし、保存先をケース専用にして実データや実行順序から隔離する。
    # ブロック終了時には保存ファイルも片付く。環境変数は子プロセスへ渡し、親の ENV は変更しない。
    Dir.mktmpdir("desk-cli-test-") do |directory|
      executable = File.expand_path("../../bin/desk", __dir__)
      environment = {
        "DESK_NOTES_PATH" => File.join(directory, "notes.pstore"),
        "DESK_TODOS_PATH" => File.join(directory, "todos.pstore")
      }

      # コマンドと引数を分けて渡す。シェル用の文字列を組み立てず、本文の空白も一つの引数として渡す。
      _create_output, create_error, created = Open3.capture3(
        environment, executable, "note", "create", "shopping", "buy milk"
      )

      # OS の終了状態を確認する。失敗時に読めるよう標準エラー出力を添えるが、その文言は固定しない。
      assert created.success?, create_error

      # 表示は確認のための読み直し。別プロセスから同じ保存先を使うので、
      # 作成プロセスのメモリ上にだけ内容が残っていても、保存の成功として扱わない。
      view_output, view_error, viewed = Open3.capture3(
        environment, executable, "note", "view", "shopping"
      )

      assert viewed.success?, view_error
      # 期待結果に本体の表示処理を写さず、利用者に表示される名前と本文を具体的に示す。
      assert_equal "名前: \"shopping\"\n本文: \"buy milk\"\n", view_output
    end
  end

  # 未登録名、入力の不正、未知の操作、todo の操作、保存・出力の障害はここでは検証しない。
  # 検証可能な条件を揃えるより、利用者の中心の仕事を理解・管理できる量で示すことを優先する。
  # これらを重要でないと断定せず、別の結果を絶対に守る必要が生じたときに範囲を選び直す。
  # 境界値テストや文字コードの条件の網羅も加えない。
  #
  # 作成成功の文言や空のエラー出力は個別に確認しない。成功と保存した内容の表示に絞る。
  # Notebook 単独でも同じ保存・取得を検証すると、追加の保証より保守する量が増える。
  # 追加する場合は、ここでは守れていない別の重要な仕様を説明できることを条件にする。
end
