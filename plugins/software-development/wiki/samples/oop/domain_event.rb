# frozen_string_literal: true

require_relative "value_object.sample"

# これからの変更を要求するコマンドではなく、成立した事実を表す。
# 継承による拡張は前提にせず、事実を書き換えるモディファイアも公開しない。
# 同じ内容であることと、同一の発生・配送であることは別。重複配送の判定は提供しない。
class ReservationRescheduled
  # 事実を伝えるのに必要な情報だけを公開し、現在状態の取得や副作用を混ぜない。
  attr_reader :reservation_id, :period, :user, :occurred_at

  private

  # クラス名と必須引数で生成の意味が伝わるため、公開の new を入口とする。
  # 識別子・操作主体は確認済みの String、期間は DateRange、発生時刻は Time という契約。
  # 入力の解釈は受付・復元側、事実の成立は記録元が保証する。内部で同じ検証を繰り返さない。
  # 状態の保存・イベントの保管や配送は外側の責務であり、生成時には行わない。
  def initialize(reservation_id:, period:, user:, occurred_at:)
    # 呼び出し側の値を変更せず、後からその値が変わっても過去の事実へ波及させない。
    @reservation_id = reservation_id.dup.freeze
    # 値の不変条件はその型が保証する。当時の値を保ち、現在の操作可否を再判定しない。
    @period = period
    # 操作主体と発生時刻は記録元から受け取り、現在の文脈を問い合わせない。
    @user = user.dup.freeze
    @occurred_at = occurred_at.dup.freeze
    # 値だけでなく自身もイミュータブルにし、複数の利用先で安全に共有できるようにする。
    freeze
  end
end
