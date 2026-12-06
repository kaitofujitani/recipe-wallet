# ログインの確認（API 設計書 2.1）
# Rails の `rails generate authentication` が作ったものを、JSON の API 向けに直した
module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
  end

  class_methods do
    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
    end
  end

  private
    def authenticated?
      resume_session.present?
    end

    def require_authentication
      resume_session || render_error(:unauthorized, "UNAUTHENTICATED", "ログインしてください")
    end

    def resume_session
      Current.session ||= find_session_by_cookie&.tap { |login_session| extend_session(login_session) }
    end

    def find_session_by_cookie
      id = cookies.signed[:session_id]
      return if id.blank?

      login_session = Session.find_by(id:)
      return login_session if login_session && !login_session.expired?

      # 期限が切れたセッションは消す
      login_session&.destroy
      nil
    end

    # 使うたびに、セッションと Cookie の期限を延ばす
    def extend_session(login_session)
      login_session.touch
      write_session_cookie(login_session)
    end

    # ログインのたびにセッションを新しく作り、ID を変える（セッション固定攻撃を防ぐ）
    def start_new_session_for(user)
      terminate_session if authenticated?
      user.sessions.expired.delete_all

      user.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip).tap do |login_session|
        Current.session = login_session
        write_session_cookie(login_session)
        reset_csrf_token(request)
      end
    end

    def terminate_session
      Current.session.destroy
      Current.session = nil
      cookies.delete(:session_id)
      reset_csrf_token(request)
    end

    def write_session_cookie(login_session)
      cookies.signed[:session_id] = {
        value: login_session.id,
        expires: Session::TTL.from_now,
        httponly: true,
        same_site: :lax,
        secure: Rails.env.production?
      }
    end
end
