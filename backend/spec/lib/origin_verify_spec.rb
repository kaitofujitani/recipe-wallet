require "rails_helper"
require "origin_verify"

# CloudFront の秘密のヘッダーの確かめ（インフラ構成書 4.3）
RSpec.describe OriginVerify do
  let(:inner_app) { ->(_env) { [ 200, {}, [ "OK" ] ] } }

  def request(path, secret:, header: nil)
    app = described_class.new(inner_app, secret:)
    headers = header ? { "HTTP_X_ORIGIN_VERIFY" => header } : {}
    Rack::MockRequest.new(app).get(path, headers)
  end

  it "ヘッダーの値が合えば通す" do
    expect(request("/api/recipes", secret: "s3cret", header: "s3cret").status).to eq 200
  end

  it "ヘッダーがない・値が違うときは 403 で断る" do
    expect(request("/api/recipes", secret: "s3cret").status).to eq 403
    expect(request("/recipes", secret: "s3cret", header: "wrong").status).to eq 403
  end

  it "秘密の値が設定されていなければ、ヘッダーがあってもすべて断る" do
    expect(request("/api/recipes", secret: nil, header: "").status).to eq 403
    expect(request("/api/recipes", secret: "", header: "anything").status).to eq 403
  end

  it "ヘルスチェック（/up）だけは、ヘッダーがなくても通す" do
    expect(request("/up", secret: "s3cret").status).to eq 200
    expect(request("/api/health", secret: "s3cret").status).to eq 403
  end
end
