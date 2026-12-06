# 小数の桁数を確かめる（例: decimal_places: { maximum: 2 }）
# Rails は DECIMAL(10,2) の列に入れるときに黙って四捨五入する（0.555 → 0.56）ので、
# 四捨五入される前の、送られてきたままの値で確かめる
class DecimalPlacesValidator < ActiveModel::EachValidator
  def validate_each(record, attribute, _value)
    raw = BigDecimal(record.read_attribute_before_type_cast(attribute).to_s, exception: false)
    return if raw.nil? || raw == raw.round(options.fetch(:maximum))

    record.errors.add(attribute, options[:message] || "小数#{options.fetch(:maximum)}桁までにしてください")
  end
end
