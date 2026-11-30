# frozen_string_literal: true

require "date"

# 日程変更の入力を運び、実行する依存や保存・イベント記録の操作は持たない。
# 継承による拡張は行わず、別の要求は別の型で表す。
class RescheduleReservationCommand
  # データ転送オブジェクトは完全な初期化の例外。通常の生成後に段階的に設定でき、
  # 未入力や不正な入力も保持して検証できるよう、公開プロパティをイミュータブルにしない。
  # 階層が必要な要求なら別のデータ転送オブジェクトやその配列を使う。
  # 予約番号は操作対象を指し、このオブジェクト自身の同一性を表すものではない。
  attr_accessor :reservation_id, :start_date, :end_date

  # プロパティフィラーを名前付きコンストラクタにする、任意の一括設定の入口。
  # 設定完了は入力の妥当性を保証しない。既知の項目だけを取り込み、欠落は検証へ残す。
  def self.from_form_data(form_data)
    raise ArgumentError, "フォームデータにはハッシュを指定してください" unless form_data.is_a?(Hash)

    command = new
    command.reservation_id = form_data.fetch("reservation_id", nil)
    command.start_date = form_data.fetch("start_date", nil)
    command.end_date = form_data.fetch("end_date", nil)
    command
  end

  # 呼び出し側が利用者へ入力エラーをまとめて知らせられるよう、検証は公開する。
  # 結果が空の場合だけ、3項目を RescheduleReservation#reschedule の同名の引数へ渡す。
  # 認証・認可済みの user は呼び出し側で別に渡し、入力には保持しない。
  # 入力は変更可能なので、診断した値を変更せずに渡す。変更したら実行前に再検証する。
  def validate
    # CQS のクエリーとして入力を変更せず、その時点のエラーを新しい結果で返す。
    errors = {}

    # 文字列の解析前に前提を確かめ、解釈不能な入力も診断結果として返す。
    unless reservation_id.is_a?(String) && reservation_id.valid_encoding? && reservation_id.encoding.ascii_compatible? && reservation_id.match?(/\S/)
      errors[:reservation_id] = ["予約番号には空白だけでない文字列を指定してください"]
    end

    { start_date: start_date, end_date: end_date }.each do |field, input|
      unless input.is_a?(String) && input.valid_encoding? && input.encoding.ascii_compatible? && input.match?(/\A\d{4}-\d{2}-\d{2}\z/)
        errors[field] = ["YYYY-MM-DD 形式の文字列を指定してください"]
        # 利用者が一度に修正できるよう、一項目の形式不正で検証全体を打ち切らない。
        next
      end

      begin
        Date.iso8601(input)
      rescue Date::Error
        # 日付解析の失敗だけを入力エラーにし、先に集めた別項目のエラーは残す。
        errors[field] = ["実在する日付を指定してください"]
      end
    end

    # 内部の実行側は確認済みの契約を信頼する。別の受付も同じ前提を満たしてから呼ぶ。
    # DateRange への変換はサービス、日付の前後関係は値の不変条件、
    # 過去への変更や取消済みの拒否は Reservation の状態遷移に任せる。
    # エラーが空でも業務上の実行可否や保存の成功は保証しない。
    errors
  end
end
