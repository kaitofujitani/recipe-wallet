# 受け取った JSON の項目名を snake_case に変えてからコントローラーに渡す（API 設計書 6.4）
# 例: cookedOn → cooked_on
ActionDispatch::Request.parameter_parsers[:json] = lambda do |raw_post|
  data = ActiveSupport::JSON.decode(raw_post)
  data = { _json: data } unless data.is_a?(Hash)
  data.deep_transform_keys { |key| key.to_s.underscore }
end
