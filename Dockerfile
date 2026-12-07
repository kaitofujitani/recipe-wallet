# syntax=docker/dockerfile:1
# check=error=true

# 画面（Nuxt）とサーバー（Rails）を1つのイメージにまとめる（インフラ構成書 5.1）。
# 画面は SPA として書き出し、Rails の public/ に入れて Rails が配る。画面のための Node.js のサーバーは動かさない。
#
# 作り方（リポジトリのルートで）:
#   docker build -t recipe-wallet .
# EC2 は Arm（t4g）なので、AWS に置くイメージは Arm 向けに作る:
#   docker build --platform linux/arm64 -t recipe-wallet .
# 動かすときに渡す環境変数: DB_HOST・DB_USERNAME・DB_PASSWORD・SECRET_KEY_BASE・ORIGIN_VERIFY_SECRET（インフラ構成書 8章）

# Make sure RUBY_VERSION matches the Ruby version in .ruby-version
# （FROM で使う ARG は、最初の FROM より前に書く）
ARG RUBY_VERSION=4.0.10

# ---- 画面を書き出す ----
FROM docker.io/library/node:24-slim AS frontend
WORKDIR /frontend

# 依存パッケージだけ先に入れて、ソースを変えただけのときはこの層をキャッシュから使う。
# postinstall（nuxt prepare）はソースが必要なので、ここでは動かさない
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci --ignore-scripts

COPY frontend/ ./
# .output/public に、index.html と /_nuxt/ のファイルができる
RUN npm run generate


# ---- サーバー（rails new が作った本番用の Dockerfile をもとにしている） ----
FROM docker.io/library/ruby:$RUBY_VERSION-slim AS base

# Rails app lives here
WORKDIR /rails

# Install base packages
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y curl default-mysql-client libjemalloc2 && \
    ln -s /usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2 /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Set production environment variables and enable jemalloc for reduced memory usage and latency.
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test" \
    LD_PRELOAD="/usr/local/lib/libjemalloc.so"

# Throw-away build stage to reduce size of final image
FROM base AS build

# Install packages needed to build gems
# libssl-dev は、MySQL につなぐ trilogy を組み立てるのに使う
RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y build-essential git libssl-dev libyaml-dev pkg-config && \
    rm -rf /var/lib/apt/lists /var/cache/apt/archives

# Install application gems
COPY backend/vendor/* ./vendor/
COPY backend/Gemfile backend/Gemfile.lock ./

RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    # -j 1 disable parallel compilation to avoid a QEMU bug: https://github.com/rails/bootsnap/issues/495
    bundle exec bootsnap precompile -j 1 --gemfile

# Copy application code
COPY backend/ ./

# Precompile bootsnap code for faster boot times.
# -j 1 disable parallel compilation to avoid a QEMU bug: https://github.com/rails/bootsnap/issues/495
RUN bundle exec bootsnap precompile -j 1 app/ lib/

# 書き出した画面を public/ に入れる
COPY --from=frontend /frontend/.output/public/ ./public/


# Final stage for app image
FROM base

# Run and own only the runtime files as a non-root user for security
RUN groupadd --system --gid 1000 rails && \
    useradd rails --uid 1000 --gid 1000 --create-home --shell /bin/bash
USER 1000:1000

# Copy built artifacts: gems, application
COPY --chown=rails:rails --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --chown=rails:rails --from=build /rails /rails

# Entrypoint prepares the database.
# 起動するたびに bin/rails db:prepare を実行し、まだのマイグレーションを流す（インフラ構成書 9.1）
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Thruster が 80 番で受けて、Puma に渡す（Puma のポートは Thruster が環境変数 PORT で伝える）
EXPOSE 80
CMD ["./bin/thrust", "./bin/rails", "server"]
