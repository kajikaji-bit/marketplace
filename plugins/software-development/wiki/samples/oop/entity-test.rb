# frozen_string_literal: true

# Time.stub を備える Minitest 5 系を使う。
gem "minitest", "~> 5.0"
require "minitest/autorun"
require "minitest/mock"
require_relative "../ruby/entity.sample"

# ReservationBooked・ReservationCancelled は定義済みとする。
# イベントの実装は entity.sample.rb に記載された契約に従う。

# ケースの採否と掲載順はドメインにおける重要性を最優先にする。
# 掲載順は次に業務でイベントが起きる順番を考え、コードの定義順はほとんど気にしない。
# 業務の中心となる予約の成立を先に置き、取消、日程変更と続ける。
# 生成処理でも、予約を成立させる責務は重要。処理の単純さや呼び出し側の例の多さで順位を下げない。
# エンド・ユーザが求めていることと、業務上守る必要のある不変条件から、絶対に守りたい結果を選ぶ。
# 当てはまる項目の網羅より、人が意図と保証範囲を理解し、管理・メンテナンスできる量を優先する。
# 古典学派の単体テストとして Reservation と DateRange を実物で使う。
# 内部の協力者への呼び出しをモックで固定すると、同じ結果を保つリファクタリングも妨げる。
# 準備は重複しても各ケースに書く。誰が、どの期間で予約した状態かを、その場で読めることを優先する。
# 引数のない共通メソッドへ隠すと、条件を理解するために別の場所を読む必要があり、
# 共通の初期値を変えた際に、別のケースの条件まで変えてしまう。
class ReservationTest < Minitest::Test
  # 使用しない例：テストクラスのコンストラクタで、全ケースの予約を準備する。
  # 一つのケースに合わせてここで期間を変えると、ほかのケースの準備まで変わる。
  # 各ケースで @reservation を読むだけでは、誰がどの期間で予約したかも分からない。
  # 同じオブジェクトを使い回すかどうかとは別に、準備の変更と理解がこの場所に依存してしまう。
  # 各ケースに準備を展開すれば、そのケースだけを読んで条件を把握し、個別に変更できる。
  # def initialize(name)
  #   super(name)
  #   @reservation = Reservation.book(
  #     id: "reservation-1",
  #     period: DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20)),
  #     user: "booker"
  #   )
  # end

  # 期待結果は「指定した user と期間で予約が成立する」という業務の言葉で選ぶ。
  # 検証する項目は、エンド・ユーザが求めていることに直接結び付くかで判断する。
  # このケースは予約成立の事実と user・期間を確認する。取消状態や予約番号の正しさまでは保証しない。
  # 保証範囲を絞ることと、検証しない項目の重要性が低いことは別である。
  def test_booking_records_the_requested_user_and_period
    # 日付条件をテスト内で固定する。予約の公開 API に現在時刻は渡さない。
    Time.stub(:now, Time.utc(2030, 6, 1, 9)) do
      period = DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20))

      reservation = Reservation.book(id: "reservation-1", period: period,
                                     user: "booker")

      booked = reservation.release_events.find { |event| event.is_a?(ReservationBooked) }
      refute_nil booked
      assert_equal "booker", booked.user
      assert_equal period, booked.period
    end
  end

  # コマンドの nil という戻り値だけでは、取消の成立を確認できない。
  # 取消済みという状態と、通知の契機となる事実は、一つの仕事に必要な二つの結果。
  # アサーションの数を理由に分割せず、状態だけ変わる・事実だけ残る誤りを同じケースで検出する。
  def test_cancelling_marks_the_reservation_as_cancelled_and_records_the_fact
    # 日付条件をテスト内で固定する。予約の公開 API に現在時刻は渡さない。
    Time.stub(:now, Time.utc(2030, 6, 1, 9)) do
      reservation = Reservation.book(
        id: "reservation-1",
        period: DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20)),
        user: "booker"
      )
      reservation.clear_events

      reservation.cancel(user: "canceller")

      assert reservation.cancelled?
      assert reservation.release_events.any? { |event| event.is_a?(ReservationCancelled) }
    end
  end

  # 日程変更では「変更が成立し、指定した期間が伝わる」を守る。
  # 操作主体や時刻の属性まで広げず、呼び出し側が必要とする変更結果に絞る。
  def test_rescheduling_records_the_requested_period
    # 日付条件をテスト内で固定する。予約の公開 API に現在時刻は渡さない。
    Time.stub(:now, Time.utc(2030, 6, 1, 9)) do
      reservation = Reservation.book(
        id: "reservation-1",
        period: DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20)),
        user: "booker"
      )
      # 生成済みの事実を消し、この操作が新たに記録する事実だけを確認する。保存の成功を模倣するものではない。
      reservation.clear_events
      new_period = DateRange.between(start_date: Date.new(2030, 7, 10), end_date: Date.new(2030, 7, 20))

      reservation.reschedule(period: new_period, user: "editor")

      rescheduled = reservation.release_events.find { |event| event.is_a?(ReservationRescheduled) }
      refute_nil rescheduled
      assert_equal new_period, rescheduled.period
      # イベントが正しくても、予約内部の期間更新や保存の成功までは分からない。
      # instance_variable_get で穴を埋めず、保存・再取得を担う統合テストで現在状態を検証する。
    end
  end

  # 例外があるからではなく、取消済みの予約を変更させない業務上の制約を守るために選ぶ。
  # 拒否した変更を成立した事実として伝えないことも、この不変条件の一部として確認する。
  # 文言を契約として使わない呼び出し側に対しては、説明文の完全一致まで固定しない。
  def test_a_cancelled_reservation_rejects_rescheduling_without_recording_a_change
    # 日付条件をテスト内で固定する。予約の公開 API に現在時刻は渡さない。
    Time.stub(:now, Time.utc(2030, 6, 1, 9)) do
      reservation = Reservation.book(
        id: "reservation-1",
        period: DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20)),
        user: "booker"
      )
      reservation.cancel(user: "canceller")
      new_period = DateRange.between(start_date: Date.new(2030, 7, 10), end_date: Date.new(2030, 7, 20))

      assert_raises(Reservation::InvalidStateTransition) do
        reservation.reschedule(period: new_period, user: "editor")
      end

      refute reservation.release_events.any? { |event| event.is_a?(ReservationRescheduled) }
    end
  end

  # イベント件数・予約番号・操作時刻の個別確認は加えない。
  # 誤りの可能性を一つずつ追うより、予約・取消・日程変更の結果を読み取れる量に絞る。
  # 未検証の項目を重要でないと断定せず、必要になったときに守る仕様と保守の負担から選び直す。
  #
  # 過去の開始日に対する ArgumentError や二度目の取消には、専用ケースを設けない。
  # 予約の主要な操作と取消後の変更拒否を示すことを優先し、すべての拒否条件の保証は求めない。
  # 境界値テストも作らない。今日ちょうどの開始日などの追加の退行に対する保護より、
  # 代表的な入力で仕様が読めるテスト・スイートの保守のしやすさを優先する。
  #
  # イベントの消去単独のケースは設けず、変更・取消の準備で利用する。
  # 保存成功後に消去すること、保存失敗時に残すことは、保存を指揮する呼び出し側で検証する。
  # イベントが生成されたことと外部への通知が届くことは別の保証なので、通知は統合テストで扱う。

end
