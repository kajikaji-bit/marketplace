# frozen_string_literal: true

# Time.stub を備える Minitest 5 系を使う。
gem "minitest", "~> 5.0"
require "minitest/autorun"
require "minitest/mock"
require "tmpdir"
require_relative "../ruby/service.sample"

# FileStorage は定義済みとする。new(directory:) で保存先を受け取り、
# service.sample.rb の write・read の契約に従って、値と期限を実ファイルへ保存・取得する。
# 同じ保存先から作った別のインスタンスでも保存済みのデータを読めるものとする。
# この保存先へ直接アクセスするのはアプリケーションだけ、という前提で扱う。

# 「保存した値を使える」「期限切れの値を使わせない」を、絶対に守りたい結果として選ぶ。
# 設定値や全分岐の確認を増やすより、この二つの意図を読んで管理できる量を優先する。
# 掲載順は保存・取得という中心の仕事を先にし、時間が経って使えなくなる場合を続ける。
# 実ファイルは管理下にある依存として実物を使うため、この例は統合テストに当たる。
# 内部の協力者をモックへ置き換えず、保存・取得を組み合わせて呼び出し側の結果を確認する。
class FileCacheTest < Minitest::Test
  # write の呼び出しや put の nil だけでは、保存した値を使えることは分からない。
  # 保存後に読み直した値を確認すれば、内部の呼び出し手順や保存形式を固定せずに済む。
  def test_a_saved_value_can_be_retrieved_before_it_expires
    # 準備は各ケースに書く。保存先と有効期間を、その場で読み取れることを優先する。
    # 専用ディレクトリでケース同士を隔離し、ブロック終了時にファイルごと片付ける。
    Dir.mktmpdir("file-cache-test-") do |directory|
      storage = FileStorage.new(directory: directory)
      cache = FileCache.new(storage: storage, ttl_seconds: 60)

      Time.stub(:now, Time.utc(2030, 6, 1, 12, 0, 0)) do
        cache.put(key: "greeting", value: "こんにちは")
      end

      # 別のインスタンスで読み直し、保存に使ったオブジェクトの記憶だけを確認しない。
      reader = FileCache.new(storage: FileStorage.new(directory: directory), ttl_seconds: 60)
      value = Time.stub(:now, Time.utc(2030, 6, 1, 12, 0, 30)) do
        reader.get(key: "greeting")
      end
      assert_equal "こんにちは", value
    end
  end

  # 有効期限を持つキャッシュでは、古い値を返さないことも守るべき結果になる。
  # 実時間を待つ代わりに、テスト内で Time.now を固定する。速く、同じ条件で確認できる。
  def test_an_expired_value_is_not_returned
    Dir.mktmpdir("file-cache-test-") do |directory|
      storage = FileStorage.new(directory: directory)
      cache = FileCache.new(storage: storage, ttl_seconds: 60)
      Time.stub(:now, Time.utc(2030, 6, 1, 12, 0, 0)) do
        cache.put(key: "greeting", value: "こんにちは")
      end

      value = Time.stub(:now, Time.utc(2030, 6, 1, 12, 5, 0)) do
        cache.get(key: "greeting")
      end

      assert_nil value
    end
  end

  # 未登録キー、上書き、設定の ArgumentError、読み書きの失敗には専用ケースを設けない。
  # 検証できる条件を揃えることより、保存した値の利用と期限切れという中心の結果を優先する。
  # これらを重要でないと断定せず、別の結果を絶対に守る必要が生じたら保証範囲を選び直す。
  #
  # 境界値テストは作らない。有効期限ちょうどの比較まで広げず、期限内・期限後の代表例を使う。
  # freeze や内部の read・write の回数、ファイル名の個別確認も加えない。
  # 保存形式の詳細まで固定すると、同じ結果を保つリファクタリングにもテストの修正が必要になる。
end
