output "vpc_no" {
  description = "VPC 번호"
  value       = ncloud_vpc.main.id
}

output "subnets" {
  description = "서브넷별 번호와 주소 범위"
  value = {
    for name, s in ncloud_subnet.this : name => {
      subnet_no = s.id
      cidr      = s.subnet
      type      = s.subnet_type
    }
  }
}

output "nat_public_ip" {
  description = "사설 서브넷의 서버가 밖으로 나갈 때 보이는 주소"
  value       = ncloud_nat_gateway.main.public_ip
}

output "access_control_groups" {
  description = "계층별 ACG 번호. 서버를 만들 때 이 값을 붙인다."
  value = {
    bastion = ncloud_access_control_group.bastion.id
    web     = ncloud_access_control_group.web.id
    app     = ncloud_access_control_group.app.id
  }
}
