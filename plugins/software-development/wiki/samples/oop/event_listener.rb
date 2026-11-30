# frozen_string_literal: true

# 取消そのものと、その結果を知らせる二次的な仕事を分ける。
# 継承による拡張は行わず、送信方法の違いは注入する依存で表す。
class NotifyReservationContact
  # クラス名は行うこと、受信メソッド名は契機となる出来事を表す。
  # ディスパッチャは保存済みの ReservationCancelled をこの操作へ1個ずつ渡す契約。
  # このメソッド自体は登録・配送を実装せず、同期・非同期や保存との原子性も保証しない。
  def when_reservation_cancelled(event)
    # イベントの実装は省略。reservation_id・user・occurred_at を持つ事実を受け取る。
    # 保存・配送形式の解釈は復元側が担い、確認済みのイベントを受け取る。
    # 識別子は有効な String という契約を信頼し、基本検証を繰り返さない。
    reservation_id = event.reservation_id

    # 取消の可否は事実を記録する前に判断済み。受信時に予約を再取得して判定し直さない。
    # event.user は操作した人であり通知先ではない。event.occurred_at も送信時刻ではない。
    # 今回は予約番号だけを使い、利用しないフィールドの検証や現在の文脈の取得は行わない。

    # CQS: コマンドの内部から、副作用のないクエリーで必要な情報を取得してよい。
    # 問い合わせの手順を利用者へ公開する必要はないので、リスナに公開クエリーを足さない。
    # 通知先は取得時点のものを使い、取消時点の宛先を再現する保証はしない。
    email = @contacts.email_for(reservation_id: reservation_id)

    # 未登録の通知先は正常な処理不要。取得障害を「通知先なし」に変換してはいけない。
    return if email.nil?

    # 文面や通信の詳細は送信サービスへ委ね、主要な取消処理の依存を増やさない。
    # 同じイベントの再受信は再送信になり得る。送信済み一覧を自身に蓄積せず、
    # 必要な重複対策は配送側・送信側の契約で扱う。
    @notifications.send_cancellation(to: email, reservation_id: reservation_id)

    # コマンドは答えを返さず、取得・送信の失敗は例外のまま伝える。
    # 送信後に通信が失敗する場合もあり、例外が出たことだけでは未送信と断定できない。
    nil
  end

  private

  # 完全な初期化: 必要な依存は必須にし、今回のイベントや現在の利用者は保持しない。
  # サービスロケータではなく直接使う相手を受け取り、生成後の再設定は公開しない。
  # contacts.email_for(reservation_id:) は取消後も妥当なメールアドレスの文字列を取得でき、
  # 未登録なら nil、取得障害なら例外とする。副作用は発生させない。
  # notifications.send_cancellation(to:, reservation_id:) は取消案内を送信し、
  # 正常終了は nil、実行失敗は例外とする。これらの実装はこのリスナの責務ではない。
  def initialize(contacts:, notifications:)
    # 依存の契約は組み立て側が保証する。構築時には取得・送信・配送先への登録を始めない。
    @contacts = contacts
    @notifications = notifications
    # 依存の参照を固定し、呼び出しごとの入力や途中の結果は局所変数に留める。
    # 自身の不変性と外部への副作用は両立する。依存先まで再帰的に freeze するわけではない。
    freeze
  end
end
