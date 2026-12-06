# 作った日・買った日のような日付を確かめる（例: past_date: { label: "作った日" }）
# - YYYY-MM-DD の形の、正しい日付であること（2026-02-30 のような、ない日付は不可）
# - 未来の日付でないこと。「今日」は日本の時間で決める（config.time_zone）
class PastDateValidator < ActiveModel::EachValidator
  FORMAT = /\A\d{4}-\d{2}-\d{2}\z/

  def validate_each(record, attribute, value)
    label = options.fetch(:label)
    raw = record.read_attribute_before_type_cast(attribute)

    if raw.blank?
      record.errors.add(attribute, "#{label}を入力してください")
    # Rails は「12/5」のような形も日付にしてしまうので、送られてきたままの文字で形を確かめる
    elsif value.nil? || (raw.is_a?(String) && !raw.match?(FORMAT))
      record.errors.add(attribute, "#{label}は正しい日付にしてください")
    elsif value > Date.current
      record.errors.add(attribute, "#{label}に未来の日付は入れられません")
    end
  end
end
