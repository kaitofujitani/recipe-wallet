# エラーのときに返す JSON（API 設計書 1.2）
module ErrorResponses
  extend ActiveSupport::Concern

  included do
    # rescue_from は後に書いたものから当てはめるので、いちばん広い StandardError を先に書く
    rescue_from StandardError, with: :render_internal_error
    rescue_from ActiveRecord::RecordNotFound do
      render_error(:not_found, "NOT_FOUND", "見つかりませんでした")
    end
    rescue_from ActionController::InvalidAuthenticityToken do
      render_error(:forbidden, "CSRF_INVALID", "画面を読み込み直してから、もう一度お試しください")
    end
    rescue_from ActionController::ParameterMissing, ActionDispatch::Http::Parameters::ParseError do
      render_error(:bad_request, "VALIDATION_ERROR", "入力に誤りがあります")
    end
  end

  private
    def render_error(status, code, message, field_errors: nil)
      body = { code:, message: }
      body[:fieldErrors] = field_errors if field_errors
      render json: body, status:
    end

    # 項目ごとのエラーを fieldErrors に入れる。項目名は画面に合わせて camelCase にする
    def render_validation_error(record)
      field_errors = record.errors.map do |error|
        { field: error.attribute.to_s.camelize(:lower), message: error.message }
      end
      render_error(:bad_request, "VALIDATION_ERROR", "入力に誤りがあります", field_errors:)
    end

    # 詳しい理由は画面に出さず、サーバーのログにだけ残す
    def render_internal_error(exception)
      Rails.logger.error([ "#{exception.class}: #{exception.message}", *exception.backtrace&.first(20) ].join("\n"))
      render_error(:internal_server_error, "INTERNAL_ERROR", "サーバーでエラーが起きました。時間をおいてもう一度お試しください")
    end
end
