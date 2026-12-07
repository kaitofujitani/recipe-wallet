Rails.application.routes.draw do
  # /api はいつも JSON で返す（Accept ヘッダーがなくても、jbuilder のテンプレートを使えるように）
  namespace :api, defaults: { format: :json } do
    # ユーザー登録・ログイン（API 設計書 4.1）
    scope :auth do
      post "register" => "registrations#create"
      post "login" => "sessions#create"
      post "logout" => "sessions#destroy"
      get "me" => "sessions#show"
    end

    # 食材（API 設計書 4.2）
    resources :ingredients, only: %i[index create update destroy]
    # レシピ（API 設計書 4.3）。/recipes/by-ingredients が /recipes/:id（詳細）と取り違えられないよう、先に書く
    get "recipes/by-ingredients" => "recipe_searches#index"
    resources :recipes, only: %i[index show create update destroy]
    # 作った記録（API 設計書 4.4）
    resources :cooking_logs, path: "cooking-logs", only: %i[index show create update destroy]
    # 買い物の記録（API 設計書 4.5）
    resources :purchases, only: %i[index create update destroy]
    # 月ごとの食費（API 設計書 4.6）
    get "reports/monthly" => "reports#monthly"
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check
  # 画面からサーバーにつながるかを確かめる（ログインしなくても使える）
  get "api/health" => "rails/health#show"

  # /api 以外の URL には、画面の index.html を返す（インフラ構成書 5.1）。いちばん最後に書く
  get "*path", to: "spa#index", format: false, constraints: ->(request) { !request.path.start_with?("/api/") }
end
