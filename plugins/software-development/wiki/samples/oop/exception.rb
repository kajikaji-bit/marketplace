# frozen_string_literal: true

# 入力不正：通常は標準の ArgumentError を使い、入力項目ごとの独自例外は定義しない。
# 例：raise ArgumentError, "宛先には空白だけでない文字列を指定してください"
# 引数の不正と、正しい入力でも仕事を遂行できないことは区別する。
# 入力の検証は、外部のデータを受け入れる境界で行う。内部では確認済みの契約を信頼し、
# 同じ検証を繰り返さない。操作時の状態に依存する条件は、その操作を担う場所で守る。

# 単純な独自例外：上位でこの種類の失敗を区別したいだけなら、この定義でよい。
# 例外クラスの名前に Exception を付ける必要はない。名前では、どんな問題なのかを伝える。
# メッセージは利用箇所で指定できる。生成方法を増やすこと自体を目的にしない。
class RecipientRejected < StandardError; end

# 対象情報を受け取る生成方法：失敗した対象を診断に含め、その書式を一か所に集めたいときに使う。
# CouldNot… は遂行できなかった仕事、with_id は生成に必要な情報を表す。
# 実行時の失敗は「すみません、…できませんでした（Sorry, [I] …）」と考えると命名しやすい。
# 「…」を埋める仕事を名前にすれば、要求された仕事を遂行できなかったことが伝わる。
# たとえば CouldNotFindProduct、CouldNotStoreFile、CouldNotConnect のように名付ける。
class CouldNotFindMessage < StandardError
  def self.with_id(id:)
    # ここは外部入力の受付ではなく、検索に使った確認済みの番号を受け取る内部の生成操作。
    # 番号の再検証や検索は行わず、対象不在という失敗の表現に責務を絞る。
    # 診断に必要な対象だけを含め、本文・宛先・認証情報をメッセージへ混ぜない。
    new("メッセージ #{id.inspect} が見つかりませんでした")
  end

  # この例では、自由な文言による生成よりも対象情報を受け取る生成方法を入口にする。
  private_class_method :new
end

# 理由を表す生成方法：無効な操作の理由を、呼び出し側の文言ではなく名前で伝えたいときに使う。
# 引数やロジックの不正を独自の型で区別する必要があるなら、Invalid… が命名の手掛かりになる。
# たとえば InvalidEmailAddress、InvalidTargetPosition、InvalidStateTransition。
# 通常の引数不正には ArgumentError を使い、項目ごとに独自の型へ置き換えない。
class InvalidStateTransition < StandardError
  def self.because_message_was_already_sent
    # 送信済みのメッセージを下書きへ戻せない、という操作の拒否を表す例。
    # 状態の検証は操作する側の責務であり、例外自身は状態を取得・変更しない。
    new("送信済みのメッセージは下書きに戻せません")
  end

  private_class_method :new
end

# 複数の生成方法：同じ型で扱う仕事の失敗に、複数の理由がある場合だけ使う。
# 型で区別するだけなら単純な定義で足りる。すべての例外へこの形を適用しない。
# 理由ごとの対処が必要なら型を分けることも検討し、メッセージの文面で処理を分岐しない。
class CouldNotDeliverMessage < StandardError
  def self.because_server_is_unavailable
    new("送信先サーバを利用できないため、メールを送信できませんでした")
  end

  def self.because_recipient_was_rejected
    new("宛先の受け付けを拒否されたため、メールを送信できませんでした")
  end

  private_class_method :new
end

# 名前付きコンストラクタは例外を生成して返すだけ。送出・捕捉・変換・再試行は利用側の責務。
# 各クラスは定義の選択肢であり、一つの送信処理にすべてを組み込む必要はない。
