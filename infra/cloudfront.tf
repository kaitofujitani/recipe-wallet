# CloudFront（インフラ構成書 7章）

# 決まった IP のブラウザだけを通す（提出までは使っていた）。allowed_ips が空なら、この関数は使わない
resource "aws_cloudfront_function" "allow_ips" {
  count = length(var.allowed_ips) > 0 ? 1 : 0

  name    = "${local.name}-allow-ips"
  runtime = "cloudfront-js-2.0"
  comment = "recipe-wallet: allow only listed viewer IPs"
  publish = true
  code = templatefile("${path.module}/templates/allow-ips.js.tftpl", {
    allowed_ips = jsonencode(var.allowed_ips)
  })

  # 関数を消すときは、先に CloudFront の設定から外してから消す。
  # これがないと関数を先に消そうとして、「使われている」と断られる（FunctionInUse）
  lifecycle {
    create_before_destroy = true
  }
}

# AWS が用意している設定（キャッシュしない・Host 以外をすべて送り先に送る）
data "aws_cloudfront_cache_policy" "caching_disabled" {
  name = "Managed-CachingDisabled"
}

data "aws_cloudfront_origin_request_policy" "all_viewer_except_host" {
  name = "Managed-AllViewerExceptHostHeader"
}

# /_nuxt/ のファイルは、名前に中身のハッシュが付くので1年キャッシュする。
# Rails は no-cache を付けて返すので、最小の時間も1年にして上書きする（7.1）
resource "aws_cloudfront_cache_policy" "nuxt_assets" {
  name        = "${local.name}-nuxt-assets"
  comment     = "recipe-wallet: hashed Nuxt assets, cache for 1 year"
  min_ttl     = 31536000
  default_ttl = 31536000
  max_ttl     = 31536000

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_gzip   = true
    enable_accept_encoding_brotli = true

    cookies_config {
      cookie_behavior = "none"
    }
    headers_config {
      header_behavior = "none"
    }
    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

locals {
  origin_id = "ec2"
}

resource "aws_cloudfront_distribution" "main" {
  enabled = true
  comment = local.name
  # 決まった IP だけを通すとき、IPv6 で届くと IPv4 の一覧に当たらず断られてしまうので、IPv4 だけにする
  is_ipv6_enabled = false
  http_version    = "http2and3"
  price_class     = "PriceClass_200" # 北米・ヨーロッパ・アジアの拠点だけ

  # 送り先は EC2 のパブリック DNS 名。起動するたびに変わるので、scripts/start.sh が入れ直す（4.1）。
  # 秘密のヘッダー（X-Origin-Verify）も start.sh が入れる（値を Terraform の state に入れないため）。
  # そのため、作ったあとは Terraform で送り先を変えない（ignore_changes）。
  # EC2 を止めている間は DNS 名が空になり、空のままだと Terraform のチェックで止まるので、仮の名前を入れる（使われない）
  origin {
    origin_id   = local.origin_id
    domain_name = aws_instance.app.public_dns != "" ? aws_instance.app.public_dns : "ec2-stopped.invalid"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # 画面（index.html など）: キャッシュしない
  default_cache_behavior {
    target_origin_id         = local.origin_id
    viewer_protocol_policy   = "redirect-to-https"
    allowed_methods          = ["GET", "HEAD", "OPTIONS"]
    cached_methods           = ["GET", "HEAD"]
    compress                 = true
    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id

    dynamic "function_association" {
      for_each = aws_cloudfront_function.allow_ips
      content {
        event_type   = "viewer-request"
        function_arn = function_association.value.arn
      }
    }
  }

  # API: キャッシュせず、Cookie・クエリ・ヘッダー（Host 以外）をすべて送る
  ordered_cache_behavior {
    path_pattern             = "/api/*"
    target_origin_id         = local.origin_id
    viewer_protocol_policy   = "redirect-to-https"
    allowed_methods          = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods           = ["GET", "HEAD"]
    compress                 = true
    cache_policy_id          = data.aws_cloudfront_cache_policy.caching_disabled.id
    origin_request_policy_id = data.aws_cloudfront_origin_request_policy.all_viewer_except_host.id

    dynamic "function_association" {
      for_each = aws_cloudfront_function.allow_ips
      content {
        event_type   = "viewer-request"
        function_arn = function_association.value.arn
      }
    }
  }

  # 画面の部品（JavaScript・CSS）: 1年キャッシュする
  ordered_cache_behavior {
    path_pattern           = "/_nuxt/*"
    target_origin_id       = local.origin_id
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true
    cache_policy_id        = aws_cloudfront_cache_policy.nuxt_assets.id

    dynamic "function_association" {
      for_each = aws_cloudfront_function.allow_ips
      content {
        event_type   = "viewer-request"
        function_arn = function_association.value.arn
      }
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # https://xxxx.cloudfront.net の証明書をそのまま使う（独自ドメインは買わない）
  viewer_certificate {
    cloudfront_default_certificate = true
  }

  lifecycle {
    ignore_changes = [origin]
  }
}
