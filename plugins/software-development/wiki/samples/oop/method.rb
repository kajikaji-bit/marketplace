# frozen_string_literal: true

# クラス内に置くインスタンスメソッドの抜粋。@shipments は構築時に注入済みとする。
# CouldNotFindParcel は所属クラス内の独自例外という契約。クラス・初期化・例外定義は省略する。
def status_for(tracking_number:)
  # 外部入力を受け入れる境界では、必要な前提を使う前に確かめる。
  # 内部の確認済み入力へ同じ検証を繰り返さない。書式の有効性と対象の存在は別の条件。
  raise ArgumentError, "追跡番号には空白だけでない有効な文字列を指定してください" unless tracking_number.is_a?(String) && tracking_number.valid_encoding? && tracking_number.encoding.ascii_compatible? && tracking_number.match?(/\S/)

  # find は配送情報、対象不在なら nil を返す契約。入力や配送情報を変更せず、取得障害は例外。
  # 取得障害を捕捉して「見つからない」へ変換せず、そのまま上位へ伝える。
  shipment = @shipments.find(tracking_number: tracking_number)

  # この操作では対象不在は失敗。取得して初めて分かるため、その直後にガード節で拒否する。
  raise CouldNotFindParcel, "指定した荷物の配送情報が見つかりません" if shipment.nil?

  # 配送情報の status は、有効な配送状況をイミュータブルな文字列で返すクエリーという契約。
  # その保証を重複して検証する事後条件は追加しない。問い合わせの失敗もそのまま伝える。
  # ハッピーパスを本流に残し、答えが得られたら不要な分岐を通さず返す。
  shipment.status
end
