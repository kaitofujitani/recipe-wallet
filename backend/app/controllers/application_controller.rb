class ApplicationController < ActionController::API
  # API モードには Cookie と CSRF 対策が入っていないので足す（API 設計書 2.1・2.3）
  include ActionController::Cookies
  include ActionController::RequestForgeryProtection
  include ErrorResponses
  include Authentication

  protect_from_forgery with: :exception
  # テストの環境の設定（allow_forgery_protection = false）は、あとから足した CSRF 対策には自動で当てはまらないので、ここで読む
  self.allow_forgery_protection = Rails.application.config.action_controller.allow_forgery_protection != false
  after_action :write_csrf_cookie

  # JSON をコントローラー名のキーで包み直さない（受け取る項目は params.permit で決める）
  wrap_parameters false

  private
    # 画面の JavaScript が読んで、ヘッダー X-CSRF-Token に付ける。そのため HttpOnly にしない
    def write_csrf_cookie
      cookies["CSRF-TOKEN"] = {
        value: form_authenticity_token,
        same_site: :lax,
        secure: Rails.env.production?
      }
    end
end
