# frozen_string_literal: true

require "csv"
require "date"

# ScreeningListing の実装は省略。new(title:, starts_at:, screen:) は表示用の情報を揃える。
# 映画名・スクリーン名は空白だけでない文字列、開始時刻は 00:00〜23:59 とし、不正なら ArgumentError。
# 表示項目の型・文字コードの解釈と値の検証は、この保存値を受け取る生成側の契約とする。
# title・starts_at・screen は複製して freeze した文字列を返し、モデル自身もイミュータブルとする。
# 一つの映画館の上映案内を取得する。上映の登録・変更や座席予約は別の責務とする。
# 継承による拡張は前提にせず、取得先や設定は構築後に変更しない。
class ScreeningSchedule
  class InvalidStoredScreening < StandardError; end

  # 今回の日付は文脈なので、構築時に固定せず問い合わせごとに渡す。
  # 映画館の暦日で選び、日付をまたぐ営業日や時差の変換は扱わない。
  def on(date:)
    # 問い合わせの日付は確認済みの Date。外部の保存形式は取得側で検証する。
    # データソースから直接取得し、変更可能なエンティティは読み込まない。
    # 小さな表を全件読む例。読み込み中に元のファイルが更新されないことを前提とする。
    # 取得障害や CSV の構文不正は、そのまま伝える。上映なしには置き換えない。
    table = @table_reader.read(@path, headers: true, encoding: "UTF-8")
    raise InvalidStoredScreening, "上映記録には見出し付きの表が必要です" unless table.is_a?(CSV::Table)

    # 保存形式の契約は列の順序ではなく見出しの集合で表す。
    headers = table.headers
    raise InvalidStoredScreening, "上映記録の見出しが不正です" unless headers.all? { |header| header.is_a?(String) } && headers.sort == %w[date screen starts_at title]

    listings = []
    screenings = {}
    table.each do |row|
      raise InvalidStoredScreening, "上映記録の列数が不正です" unless row.is_a?(CSV::Row) && row.size == headers.size

      # 指定日以外の行も検証し、不正な記録を問い合わせ条件によって隠さない。
      # 例外の変換は保存形式からの変換に限り、読み込み障害まで捕捉しない。
      begin
        stored_date = row["date"]
        raise ArgumentError, "上映日は年4桁・月2桁・日2桁で指定してください" unless stored_date.is_a?(String) && stored_date.valid_encoding? && stored_date.encoding.ascii_compatible? && stored_date.match?(/\A\d{4}-\d{2}-\d{2}\z/)

        screening_date = Date.iso8601(stored_date)
        listing = ScreeningListing.new(title: row["title"], starts_at: row["starts_at"], screen: row["screen"])
      rescue ArgumentError => error
        raise InvalidStoredScreening, "保存された上映記録が不正です: #{error.message}"
      end

      # 終了時刻を持たないので、同時刻の重複を拒否しても、上映時間の重なり全体を検証したことにはならない。
      key = [screening_date, listing.starts_at, listing.screen]
      raise InvalidStoredScreening, "同じ日・時刻・スクリーンの上映が重複しています" if screenings.key?(key)

      screenings[key] = true
      next unless screening_date == date

      listings << listing
    end

    # CQS のクエリーとして情報だけを返し、元データの更新・通知・予約を行わない。
    # 表示順まで揃えるので利用者の追加取得は不要。上映なしは同じ型の空の配列で表す。
    # 配列も freeze し、返却済みの案内と後日の再取得結果を別のものとして扱う。
    listings.sort_by { |listing| [listing.starts_at, listing.screen, listing.title] }.freeze
  end

  private

  # 完全な初期化: サービスロケータではなく実際の CSV を table_reader に渡す。
  # read(path, headers: true, encoding: "UTF-8") が見出し付きの表を返す契約。
  # path は構築側が選ぶ設定であり、検索する利用者からファイル名を受け取らない。
  def initialize(table_reader:, path:)
    # 依存の契約は組み立て側が保証し、保存パスは設定の受付として検証する。
    unless path.is_a?(String) && path.valid_encoding? && path.encoding.ascii_compatible? && path.match?(/\S/) && !path.include?("\0")
      raise ArgumentError, "保存先には空白だけでない有効なパスを指定してください"
    end

    # 構築時は検証と保持だけに留め、ファイルの読み込み・作成を始めない。
    @table_reader = table_reader
    @path = path.dup.freeze
    # 依存・設定は固定し、今回の日付や作業中の結果を自身の状態に蓄積しない。
    # 取得先のデータまで固定するものではなく、再取得すると別の結果になり得る。
    freeze
  end
end
