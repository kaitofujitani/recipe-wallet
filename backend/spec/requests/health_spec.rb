require "rails_helper"

RSpec.describe "ヘルスチェック", type: :request do
  it "GET /api/health は 200 を返す" do
    get "/api/health"

    expect(response).to have_http_status(:ok)
  end

  it "GET /up も 200 を返す" do
    get "/up"

    expect(response).to have_http_status(:ok)
  end
end
