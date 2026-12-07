# CloudFront から届いたリクエストだけを通す（インフラ構成書 4.3）。
# CloudFront は EC2 に送るとき、秘密の値を入れたヘッダー X-Origin-Verify を付ける。
# セキュリティグループで CloudFront の IP に絞っても、ほかの人の CloudFront からは届いてしまうので、この値で見分ける。
# 値が合わなければ 403 で断る。例外は、EC2 の中から確かめるヘルスチェック（/up）だけ（中身は「動いている」以外に何も出さない）
class OriginVerify
  HEADER = "HTTP_X_ORIGIN_VERIFY"
  HEALTH_CHECK_PATH = "/up"

  def initialize(app, secret:)
    @app = app
    @secret = secret.to_s
  end

  def call(env)
    return @app.call(env) if env["PATH_INFO"] == HEALTH_CHECK_PATH || verified?(env[HEADER])

    [ 403, { "content-type" => "text/plain; charset=utf-8" }, [ "Forbidden" ] ]
  end

  private
    # 秘密の値が設定されていなければ、すべて断る（設定し忘れたまま、誰でも開ける状態にしない）。
    # 比べるのにかかる時間から値を推測されないよう、secure_compare で比べる
    def verified?(value)
      @secret.present? && value.present? && ActiveSupport::SecurityUtils.secure_compare(value, @secret)
    end
end
