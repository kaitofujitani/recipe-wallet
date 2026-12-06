require "rails_helper"

RSpec.describe "ユーザー登録・ログイン（A-01〜A-04）", type: :request do
  def register(username: "taro", password: "password123")
    post "/api/auth/register", params: { username:, password: }, as: :json
  end

  def login(username: "taro", password: "password123")
    post "/api/auth/login", params: { username:, password: }, as: :json
  end

  def me
    get "/api/auth/me", as: :json
  end

  describe "POST /api/auth/register" do
    it "登録すると 201 でユーザーを返し、ログインした状態になる" do
      register(username: "Taro")

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to eq("id" => User.last.id, "username" => "taro")

      me
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["username"]).to eq "taro"
    end

    it "パスワードはハッシュにして保存する" do
      register
      expect(User.last.password_digest).not_to include "password123"
    end

    it "入力に誤りがあれば 400 で項目ごとの理由を返す" do
      register(username: "a", password: "short")

      expect(response).to have_http_status(:bad_request)
      body = response.parsed_body
      expect(body["code"]).to eq "VALIDATION_ERROR"
      expect(body["fieldErrors"]).to contain_exactly(
        { "field" => "username", "message" => "ユーザー名は英数字と _ で3〜30文字にしてください" },
        { "field" => "password", "message" => "パスワードは8〜72文字で入力してください" }
      )
    end

    it "大文字・小文字だけが違うユーザー名は 409 にする" do
      create(:user, username: "taro")
      register(username: "TARO")

      expect(response).to have_http_status(:conflict)
      expect(response.parsed_body).to include("code" => "CONFLICT", "message" => "このユーザー名は使われています")
    end
  end

  describe "POST /api/auth/login" do
    let!(:user) { create(:user, username: "taro", password: "password123") }

    it "正しければ 200 でユーザーを返し、ログインした状態になる" do
      login(username: "TARO")

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("id" => user.id, "username" => "taro")
      expect(response.cookies["session_id"]).to be_present
    end

    it "パスワードが違えば 401" do
      login(password: "wrong-password")

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).to include("code" => "UNAUTHENTICATED", "message" => "ユーザー名またはパスワードが違います")
    end

    it "ユーザー名がなくても、パスワードが違うときと同じ 401 と文言を返す" do
      login(username: "nobody")

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body["message"]).to eq "ユーザー名またはパスワードが違います"
    end

    it "5回続けて失敗すると、正しいパスワードでも 429 になり、15分たつとログインできる" do
      5.times { login(password: "wrong-password") }
      expect(response).to have_http_status(:unauthorized)

      login
      expect(response).to have_http_status(:too_many_requests)
      expect(response.parsed_body["code"]).to eq "LOGIN_LOCKED"

      travel 15.minutes + 1.second do
        login
        expect(response).to have_http_status(:ok)
      end
    end

    it "成功すると、失敗した回数を0に戻す" do
      4.times { login(password: "wrong-password") }
      login
      expect(user.reload.failed_login_count).to eq 0
    end

    it "ログインのたびに、セッションを新しく作る" do
      login
      first_id = Session.last.id
      login

      expect(Session.last.id).not_to eq first_id
      expect(Session.exists?(first_id)).to be false
    end
  end

  describe "POST /api/auth/logout" do
    it "204 でセッションを消し、ログインしていない状態にする" do
      create(:user, username: "taro")
      login

      expect { post "/api/auth/logout", as: :json }.to change(Session, :count).by(-1)
      expect(response).to have_http_status(:no_content)

      me
      expect(response).to have_http_status(:unauthorized)
    end

    it "ログインしていなければ 401" do
      post "/api/auth/logout", as: :json
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "GET /api/auth/me" do
    it "ログインしていなければ 401" do
      me

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body["code"]).to eq "UNAUTHENTICATED"
    end

    it "CSRF のトークンを Cookie で渡す" do
      me
      expect(response.cookies["CSRF-TOKEN"]).to be_present
    end
  end

  describe "セッションの期限（最後に使ってから30日）" do
    before do
      create(:user, username: "taro")
      login
    end

    it "使うたびに延びるので、29日ごとに使えば切れない" do
      travel 29.days do
        me
        expect(response).to have_http_status(:ok)
      end
      travel 58.days do
        me
        expect(response).to have_http_status(:ok)
      end
    end

    it "30日を過ぎると、Cookie の期限も切れて 401 になる" do
      travel 30.days + 1.second do
        me
        expect(response).to have_http_status(:unauthorized)
      end
    end

    it "Cookie が残っていても、30日使っていないセッションは 401 にして消す" do
      Session.last.update_column(:updated_at, 30.days.ago - 1.second)

      me
      expect(response).to have_http_status(:unauthorized)
      expect(Session.count).to eq 0
    end
  end
end
