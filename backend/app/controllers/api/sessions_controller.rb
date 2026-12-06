module Api
  # ログイン（A-02）・ログアウト（A-03）・ログイン中のユーザー（A-04）
  class SessionsController < ApplicationController
    allow_unauthenticated_access only: %i[show create]

    def show
      return render_error(:unauthorized, "UNAUTHENTICATED", "ログインしていません") unless authenticated?

      @user = Current.user
      render "api/users/show"
    end

    def create
      user = User.find_by(username: params[:username].to_s)
      return render_locked if user&.locked?

      if user&.authenticate(params[:password].to_s)
        user.reset_failed_logins!
        start_new_session_for(user)
        @user = user
        render "api/users/show"
      else
        record_failure(user)
        # ユーザー名がないときも同じ文言にする（使われているユーザー名を調べられないように）
        render_error(:unauthorized, "UNAUTHENTICATED", "ユーザー名またはパスワードが違います")
      end
    end

    def destroy
      terminate_session
      head :no_content
    end

    private
      def record_failure(user)
        if user
          user.record_failed_login!
        else
          # ユーザーがいないときもパスワードをハッシュ化して、返すまでの時間をそろえる
          User.new(password: params[:password].to_s)
        end
      end

      def render_locked
        render_error(:too_many_requests, "LOGIN_LOCKED",
                     "ログインに続けて失敗したため、15分ほど待ってからやり直してください")
      end
  end
end
