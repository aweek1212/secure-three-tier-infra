# 인증 키는 코드에 적지 않는다.
# NCLOUD_ACCESS_KEY, NCLOUD_SECRET_KEY 환경 변수에서 읽는다.
provider "ncloud" {
  region      = var.region
  site        = "public"
  support_vpc = true
}
