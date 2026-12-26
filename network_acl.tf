# Network ACL은 서브넷 경계에서 거르는 첫 번째 층이다.
# 서버 단위의 세밀한 제어는 access_control.tf의 ACG가 맡는다.
#
# 서브넷 역할에 따라 셋으로 나눴다.
#   edge    : 인터넷에서 연결이 들어오는 곳 (lb, bastion)
#   nat     : NAT Gateway만 있는 곳
#   private : 서버와 DB가 있는 곳 (web, app, db)

# ---------- edge ----------

resource "ncloud_network_acl" "edge" {
  name        = "${var.name_prefix}-edge-nacl"
  vpc_no      = ncloud_vpc.main.id
  description = "lb, bastion 서브넷"
}

resource "ncloud_network_acl_rule" "edge" {
  network_acl_no = ncloud_network_acl.edge.id

  inbound {
    priority    = 100
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "443"
    description = "HTTPS"
  }

  inbound {
    priority    = 110
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "80"
    description = "HTTP. HTTPS로 넘기는 용도"
  }

  inbound {
    priority    = 120
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = var.admin_cidr
    port_range  = "22"
    description = "관리자 주소에서 오는 SSH"
  }

  inbound {
    priority    = 130
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = local.server_reply_ports
    description = "bastion이 밖으로 건 연결의 TCP 응답"
  }

  inbound {
    priority    = 140
    protocol    = "UDP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = local.server_reply_ports
    description = "DNS 같은 UDP 응답"
  }

  inbound {
    priority    = 150
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = var.vpc_cidr
    port_range  = local.nat_reply_ports
    description = "로드밸런서가 web 서버로 건 연결의 응답"
  }

  outbound {
    priority    = 100
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "1-65535"
    description = "TCP 전체"
  }

  outbound {
    priority    = 110
    protocol    = "UDP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "1-65535"
    description = "UDP 전체"
  }
}

# ---------- nat ----------

resource "ncloud_network_acl" "nat" {
  name        = "${var.name_prefix}-nat-nacl"
  vpc_no      = ncloud_vpc.main.id
  description = "nat 서브넷"
}

resource "ncloud_network_acl_rule" "nat" {
  #checkov:skip=CKV_NCP_11:NAT Gateway 서브넷에는 서버가 없어 3389로 받는 서비스가 없다. 응답이 돌아올 포트 범위 전체가 필요하다.
  network_acl_no = ncloud_network_acl.nat.id

  inbound {
    priority    = 100
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = var.vpc_cidr
    port_range  = "443"
    description = "사설 서브넷에서 밖으로 나가는 HTTPS"
  }

  inbound {
    priority    = 110
    protocol    = "UDP"
    rule_action = "ALLOW"
    ip_block    = var.vpc_cidr
    port_range  = "53"
    description = "사설 서브넷에서 밖으로 나가는 DNS"
  }

  inbound {
    priority    = 120
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = local.nat_reply_ports
    description = "NAT Gateway를 거쳐 나간 연결의 TCP 응답"
  }

  inbound {
    priority    = 130
    protocol    = "UDP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = local.nat_reply_ports
    description = "NAT Gateway를 거쳐 나간 UDP 응답"
  }

  outbound {
    priority    = 100
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "1-65535"
    description = "TCP 전체"
  }

  outbound {
    priority    = 110
    protocol    = "UDP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "1-65535"
    description = "UDP 전체"
  }
}

# ---------- private ----------

resource "ncloud_network_acl" "private" {
  name        = "${var.name_prefix}-private-nacl"
  vpc_no      = ncloud_vpc.main.id
  description = "web, app, db 서브넷"
}

resource "ncloud_network_acl_rule" "private" {
  network_acl_no = ncloud_network_acl.private.id

  # 새로 시작되는 연결은 정해진 서브넷에서 정해진 포트로 오는 것만 받는다.
  inbound {
    priority    = 100
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = local.subnet_cidrs["lb"]
    port_range  = "80"
    description = "로드밸런서에서 web으로"
  }

  inbound {
    priority    = 110
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = local.subnet_cidrs["bastion"]
    port_range  = "22"
    description = "bastion에서 오는 SSH"
  }

  inbound {
    priority    = 120
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = local.subnet_cidrs["web"]
    port_range  = tostring(var.app_port)
    description = "web에서 app으로"
  }

  inbound {
    priority    = 130
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = local.subnet_cidrs["app"]
    port_range  = tostring(var.db_port)
    description = "app에서 db로"
  }

  inbound {
    priority    = 140
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = local.server_reply_ports
    description = "서버가 건 연결의 TCP 응답"
  }

  inbound {
    priority    = 150
    protocol    = "UDP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = local.server_reply_ports
    description = "DNS 같은 UDP 응답"
  }

  outbound {
    priority    = 100
    protocol    = "TCP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "1-65535"
    description = "TCP 전체"
  }

  outbound {
    priority    = 110
    protocol    = "UDP"
    rule_action = "ALLOW"
    ip_block    = "0.0.0.0/0"
    port_range  = "1-65535"
    description = "UDP 전체"
  }
}
