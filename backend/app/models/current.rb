# リクエストの間だけ、ログイン中のセッションとユーザーを持つ
class Current < ActiveSupport::CurrentAttributes
  attribute :session
  delegate :user, to: :session, allow_nil: true
end
