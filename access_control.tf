# ACG는 서버 단위로 거르는 두 번째 층이다.
# 원칙: 각 계층은 바로 앞 계층에서 오는 요청만 받는다.
#
#   인터넷 → 로드밸런서 → web → app → (db는 다음 단계에서 추가)
#   관리자 → bastion → web, app
#
# 규칙에 주소 대신 상대 ACG를 적어서, 서버가 늘거나 주소가 바뀌어도 규칙을 고칠 필요가 없게 했다.

resource "ncloud_access_control_group" "bastion" {
  name        = "${var.name_prefix}-bastion-acg"
  vpc_no      = ncloud_vpc.main.id
  description = "관리용 서버"
}

resource "ncloud_access_control_group" "web" {
  name        = "${var.name_prefix}-web-acg"
  vpc_no      = ncloud_vpc.main.id
  description = "웹 서버"
}

resource "ncloud_access_control_group" "app" {
  name        = "${var.name_prefix}-app-acg"
  vpc_no      = ncloud_vpc.main.id
  description = "앱 서버"
}

resource "ncloud_access_control_group_rule" "bastion" {
  access_control_group_no = ncloud_access_control_group.bastion.id

  inbound {
    protocol    = "TCP"
    ip_block    = var.admin_cidr
    port_range  = "22"
    description = "관리자 주소에서 오는 SSH"
  }

  outbound {
    protocol                       = "TCP"
    source_access_control_group_no = ncloud_access_control_group.web.id
    port_range                     = "22"
    description                    = "web 서버로 가는 SSH"
  }

  outbound {
    protocol                       = "TCP"
    source_access_control_group_no = ncloud_access_control_group.app.id
    port_range                     = "22"
    description                    = "app 서버로 가는 SSH"
  }
}

resource "ncloud_access_control_group_rule" "web" {
  #checkov:skip=CKV_NCP_3:패키지를 받으려면 443과 DNS는 밖으로 나가야 한다. 포트 두 개로 한정했고 NAT Gateway를 거친다.
  access_control_group_no = ncloud_access_control_group.web.id

  # 로드밸런서에는 ACG가 붙지 않아서 로드밸런서 전용 서브넷 범위로 지정한다.
  inbound {
    protocol    = "TCP"
    ip_block    = local.subnet_cidrs["lb"]
    port_range  = "80"
    description = "로드밸런서에서 오는 요청"
  }

  inbound {
    protocol                       = "TCP"
    source_access_control_group_no = ncloud_access_control_group.bastion.id
    port_range                     = "22"
    description                    = "bastion에서 오는 SSH"
  }

  outbound {
    protocol                       = "TCP"
    source_access_control_group_no = ncloud_access_control_group.app.id
    port_range                     = tostring(var.app_port)
    description                    = "app 서버로 넘기는 요청"
  }

  outbound {
    protocol    = "TCP"
    ip_block    = "0.0.0.0/0"
    port_range  = "443"
    description = "패키지 저장소 (NAT Gateway 경유)"
  }

  outbound {
    protocol    = "UDP"
    ip_block    = "0.0.0.0/0"
    port_range  = "53"
    description = "DNS"
  }
}

resource "ncloud_access_control_group_rule" "app" {
  #checkov:skip=CKV_NCP_3:패키지와 외부 API 때문에 443과 DNS는 밖으로 나가야 한다. 포트 두 개로 한정했고 NAT Gateway를 거친다.
  access_control_group_no = ncloud_access_control_group.app.id

  inbound {
    protocol                       = "TCP"
    source_access_control_group_no = ncloud_access_control_group.web.id
    port_range                     = tostring(var.app_port)
    description                    = "web 서버에서 오는 요청"
  }

  inbound {
    protocol                       = "TCP"
    source_access_control_group_no = ncloud_access_control_group.bastion.id
    port_range                     = "22"
    description                    = "bastion에서 오는 SSH"
  }

  outbound {
    protocol    = "TCP"
    ip_block    = "0.0.0.0/0"
    port_range  = "443"
    description = "패키지 저장소와 외부 API (NAT Gateway 경유)"
  }

  outbound {
    protocol    = "UDP"
    ip_block    = "0.0.0.0/0"
    port_range  = "53"
    description = "DNS"
  }
}
