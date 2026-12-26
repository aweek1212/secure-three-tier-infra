# 실제 클라우드에 아무것도 만들지 않고 설계 규칙을 확인하는 테스트.
# 공급자를 가짜로 바꿔 끼워서 인증 키 없이 돌아간다.
#
#   terraform test

mock_provider "ncloud" {}

variables {
  admin_cidr = "203.0.113.10/32"
}

run "subnet_layout" {
  command = plan

  assert {
    condition     = length(ncloud_subnet.this) == 6
    error_message = "서브넷은 lb, bastion, nat, web, app, db 여섯 개여야 한다."
  }

  assert {
    condition     = alltrue([for name in ["web", "app", "db"] : ncloud_subnet.this[name].subnet_type == "PRIVATE"])
    error_message = "web, app, db 서브넷은 인터넷과 직접 연결되지 않는 PRIVATE이어야 한다."
  }

  assert {
    condition     = length(distinct([for s in ncloud_subnet.this : s.subnet])) == 6
    error_message = "서브넷 주소 범위가 서로 겹치면 안 된다."
  }

  assert {
    condition     = ncloud_subnet.this["db"].subnet == "10.10.30.0/24"
    error_message = "기본 설정에서 db 서브넷은 10.10.30.0/24여야 한다."
  }
}

run "db_has_no_route_to_internet" {
  command = plan

  assert {
    condition     = !contains(keys(ncloud_route_table_association.private), "db")
    error_message = "db 서브넷은 NAT Gateway로 나가는 경로에 연결하면 안 된다."
  }

  assert {
    condition     = toset(keys(ncloud_route_table_association.private)) == toset(["web", "app"])
    error_message = "NAT Gateway 경로는 web, app 서브넷에만 연결한다."
  }
}

run "only_bastion_accepts_ssh_from_outside" {
  command = plan

  assert {
    condition = alltrue([
      for r in ncloud_access_control_group_rule.bastion.inbound : r.ip_block == var.admin_cidr
    ])
    error_message = "bastion은 관리자 주소에서 오는 연결만 받아야 한다."
  }

  assert {
    condition = alltrue([
      for r in ncloud_access_control_group_rule.web.inbound : r.ip_block != "0.0.0.0/0"
    ])
    error_message = "web 서버는 인터넷에서 직접 오는 연결을 받으면 안 된다."
  }

  assert {
    condition = alltrue([
      for r in ncloud_access_control_group_rule.app.inbound : r.ip_block == null
    ])
    error_message = "app 서버는 주소가 아니라 ACG로 지정한 상대에게서만 요청을 받아야 한다."
  }
}

run "rejects_ssh_open_to_everyone" {
  command = plan

  variables {
    admin_cidr = "0.0.0.0/0"
  }

  expect_failures = [var.admin_cidr]
}

run "rejects_wide_admin_range" {
  command = plan

  variables {
    admin_cidr = "10.0.0.0/8"
  }

  expect_failures = [var.admin_cidr]
}

run "rejects_malformed_admin_cidr" {
  command = plan

  variables {
    admin_cidr = "not-an-address"
  }

  expect_failures = [var.admin_cidr]
}

run "private_subnets_take_new_connections_only_from_known_tiers" {
  command = plan

  # 인터넷 전체에 열린 규칙은 응답용 포트 범위뿐이어야 한다.
  assert {
    condition = alltrue([
      for r in ncloud_network_acl_rule.private.inbound : r.port_range == "32768-65535" if r.ip_block == "0.0.0.0/0"
    ])
    error_message = "사설 서브넷의 Network ACL은 인터넷에서 새로 시작되는 연결을 받으면 안 된다."
  }

  assert {
    condition = alltrue([
      for r in ncloud_network_acl_rule.edge.inbound : r.ip_block == var.admin_cidr if r.port_range == "22"
    ])
    error_message = "edge Network ACL의 SSH는 관리자 주소에서 오는 것만 받아야 한다."
  }
}
