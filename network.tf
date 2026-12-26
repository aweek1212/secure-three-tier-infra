resource "ncloud_vpc" "main" {
  name            = "${var.name_prefix}-vpc"
  ipv4_cidr_block = var.vpc_cidr
}

resource "ncloud_subnet" "this" {
  for_each = local.subnets

  name           = "${var.name_prefix}-${each.key}"
  vpc_no         = ncloud_vpc.main.id
  subnet         = local.subnet_cidrs[each.key]
  zone           = var.zone
  subnet_type    = each.value.type
  usage_type     = each.value.usage
  network_acl_no = local.network_acl_ids[each.value.acl]
}

# 사설 서브넷의 서버가 패키지를 받으러 밖으로 나갈 때만 쓰는 출구.
# 밖에서 먼저 들어오는 연결은 이 경로로 들어올 수 없다.
resource "ncloud_nat_gateway" "main" {
  name      = "${var.name_prefix}-nat"
  vpc_no    = ncloud_vpc.main.id
  subnet_no = ncloud_subnet.this["nat"].id
  zone      = var.zone
}

resource "ncloud_route_table" "private" {
  name                  = "${var.name_prefix}-private-rt"
  vpc_no                = ncloud_vpc.main.id
  supported_subnet_type = "PRIVATE"
  description           = "web, app 서브넷의 외부행 트래픽을 NAT Gateway로 보낸다"
}

resource "ncloud_route" "private_to_nat" {
  route_table_no         = ncloud_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  target_type            = "NATGW"
  target_name            = ncloud_nat_gateway.main.name
  target_no              = ncloud_nat_gateway.main.id
}

# db 서브넷은 일부러 연결하지 않는다. DB는 밖으로 나갈 경로가 없다.
resource "ncloud_route_table_association" "private" {
  #checkov:skip=CKV_NCP_22:사설 서브넷용 연결이다. 공개 서브넷은 VPC가 만들 때 함께 생기는 기본 공개 라우트 테이블을 쓴다.
  for_each = toset(["web", "app"])

  route_table_no = ncloud_route_table.private.id
  subnet_no      = ncloud_subnet.this[each.key].id
}
