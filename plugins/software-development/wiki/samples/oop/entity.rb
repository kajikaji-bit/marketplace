# frozen_string_literal: true

require_relative "value_object.sample"
require_relative "domain_event.sample"

# 継承による拡張は行わず、予約の不変条件と状態遷移をこのクラスで守る。
# ReservationBooked・ReservationCancelled の実装は省略。前者は
# reservation_id・period・user・occurred_at、後者は period 以外を受け取る。
# いずれも発生済みの事実を保持するイミュータブルな値とし、保存や通知は行わない。
# 識別子・操作主体は確認済みの String、期間は DateRange を受け取る契約。
# 内部の基本検証は繰り返さず、生成と操作に固有の条件を自身で守る。
class Reservation
  # 不正な状態遷移は Invalid…、外部への処理の実行失敗は CouldNot… と命名する。
  class InvalidStateTransition < StandardError; end

  # 名前付きコンストラクタ: book は「予約する」という意味のある生成の入口。
  # 利用者に初期状態を指定させず、生成時のイベントまで揃えて返す。
  def self.book(id:, period:, user:)
    new(id: id, period: period, user: user)
  end

  def reschedule(period:, user:)
    now = Time.now
    raise ArgumentError, "予約の開始日は今日以降を指定してください" unless period.starts_on_or_after?(now.to_date)
    raise InvalidStateTransition, "取り消した予約は変更できません" if @cancelled

    # 失敗し得る値を変更前に揃え、構築失敗による部分変更を避ける。
    event = ReservationRescheduled.new(
      reservation_id: @id, period: period, user: user, occurred_at: now
    )
    # モディファイアはコマンド。識別子を変えず、自身の状態を変更する。
    @period = period
    @events << event
    nil
  end

  def cancel(user:)
    # 操作した人は毎回受け取り、日時はこの操作の中で取得する。
    raise InvalidStateTransition, "取り消した予約は変更できません" if @cancelled

    # 失敗し得る値を変更前に揃え、構築失敗による部分変更を避ける。
    event = ReservationCancelled.new(
      reservation_id: @id, user: user.dup.freeze, occurred_at: Time.now.freeze
    )
    # 状態変更と事実の記録は自身、保存・通知などの外部への副作用はサービスが担う。
    @cancelled = true
    @events << event
    nil
  end

  # 問い合わせは利用者に必要なものに絞り、状態を書き換える入口を公開しない。
  def cancelled?
    @cancelled
  end

  def release_events
    # 利用者の配列操作が内部の未保存イベントへ波及しないようにする。
    @events.dup.freeze
  end

  def clear_events
    # CQS: 取得と消去を分ける。利用者はイベントの保存などが成功してから消去する。
    @events.clear
    nil
  end

  private

  def initialize(id:, period:, user:)
    now = Time.now
    raise ArgumentError, "予約の開始日は今日以降を指定してください" unless period.starts_on_or_after?(now.to_date)

    @id = id.dup.freeze
    # エンティティの状態は変更可能。期間自体はイミュータブルな値として扱い、置き換える。
    @period = period
    @cancelled = false
    @events = [
      ReservationBooked.new(
        reservation_id: @id, period: period, user: user.dup.freeze, occurred_at: now.dup.freeze
      )
    ]
  end

  private_class_method :new
end
