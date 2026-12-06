require "rails_helper"

# テストの環境では CSRF の確認が止めてあるので、ここだけ有効にして確かめる（API 設計書 2.3）
RSpec.describe "CSRF 対策", type: :request do
  around do |example|
    original = ApplicationController.allow_forgery_protection
    ApplicationController.allow_forgery_protection = true
    example.run
  ensure
    ApplicationController.allow_forgery_protection = original
  end

  before { create(:user, username: "taro", password: "password123") }

  let(:credentials) { { username: "taro", password: "password123" } }

  it "ヘッダー X-CSRF-Token がなければ 403" do
    get "/api/auth/me"
    post "/api/auth/login", params: credentials, as: :json

    expect(response).to have_http_status(:forbidden)
    expect(response.parsed_body["code"]).to eq "CSRF_INVALID"
  end

  it "Cookie CSRF-TOKEN の値をヘッダーに付ければ通る" do
    get "/api/auth/me"
    token = response.cookies["CSRF-TOKEN"]

    post "/api/auth/login", params: credentials, as: :json, headers: { "X-CSRF-Token" => token }

    expect(response).to have_http_status(:ok)
  end

  it "ログインすると、トークンが変わり、前のトークンは使えなくなる" do
    get "/api/auth/me"
    old_token = response.cookies["CSRF-TOKEN"]
    post "/api/auth/login", params: credentials, as: :json, headers: { "X-CSRF-Token" => old_token }
    new_token = response.cookies["CSRF-TOKEN"]

    post "/api/auth/logout", as: :json, headers: { "X-CSRF-Token" => old_token }
    expect(response).to have_http_status(:forbidden)

    post "/api/auth/logout", as: :json, headers: { "X-CSRF-Token" => new_token }
    expect(response).to have_http_status(:no_content)
  end
end
