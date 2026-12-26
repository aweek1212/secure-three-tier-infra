variable "region" {
  description = "리소스를 만들 리전"
  type        = string
  default     = "KR"
}

variable "zone" {
  description = "서브넷과 NAT Gateway를 둘 존"
  type        = string
  default     = "KR-1"
}

variable "name_prefix" {
  description = "모든 리소스 이름 앞에 붙는 접두어"
  type        = string
  default     = "tier3"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,11}$", var.name_prefix))
    error_message = "소문자로 시작하고 소문자, 숫자, 하이픈만 쓴 2~12자여야 합니다."
  }
}

variable "vpc_cidr" {
  description = "VPC 주소 범위. 서브넷은 이 범위를 /24 단위로 나눠 쓴다."
  type        = string
  default     = "10.10.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && tonumber(split("/", var.vpc_cidr)[1]) == 16
    error_message = "올바른 /16 범위여야 합니다. 예: 10.10.0.0/16"
  }
}

variable "admin_cidr" {
  description = "관리용 서버(bastion)에 SSH로 들어올 수 있는 주소. 기본값이 없으므로 반드시 직접 지정한다."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && tonumber(split("/", var.admin_cidr)[1]) >= 24
    error_message = "/24보다 넓은 범위는 받지 않습니다. 0.0.0.0/0처럼 모두에게 여는 값은 쓸 수 없습니다."
  }
}

variable "db_port" {
  description = "DB가 앱 서버의 연결을 받는 포트"
  type        = number
  default     = 3306
}

variable "app_port" {
  description = "앱 서버가 웹 서버의 요청을 받는 포트"
  type        = number
  default     = 8080
}
