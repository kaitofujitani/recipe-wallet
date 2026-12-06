# リクエストスペックで、ログインした状態にする
module SignInHelper
  def sign_in(user, password: "password123")
    post "/api/auth/login", params: { username: user.username, password: }, as: :json
    raise "ログインに失敗しました: #{response.status}" unless response.status == 200
  end
end

RSpec.configure do |config|
  config.include SignInHelper, type: :request
end
