locals {
  # 서브넷 하나가 하나의 역할만 맡는다.
  # type  : PUBLIC이면 인터넷 게이트웨이와 연결되고, PRIVATE이면 연결되지 않는다.
  # usage : GEN 일반 서버, LOADB 로드밸런서 전용, NATGW NAT Gateway 전용
  subnets = {
    lb      = { index = 0, type = "PUBLIC", usage = "LOADB", acl = "edge" }
    bastion = { index = 1, type = "PUBLIC", usage = "GEN", acl = "edge" }
    nat     = { index = 2, type = "PUBLIC", usage = "NATGW", acl = "nat" }
    web     = { index = 10, type = "PRIVATE", usage = "GEN", acl = "private" }
    app     = { index = 20, type = "PRIVATE", usage = "GEN", acl = "private" }
    db      = { index = 30, type = "PRIVATE", usage = "GEN", acl = "private" }
  }

  subnet_cidrs = { for name, s in local.subnets : name => cidrsubnet(var.vpc_cidr, 8, s.index) }

  network_acl_ids = {
    edge    = ncloud_network_acl.edge.id
    nat     = ncloud_network_acl.nat.id
    private = ncloud_network_acl.private.id
  }

  # Network ACL은 상태를 기억하지 않아서, 밖으로 나간 연결의 응답이 돌아올 포트를 따로 열어야 한다.
  # 리눅스 서버가 연결을 시작할 때 쓰는 포트 범위(32768 이상)만 연다.
  # 1024부터 열면 3389 같은 관리 포트까지 인터넷에 열리게 된다.
  server_reply_ports = "32768-65535"

  # NAT Gateway는 주소를 바꿔 주면서 1024 이상 전체를 쓸 수 있어 범위를 좁히지 않는다.
  nat_reply_ports = "1024-65535"
}
