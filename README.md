# secure-three-tier-infra

NAVER Cloud Platform에 3계층(web, app, db) 서비스를 올리기 위한 인프라를 Terraform으로 작성한 저장소입니다.

팀 프로젝트에서 클라우드와 보안을 맡으면서 끝내지 못한 부분이 있었습니다. 같은 구조를 혼자 처음부터 다시 설계하면서 그 부분까지 채워 보려고 만들었습니다. 팀 저장소의 코드는 가져오지 않았고 모두 새로 작성했습니다.

## 현재 상태

직접 확인한 것과 아직 확인하지 못한 것을 나눠 적습니다.

| 항목 | 상태 |
|---|---|
| VPC, 서브넷 6개, NAT Gateway, 라우팅 | 코드 작성 |
| Network ACL, ACG | 코드 작성 |
| `terraform validate` | 통과 |
| `terraform test` (설계 규칙 7건) | 통과 |
| checkov 보안 설정 검사 | 통과 34건, 실패 0건, 사유를 적고 제외 5건 |
| 실제 클라우드에 적용 | 아직 하지 않았습니다 |
| 서버, 로드밸런서, DB | 아직 작성하지 않았습니다 |

실제 환경에 적용해 보기 전이라, Network ACL 규칙처럼 적용해 봐야 알 수 있는 부분은 틀렸을 수 있습니다. 적용한 뒤에 결과를 이 표에 반영하겠습니다.

## 구조

```
인터넷
  │ 443, 80
  ▼
[lb 서브넷]       로드밸런서 전용              공개
  │ 80
  ▼
[web 서브넷]      웹 서버                      사설 ── NAT Gateway로만 외부 접속
  │ 8080
  ▼
[app 서브넷]      앱 서버                      사설 ── NAT Gateway로만 외부 접속
  │ 3306 (다음 단계)
  ▼
[db 서브넷]       DB                           사설 ── 외부로 나가는 경로 없음

관리자 ─ 22 ─▶ [bastion 서브넷] ─ 22 ─▶ web, app
```

| 서브넷 | 주소 범위 (기본값) | 종류 | 용도 |
|---|---|---|---|
| lb | 10.10.0.0/24 | 공개 | 로드밸런서 전용 |
| bastion | 10.10.1.0/24 | 공개 | 관리용 서버 |
| nat | 10.10.2.0/24 | 공개 | NAT Gateway 전용 |
| web | 10.10.10.0/24 | 사설 | 웹 서버 |
| app | 10.10.20.0/24 | 사설 | 앱 서버 |
| db | 10.10.30.0/24 | 사설 | DB |

## 설계하면서 지킨 것

**각 계층은 바로 앞 계층의 요청만 받습니다.**
web은 로드밸런서 서브넷에서 오는 80번만, app은 web에서 오는 8080번만 받습니다. 규칙에는 주소 대신 상대 ACG를 적어서, 서버가 늘어나도 규칙을 고치지 않아도 됩니다.

**SSH는 한 곳으로만 들어옵니다.**
밖에서 SSH로 들어올 수 있는 서버는 bastion 하나이고, 허용 주소인 `admin_cidr`에는 기본값을 두지 않았습니다. `0.0.0.0/0`이나 `/24`보다 넓은 범위를 넣으면 plan 단계에서 거부됩니다.

**DB는 밖으로 나가는 경로가 없습니다.**
NAT Gateway로 가는 라우팅은 web, app 서브넷에만 연결했습니다.

**인터넷에 여는 포트 범위를 좁혔습니다.**
Network ACL은 상태를 기억하지 않아서 응답이 돌아올 포트를 따로 열어야 합니다. 처음에는 1024번부터 열었는데, 검사 도구가 3389번 같은 관리 포트까지 인터넷에 열린다고 알려 줬습니다. 서버가 있는 서브넷은 리눅스가 실제로 쓰는 32768번 이상만 열도록 고쳤고, 범위를 좁힐 수 없는 NAT Gateway 서브넷은 따로 떼어 냈습니다.

**인증 정보는 코드에 적지 않습니다.**
API 키는 환경 변수에서 읽고, 실제 값이 들어가는 `terraform.tfvars`와 상태 파일은 `.gitignore`에 넣었습니다.

위 규칙은 `tests/network.tftest.hcl`에 테스트로 적어 두었습니다. 누군가 규칙을 어기는 방향으로 코드를 바꾸면 테스트가 실패합니다. 공급자를 가짜로 바꿔 끼워서 돌리기 때문에 인증 키가 없어도 실행됩니다.

## 검사에서 제외한 항목

검사 도구가 지적했지만 고치지 않은 항목은 코드에 사유를 적어 두었습니다.

| 검사 | 위치 | 제외한 이유 |
|---|---|---|
| 외부행 `0.0.0.0/0` 허용 | web, app의 ACG | 패키지를 받으려면 443번과 DNS는 밖으로 나가야 합니다. 포트 두 개로 한정했습니다. |
| 3389번 인바운드 허용 | nat 서브넷의 Network ACL | 서버가 없는 서브넷이고, NAT Gateway의 응답 포트 범위 전체가 필요합니다. |
| 공개 서브넷용 라우트 테이블 | web, app의 라우팅 연결 | 사설 서브넷용 연결이라 해당하지 않습니다. |

## 실행 방법

검증과 테스트는 클라우드 계정 없이 할 수 있습니다.

```bash
terraform init
terraform validate
terraform test
```

보안 설정 검사는 checkov를 설치한 뒤 실행합니다.

```bash
checkov -d . --config-file .checkov.yaml
```

저장소에 올리면 GitHub Actions가 서식 확인과 위 검사들을 자동으로 실행하도록 설정해 두었습니다. 이 자동 검사는 아직 GitHub에서 돌려 보지 않았습니다.

실제로 만들 때는 본인 계정의 API 키와 접속 주소가 필요합니다.

```bash
export NCLOUD_ACCESS_KEY="..."
export NCLOUD_SECRET_KEY="..."

cp terraform.tfvars.example terraform.tfvars
# terraform.tfvars에서 admin_cidr을 본인 공인 주소로 바꿉니다

terraform plan
terraform apply
```

확인이 끝나면 바로 지웁니다.

```bash
terraform destroy
```

> NAT Gateway는 켜 둔 시간만큼 요금이 나옵니다. 이후 단계에서 추가할 로드밸런서, 서버, DB도 같습니다. 확인이 끝나면 `terraform destroy`로 지우고, 콘솔에서 남은 리소스가 없는지 한 번 더 확인하시기 바랍니다.

## 파일 구성

| 파일 | 내용 |
|---|---|
| `versions.tf`, `providers.tf` | Terraform과 공급자 버전, 공급자 설정 |
| `variables.tf` | 입력값과 입력값 검증 |
| `locals.tf` | 서브넷 배치 |
| `network.tf` | VPC, 서브넷, NAT Gateway, 라우팅 |
| `network_acl.tf` | 서브넷 경계에서 거르는 Network ACL (edge, nat, private) |
| `access_control.tf` | 서버 단위로 거르는 ACG |
| `tests/network.tftest.hcl` | 설계 규칙 테스트 |
| `.checkov.yaml` | 보안 설정 검사 설정 |
| `.github/workflows/terraform.yml` | 자동 검사 |

## 남은 일

- 서버(bastion, web, app)와 초기 설정 스크립트
- 로드밸런서와 HTTPS 인증서
- DB와 DB 접근 규칙
- 비밀값을 관리형 저장소에서 읽도록 바꾸기
- 상태 파일을 원격 저장소에 두고 잠금 걸기
- 실제 환경에 한 번 적용하고 결과 기록하기
