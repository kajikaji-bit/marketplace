# frozen_string_literal: true

# 商品番号ごとの実在庫の個数を表示するためのリードモデル。
# 継承による拡張は行わず、別の表示目的には別の情報構造を用意する。
class StockReport
  def quantities_by_product
    # CQS のクエリー: 取得済みの情報だけを返し、追加取得や再集計は行わない。
    # 空の対応表は報告対象なしを表す。未掲載の商品を在庫0とは解釈しない。
    # 元データの変更には自動追従しない。最新の情報が必要なら別のレポートを取得する。
    # この内容だけで出荷可否を保証せず、更新時の判断はライトモデルに任せる。
    @quantities_by_product
  end

  private

  # 取得・集計はリードモデルリポジトリ、元データの更新は別のサービスが担う。
  # 取得側が解釈した「確認済みの識別子 String → Integer」の Hash を受け取り、保存先の依存は持たない。
  # 完全な初期化で表示に必要な情報を揃え、入力用のデータ転送オブジェクトのように
  # 生成後の設定を要求しない。別の生成文脈がないので名前付きコンストラクタは設けない。
  def initialize(quantities_by_product:)
    snapshot = {}
    quantities_by_product.each do |product_id, quantity|
      # 入力の型は信頼しても、保持する値の不変条件は自身で守る。
      raise ArgumentError, "在庫数には0以上の整数を指定してください" unless quantity >= 0

      # 呼び出し側の文字列を freeze せず、複製したキーを保持して後からの変更を切り離す。
      snapshot[product_id.dup.freeze] = quantity
    end

    # 応答向けなので単純な値を返す。内部の判断向けならバリューオブジェクトを返す形もある。
    # ハッシュだけの浅い freeze では、中の可変な値まで保護できない。
    @quantities_by_product = snapshot.freeze
    # 自身と公開する情報を固定し、入出庫・保存・再読み込み・モディファイアは公開しない。
    freeze
  end
end
