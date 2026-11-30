# frozen_string_literal: true

require "minitest/autorun"
require_relative "../ruby/value_object.sample"

# テストケースの採否と掲載順は、呼び出し側が必要とする仕様と、ドメインにおける重要性から選ぶ。
# コードの複雑さや協力者の多さは、テストケースを増やす理由にしない。
# ここでは日付の包含、開始日の条件、期間の移動を取り上げる。
# 等価性や Hash のキー利用は、これらの仕様とは別に検証する重要性が低いため採用しない。
#
# 古典学派で隔離するのはテストケース同士。DateRange と Date は実物を組み合わせる。
# 値をテストダブルに置き換えると、準備が増えるうえ、実物との組み合わせを検証できなくなる。
class DateRangeTest < Minitest::Test
  # 条件の異なる事実は独立させ、失敗した条件がテストケース名から分かるようにする。
  # 一つのケースで内側・前・後を順に確認すると、最初の失敗で残りの確認が止まる。
  # 入力と期待結果を表にまとめる方法もあるが、ここでは短いケースを個別に読む分かりやすさを優先する。
  # 名前には includes? のような操作名だけでなく、「期間内の日付を含む」という事実を表す。
  def test_a_date_inside_the_period_is_included
    # 日付は現在時刻から作らず具体値で与え、いつ実行しても同じ条件になるようにする。
    period = DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20))

    included = period.includes?(Date.new(2030, 6, 15))

    assert included
  end

  def test_a_date_before_the_period_is_not_included
    period = DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20))

    included = period.includes?(Date.new(2030, 6, 3))

    refute included
  end

  def test_a_date_after_the_period_is_not_included
    period = DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20))

    included = period.includes?(Date.new(2030, 6, 27))

    refute included
  end

  # 真偽を返す問い合わせでは、本体と同じ比較式を期待結果として書かない。
  # 条件と期待する答えを直接示す。実行結果で if 分岐して assert/refute を選ぶと、
  # 本体の答えを追認するだけになり得る。
  def test_a_period_starting_after_the_requested_date_satisfies_the_condition
    period = DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20))

    acceptable = period.starts_on_or_after?(Date.new(2030, 6, 3))

    assert acceptable
  end

  def test_a_period_starting_before_the_requested_date_does_not_satisfy_the_condition
    period = DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 20))

    acceptable = period.starts_on_or_after?(Date.new(2030, 6, 15))

    refute acceptable
  end

  # 一つの操作から必要な結果が二つ生まれるなら、同じケースで両方確認してよい。
  # ここで守る契約は「移動した値が得られ、元の値を共有する呼び出し側には影響しない」。
  # 「1ケース1アサーション」に合わせて二つへ分ける必要はない。
  def test_shifting_returns_a_new_period_and_preserves_the_original
    original = DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 15))
    expected = DateRange.between(start_date: Date.new(2030, 6, 20), end_date: Date.new(2030, 6, 25))

    # 準備・実行・確認は空行で区切り、操作と期待結果を見分けられるようにする。
    # 日付の準備を共通処理へ隠すより、入力と期待結果をその場で比較できることを優先する。
    shifted = original.shifted_by(days: 10)

    # 期待結果に同じ shifted_by や日付加算を書かない。
    # 本体と同じ計算を写すと、同じ誤りを共有してテストが成功するおそれがある。
    # 具体的な日付を仕様から用意し、値全体を比較する。
    # instance_variable_get で内部の日付を取り出すと、実装の詳細に検証が結び付く。
    # 値全体の比較なら、内部表現を変えても同じ期待結果を使える。
    # 比較操作を使うことと、その比較操作自体を検証することは別。等価性の網羅は目的に含めない。
    assert_equal expected, shifted
    assert_equal DateRange.between(start_date: Date.new(2030, 6, 10), end_date: Date.new(2030, 6, 15)), original
  end

  # 終了日が開始日より前なら ArgumentError となるが、専用ケースは設けない。
  # 拒否処理の存在だけで網羅対象を増やすより、期間の問い合わせと移動の仕様を示すことを優先する。
  # 正常な期間の生成は各ケースの準備で使う。これで不正入力の拒否まで保証したとは扱わない。
  #
  # 境界値テストは作らない。日付の包含・開始日の条件は、代表的な入力の期待結果で示す。
  # 両端ちょうどの包含・開始条件の一致・同日の期間まで確認する追加の退行に対する保護より、
  # テスト・スイートの保守のしやすさを優先するため、細かな条件を網羅するケースは採用しない。
  # 代表例の成功が、これらの条件の正しさまで保証するわけではない。
end
