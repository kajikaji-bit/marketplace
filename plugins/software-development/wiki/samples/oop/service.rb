# frozen_string_literal: true

# 継承による拡張は行わず、振る舞いの差は注入するストレージで表す。
class FileCache
  # キー・値は確認済みの String。外部入力の検証は受付側で済ませる。
  def put(key:, value:)
    # キー・値は仕事ごとに受け取り、有効期限は処理時の日時から求める。
    # CQS のコマンドは答えを返さず、副作用を持つ。サービス自身には作業中のデータを残さない。
    @storage.write(key: key, value: value.dup.freeze, expires_at: (Time.now + @ttl_seconds).freeze)
    nil
  end

  def get(key:)
    entry = @storage.read(key: key)
    return nil if entry.nil? || entry.fetch(:expires_at) <= Time.now

    # CQS のクエリー: 情報を返すだけ。期限切れファイルの削除や有効期限の延長はしない。
    # ストレージが持つ文字列を呼び出し側へ直接渡さず、変更の影響を切り離す。
    entry.fetch(:value).dup.freeze
  end

  private

  # 完全な初期化: 依存と設定はすべて必須。
  # ストレージそのものを受け取り、サービスロケータや設定全体を渡させない。
  # 依存の契約は組み立て側が保証し、有効期間は設定の受付としてここで検証する。
  # write(key:, value:, expires_at:) は値と期限の保存を完了して nil、失敗は例外。
  # read(key:) は副作用なく { value: String, expires_at: Time } を返し、未登録だけ nil。
  # 保存形式の検証は取得側が担い、不正や取得障害を不在へ変換しない。
  # 両操作とも入力を変更せず、保存した値が呼び出し側の後の変更に追従しない契約。
  # 例外は未実行や巻き戻しの証拠ではなく、無条件に再試行しない。
  def initialize(storage:, ttl_seconds:)
    raise ArgumentError, "有効期間には正の整数秒を指定してください" unless ttl_seconds.is_a?(Integer) && ttl_seconds.positive?

    # 構築時に接続・ディレクトリ作成・ファイル操作を開始しない。
    @storage = storage
    @ttl_seconds = ttl_seconds
    # 全プロパティを固定する。保存先のファイルが変わっても、このサービス自身は変わらない。
    freeze
  end
end
