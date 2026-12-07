# 画面（Nuxt で SPA として書き出したもの）の index.html を返す（インフラ構成書 5.1）。
# 画面の URL（/recipes/5 など）を直接開いたり再読み込みしたりしても、画面が出るようにする。
# どの画面を出すかは、ブラウザで動く Nuxt が URL を見て決める。ログインの確認も画面が API を呼んで行うので、ここでは確かめない
class SpaController < ActionController::API
  def index
    index_file = Rails.public_path.join("index.html")
    # 開発中は画面を Vite（5173）が配るので、index.html はない
    return head :not_found unless index_file.exist?

    # 新しい版を公開したら、すぐ画面に反映されるよう、キャッシュさせない（インフラ構成書 7.1）
    response.headers["cache-control"] = "no-cache"
    render file: index_file, layout: false, content_type: "text/html"
  end
end
