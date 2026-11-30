# frozen_string_literal: true

require "pstore"
require "securerandom"

# 連絡先を取り出し、その変更を保存する。住所変更そのものの検証は Contact が担う。
# Contact の実装は省略。new(id:, name:, postal_address:) は確認済みの id と保存値を受け取る。
# name・postal_address の解釈と妥当性を確かめ、無効なら ArgumentError。id は再検証しない契約。
# id・name・postal_address は freeze された文字列を返し、住所変更は新しい文字列への置換とする。
# 継承による拡張は前提にせず、扱う対象や保存先を呼び出しの途中で再設定しない。
class AddressBook
  class ContactNotFound < StandardError; end
  class InvalidStoredContact < StandardError; end

  # 変更対象の取得はクエリーであり、表示用のデータではなくエンティティを返す。
  # 今回の識別子は操作ごとに渡す。利用しない現在時刻や現在の利用者は引数に足さない。
  def get_by_id(id:)
    # 呼び出し側の識別子は確認済みの String。外部の保存記録は別の受付として検証する。
    # CQS: 読み取り専用にし、見つからない連絡先を作成・保存しない。
    # 取得障害を「対象なし」に置き換えず、実際にキーが存在しない場合だけ区別する。
    record = @store.transaction(true) do |store|
      raise ContactNotFound, "連絡先が見つかりません" unless store.root?(id)

      store[id]
    end

    # nil が保存されていた場合も「対象なし」ではなく、不正な保存記録として扱う。
    raise InvalidStoredContact, "連絡先の保存形式が不正です" unless record.is_a?(Hash)

    # 取得のたびに構築し直すので、取得した連絡先の変更が保存状態へ直接漏れない。
    # 例外の変換は復元だけに限定し、ファイルの取得障害まで捕捉しない。
    begin
      Contact.new(id: id, name: record.fetch(:name), postal_address: record.fetch(:postal_address))
    rescue KeyError, ArgumentError => error
      raise InvalidStoredContact, "保存された連絡先が不正です: #{error.message}"
    end
  end

  # 対象の変更と保存は別のコマンド。呼び出しごとの対象を自身の状態に保持しない。
  def save(contact:)
    # 有効な Contact を受け取る内部契約を信頼し、型や値を再検証しない。
    # 不変条件は Contact が保証する。保存先の形への変換だけをここで担う。
    # 保存後の住所変更が保存状態へ漏れないよう、連絡先の参照ではなく、その時点の不変な値を保存する。
    record = { name: contact.name, postal_address: contact.postal_address }

    # 未登録なら追加、登録済みなら置換する。取得から保存までの競合検出は行わないため、
    # 別の利用者による住所変更を、古い内容で上書きする可能性がある。
    @store.transaction do |store|
      store[contact.id] = record
    end

    # この保存の正常終了を完了とし、利用者に追加の保存確定を要求しない。
    # コマンドは答えを返さず、書き込みの失敗は例外で伝える。
    # 途中の障害や停電からの完全な復旧、イベントとの一括保存・配送は保証しない。
    nil
  end

  # 新しい連絡先に使う識別子の生成方法も、利用者から隠す。
  def next_identity
    id = @identities.uuid

    # ランダム生成は識別子の予約や一意制約ではなく、連絡先を保存せずに終わってもよい。
    # 使用済み番号を記録する連番の採番なら CQS の例外となるが、ここでは扱わない。
    id.dup.freeze
  end

  private

  # 完全な初期化: 保存先と生成器は必須。サービスロケータではなく実際に使う相手を渡す。
  # store は連絡先専用の PStore、identities は uuid を持つ生成器（SecureRandom など）。
  # 生成器は有効な識別子 String を返し、生成不能は例外とする。結果の保証を再検証しない。
  # 保存先の準備・安全設定は構築側が担い、利用中に変更しない。
  # PStore は Marshal を使うため、信頼できないファイルを読み込まない。
  # 復元時の値の検証は、安全でないデシリアライズへの対策にはならない。
  def initialize(store:, identities:)
    # 依存の契約は組み立て側が保証する。構築時に取得・保存・採番を始めない。
    @store = store
    @identities = identities
    # 依存の参照は固定し、対象や途中のデータは局所変数に留める。
    # 自身の不変性と保存先の変更は両立する。依存先まで freeze するわけではない。
    freeze
  end
end
