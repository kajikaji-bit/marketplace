# frozen_string_literal: true

require "erb"

# 一件のメモを端末へ表示するための本文を組み立てるビューモデル。
# 継承による拡張は行わず、別の表示先や別の体裁には別のビューモデルを用意する。
class NoteView
  # CQS のクエリー: 組み立て済みの本文を返し、組み立て直しや追加取得は行わない。
  # 表示先への書き込みは行わず、どこへ出すかは受け取った側が決める。
  def body
    @body
  end

  private

  # 完全な初期化: 表示に必要な値をすべて受け取り、生成後の設定を要求しない。
  # 取得はリードモデルリポジトリなどの依頼先で終えており、取得先への依存は持たない。
  # 誰の何を表示するかの判断は呼び出し側に残し、自身は体裁だけを引き受ける。
  def initialize(name:, text:, tags:, reminder:)
    # 体裁はこのクラスの中だけに置き、表示の変更が呼び出し側へ波及しないようにする。
    # 端末向けの本文なのでエスケープしない。HTML など別の表示先へ出すなら、
    # その表示先に合うエスケープを行う別のビューモデルを用意する。
    template = ERB.new(<<~'BODY', trim_mode: "-")
      メモ: <%= name %>

      <%= text %>
      <%- if tags.any? -%>

      タグ: <%= tags.join("、") %>
      <%- end -%>
      <%- if reminder -%>

      次に見直す日: <%= reminder %>
      <%- end -%>
    BODY

    # 受け取った値は組み立てにだけ使い、自身には組み立てた本文だけを残す。
    # 元のメモが後から変わっても、この本文は表示した時点の内容のままである。
    @body = template.result_with_hash(name: name, text: text, tags: tags, reminder: reminder)
    # 文字列は個別に固定する。オブジェクトの freeze は保持する文字列までは固定しない。
    @body.freeze
    # 自身を固定し、組み立て直し・取得・出力は公開しない。
    freeze
  end
end
