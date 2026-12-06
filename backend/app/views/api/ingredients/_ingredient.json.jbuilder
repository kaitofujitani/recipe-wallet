# 量と値段は数として返す（BigDecimal のままだと、JSON では "10.0" のような文字になるため）
json.id ingredient.id
json.name ingredient.name
json.purchase_quantity ingredient.purchase_quantity.to_f
json.unit ingredient.unit
json.purchase_price ingredient.purchase_price
json.unit_price ingredient.unit_price.to_f
