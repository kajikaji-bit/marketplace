# frozen_string_literal: true

require_relative "entity.sample"

# 一つのユースケースを担い、一覧取得や取消など別の仕事は追加しない。
# 継承による拡張は行わず、保存方法の違いは注入するリポジトリで表す。
class RescheduleReservation
  def reschedule(reservation_id:, start_date:, end_date:, user:)
    # 入力と文脈は呼び出しごとに受け取り、同じサービスを別の予約にも使えるようにする。
    # 識別子・実在する日付文字列は受付側で確認済み。内部では同じ検証を繰り返さない。
    # user は認証・認可済みの操作主体。文字列の妥当性と権限の確認は別の契約。
    # コマンドオブジェクトに入力をまとめる場合も、実行する責務はこのサービスに残す。
    first_day = Date.iso8601(start_date)
    last_day = Date.iso8601(end_date)

    # 名前付きコンストラクタによる完全な初期化で、期間の不変条件を値に集める。
    # サービスは値への変換を担うが、日付の前後関係の検証は重複実装しない。
    period = DateRange.between(start_date: first_day, end_date: last_day)

    # コマンドからクエリーを呼んでよいが、クエリーは取得だけで状態を変えない。
    # このクラスに別の取得用操作は増やさない。クエリーの実装例は service.sample.rb の FileCache#get。
    reservation = @reservations.get_by_id(id: reservation_id)

    # 作業中の値は局所変数に留め、呼び出しをまたぐサービス自身の状態にはしない。
    # モディファイアに状態遷移を委ね、開始日や取消済みかの業務判断はエンティティに残す。
    reservation.reschedule(period: period, user: user)
    events = reservation.release_events

    # 通知などの二次的な仕事はイベントの利用者へ分け、ここで送信まで引き受けない。
    # 予約とイベントを一緒に保存する責任はリポジトリにある。この呼び出し自体が
    # トランザクションやイベント配送を実現するわけではなく、再試行・競合制御も別途必要。
    @reservations.save(id: reservation_id, reservation: reservation, events: events)

    # 保存が失敗したときに未保存のイベントを失わないよう、成功後にだけ消去する。
    reservation.clear_events
    # CQS のコマンドとして完遂する。成功値やエンティティを返さず、失敗は例外で伝える。
    nil
  end

  private

  # 完全な初期化: 必要な依存は必須にし、文脈や今回操作する予約は固定しない。
  # 実際のリポジトリを受け取り、サービスロケータや保存先の詳細を持ち込まない。
  # get_by_id(id:) は保存状態から独立した、未保存イベントのない Reservation を返す。
  # 対象がない場合は例外。取得した予約の変更だけで保存状態は変わらない契約とする。
  # save(id:, reservation:, events:) は識別子の一致を確かめ、予約とイベントを一緒に保存する。
  # 成功は nil、失敗は例外。保存結果は、作業中の予約やイベントを後で変更しても変わらない。
  def initialize(reservations:)
    # 依存は初期化時に固定し、仕事のたびに取得役を選び直す責務を持ち込まない。
    # 依存の契約は組み立て側が保証する。初期化中に取得・保存・接続を始めない。
    @reservations = reservations
    # 自身の全プロパティを固定する。依存先まで再帰的に freeze するものではない。
    freeze
  end
end
