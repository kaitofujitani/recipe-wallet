require "rails_helper"

# /api 以外の URL には画面の index.html を返す（インフラ構成書 5.1）
RSpec.describe "画面の index.html", type: :request do
  around do |example|
    Dir.mktmpdir do |dir|
      @public_dir = Pathname(dir)
      example.run
    end
  end

  before { allow(Rails).to receive(:public_path).and_return(@public_dir) }

  it "画面の URL を直接開くと、ログインしていなくても index.html を返し、キャッシュさせない" do
    @public_dir.join("index.html").write("<!DOCTYPE html><title>recipe-wallet</title>")

    get "/recipes/5"

    expect(response).to have_http_status(:ok)
    expect(response.media_type).to eq "text/html"
    expect(response.body).to include "<title>recipe-wallet</title>"
    expect(response.headers["cache-control"]).to eq "no-cache"
  end

  it "/api の知らない URL には index.html を返さない" do
    @public_dir.join("index.html").write("<!DOCTYPE html><title>recipe-wallet</title>")

    get "/api/unknown"

    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include "<title>recipe-wallet</title>"
  end

  it "index.html がなければ（開発中）404" do
    get "/recipes"

    expect(response).to have_http_status(:not_found)
  end
end
