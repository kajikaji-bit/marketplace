# frozen_string_literal: true

# 同じ発注書を追跡するエンティティであり、変更を担うライトモデルでもある。
# 継承による拡張は前提にせず、不変条件と許される状態遷移を自身で守る。
# 在庫情報を読むだけの利用者には、この変更可能な対象ではなく専用のリードモデルを渡す。
# 保存・復元はリポジトリ配下のマッピング処理の責務。その実装は省略する。
# 保存時は @id・@product_id・@quantity・@status を内部状態から読み取り、保存用のゲッタは要求しない。
# @events は状態のマッピング対象に含めない。イベントの配送・保管は状態の保存とは別に扱う。
class PurchaseOrder
  # 識別子・操作主体は確認済みの String、数量は Integer を受け取る。
  # 入力そのものの不正と、現在の状態では許されない操作を区別する。
  class InvalidStateTransition < StandardError; end

  # 名前付きコンストラクタは「発注する」という生成の意味を表す。
  # 初期状態を呼び出し側に選ばせず、完全な初期化を終えた発注書だけを返す。
  def self.place(id:, product_id:, quantity:, user:)
    purchase_order = new(id: id, product_id: product_id, quantity: quantity, status: :ordered)
    # PurchaseOrderPlaced の実装は省略。確認済みの必須引数から不変な事実を作る契約。
    # 基本検証は繰り返さず、可変な値を複製・freeze する。保存・配送は行わない。
    event = PurchaseOrderPlaced.new(
      purchase_order_id: id, product_id: product_id, quantity: quantity,
      user: user.dup.freeze, occurred_at: Time.now.freeze
    )
    # クラス内部の生成処理に限定し、外部から任意のイベントを追加する操作は公開しない。
    purchase_order.instance_variable_set(:@events, [event])
    purchase_order
  end

  def receive(user:)
    # 操作した人は毎回受け取り、入荷の日時はこの操作の中で取得する。
    # 呼び出し側の事前確認に頼らず、自身で二重の入荷記録を防ぐ。
    raise InvalidStateTransition, "入荷済みの発注書は再び入荷できません" if @status == :received

    # PurchaseOrderReceived の実装は省略。以下の必須引数からイミュータブルな事実を作る契約。
    # 確認済みの入力を信頼し、イベントの生成時に保存・配送は行わない。
    # 失敗し得る値を変更前に揃え、構築失敗による部分変更を避ける。
    event = PurchaseOrderReceived.new(
      purchase_order_id: @id, product_id: @product_id, quantity: @quantity,
      user: user.dup.freeze, occurred_at: Time.now.freeze
    )

    # 自身はミュータブルだが、識別子・商品・発注数量はこの操作で差し替えない。
    @status = :received
    @events << event
    # モディファイアはコマンド。状態や記録を戻り値にせず、保存・通知は外側へ委ねる。
    nil
  end

  # クエリーは用途へ絞る。判断に必要なら追加できるが、集計用のゲッタは並べない。
  # イベントは外側へ出来事を伝えるためのもの。保存する現在状態の取り出し口にはしない。
  def release_events
    # 取得と消去を分け、返した配列への操作が内部の記録へ波及しないようにする。
    # 要素もイミュータブルなイベントという契約であり、配列の freeze だけに頼らない。
    @events.dup.freeze
  end

  def clear_events
    # 呼び出し側は状態の保存と必要なイベントの引き渡しが成功してから消去する。
    # 記録の消去は、保存の完了や配送の保証そのものではない。
    @events.clear
    nil
  end

  private

  # 公開の new は状態の復元にも使う。リポジトリが保存済みの値を渡して組み立てる。
  # 新規の発注は place を使うという役割の区別であり、呼び出し元を言語機能で制限はしない。
  def initialize(id:, product_id:, quantity:, status:)
    # 保存形式の解釈は復元側が担い、status は Symbol として受け取る。
    # 確認済みの型でも、新規生成・復元のどちらでも自身の不変条件を守る。
    raise ArgumentError, "発注数量には正の整数を指定してください" unless quantity.positive?
    raise ArgumentError, "状態には未入荷または入荷済みを指定してください" unless [:ordered, :received].include?(status)

    # 識別子を保護し、呼び出し側の文字列変更で別の発注書・商品を指すようにしない。
    @id = id.dup.freeze
    @product_id = product_id.dup.freeze
    @quantity = quantity
    @status = status
    # 復元は新しい業務上の出来事ではない。未処理のイベントは空で始め、履歴を再登録しない。
    @events = []
  end
end
