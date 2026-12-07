json.array! @rows do |row|
  json.month row.month
  json.total row.total
  json.for_cooking row.for_cooking
  json.other row.other
end
