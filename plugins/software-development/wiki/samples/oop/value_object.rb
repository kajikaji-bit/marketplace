# frozen_string_literal: true

require "date"

# 継承による拡張は行わず、異なる意味や制約を持つ値は別の型にする。
class DateRange
  # 日付は確認済みの Date、移動日数は Integer を受け取る。期間の不変条件は自身で守る。
  # 名前付きコンストラクタ: 両端の日付から期間を作るという文脈を表す。
  # 完全な初期化で整合性を保証し、利用者に日付の前後関係を毎回検証させない。
  def self.between(start_date:, end_date:)
    new(start_date: start_date, end_date: end_date)
  end

  # モディファイアには、元を変更する命令と区別できる宣言的な名前を付ける。
  def shifted_by(days:)
    # 不変性を保つモディファイアは別の値を返し、期間の計算を利用者へ分散させない。
    self.class.between(start_date: @start_date + days, end_date: @end_date + days)
  end

  # クエリーは利用者が必要とする問いに絞る。内部のプロパティを一律に公開しない。
  def includes?(date)
    @start_date <= date && date <= @end_date
  end

  def starts_on_or_after?(date)
    @start_date >= date
  end

  # バリューオブジェクトは、別のインスタンスでも構成する値が同じなら等価。
  def ==(other)
    other.instance_of?(self.class) && @start_date == other.start_date && @end_date == other.end_date
  end
  alias eql? ==

  def hash
    [self.class, @start_date, @end_date].hash
  end

  protected

  # 同じ型の比較にだけ使い、利用者へのクエリーとしては公開しない。
  attr_reader :start_date, :end_date

  private

  def initialize(start_date:, end_date:)
    raise ArgumentError, "終了日は開始日以降を指定してください" if end_date < start_date

    # 単なる値の組み立てでは業務上の事実を記録しない。事実の記録は操作を担う側の責務。
    @start_date = start_date.dup.freeze
    @end_date = end_date.dup.freeze
    # 全プロパティと自身をイミュータブルにし、複数の利用者が安全に共有できるようにする。
    freeze
  end

  private_class_method :new
end
