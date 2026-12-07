require "active_support/core_ext/integer/time"
require_relative "../../lib/origin_verify"

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # public/ のファイル（書き出した画面）は、ブラウザに毎回新しいかを確かめさせる。
  # index.html を長くキャッシュされると、新しい版を公開しても古い画面が出てしまうため。
  # 名前に中身のハッシュが付く /_nuxt/ のファイルは、CloudFront が長くキャッシュする（インフラ構成書 7.1）
  config.public_file_server.headers = { "cache-control" => "no-cache" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  # ブラウザとは CloudFront が HTTPS で話し、EC2 には HTTP で届く。EC2 には CloudFront からしか届かないので、
  # もとは HTTPS で来たとして扱い、Secure 付きの Cookie を出す（インフラ構成書 7.1）
  config.assume_ssl = true

  # CloudFront の秘密のヘッダーが合わないリクエストを断る（インフラ構成書 4.3）。いちばん外側に置く
  config.middleware.insert_before 0, OriginVerify, secret: ENV["ORIGIN_VERIFY_SECRET"]

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [ :request_id ]
  config.logger   = ActiveSupport::TaggedLogging.logger(STDOUT)

  # Change to "debug" to log everything (including potentially personally-identifiable information!).
  config.log_level = ENV.fetch("RAILS_LOG_LEVEL", "info")

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = "/up"

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  # config.cache_store = :mem_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  # config.active_job.queue_adapter = :resque

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [ :id ]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # config.hosts = [
  #   "example.com",     # Allow requests from example.com
  #   /.*\.example\.com/ # Allow requests from subdomains like `www.example.com`
  # ]
  #
  # Skip DNS rebinding protection for the default health check endpoint.
  # config.host_authorization = { exclude: ->(request) { request.path == "/up" } }
end
