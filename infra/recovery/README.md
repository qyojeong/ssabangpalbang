# EC2 초기화 시 복구 절차

2026-12 서버 초기화 때 실제로 사용한 절차를 정리했다. 명령은 EC2 키(`~/.ssh/K15F104T.pem`)를 가진 사람이 Mac에서 저장소 루트 기준으로 실행한다.

## 평소: 서버 밖에 백업

```bash
bash infra/recovery/backup.sh
```

운영 DB 덤프, `.env.prod`, Compose override, Firebase 키, CI 토큰을 `privateDocs/recovery/secret/`(Git 제외, 권한 600)에 저장한다. 회원 정보와 비밀값이 들어 있으므로 외부에 올리지 않는다. 오래된 백업은 직접 지운다.

## 서버가 초기화됐을 때

| 순서 | 명령 | 하는 일 | 성공 표시 |
|---|---|---|---|
| 1 | `bash infra/recovery/deploy.sh` | Docker·Nginx 설치, 이미지 빌드, 최신 백업으로 DB 복원, 서비스 기동, HTTPS | `DEPLOY_DONE` |
| 2 | `bash infra/recovery/ci-setup.sh` | Jenkins와 Job 3개, Flyway 가드, 자동 배포 타이머 | `CI_CD_READY` |

- 둘 다 다시 실행해도 된다. 테이블이 있는 DB에는 복원하지 않는다.
- 백업이 없으면 `exec/database`의 덤프를 쓴다. 이때 `F104_ENV_SOURCE=<.env.prod 경로>`가 필요하다.
- 외부 키(GMS, S3, 공공데이터) 교체: `bash infra/recovery/deploy.sh --keys`
- 아파트 이미지는 Supabase Storage(`ssabangpalbang-public`)에 있어 서버와 무관하다. 주소는 `.env.prod`의 `APARTMENT_IMAGE_PUBLIC_BASE_URL`이다.

## 구성

| 파일 | 역할 |
|---|---|
| `infra/recovery/remote-setup.sh` | 서버에서 실행되는 복구 단계 |
| `infra/recovery/prepare_env.py` | 운영 환경변수 정리. 키 이름만 출력한다 |
| `infra/ci/jenkins/` | Jenkins 이미지(`f104-jenkins:services-v3`), 설정, `F104-backend-ci` 정의, 설치 스크립트 |
| `infra/cd/host/` | 자동 배포 컨트롤러 `f104-auto-deploy`와 systemd 단위 |

## CI/CD 흐름

1. MR: `F104-flyway-guard`(1분)와 `F104-mr-verify`(5분)가 검사하고 GitLab에 결과를 남긴다.
2. develop 병합: `F104-backend-ci`가 5분마다 확인해 백엔드 테스트·JAR, 관리자 웹, AI 문법을 검사한다.
3. 성공한 커밋만 `f104-cd/requests/<sha>.ready`로 전달된다.
4. `f104-auto-deploy.timer`(1분)가 그 커밋의 `app`·`ai` 이미지를 만들어 교체한다. 새 마이그레이션이 있으면 백업과 격리 예행연습을 먼저 한다. 실패하면 이전 이미지로 되돌리고 같은 커밋은 다시 시도하지 않는다.

PostgreSQL 이미지, Compose, 환경변수, 관리자 웹 공개는 자동으로 바뀌지 않는다.

```bash
# Jenkins 화면: 터널을 연 뒤 http://127.0.0.1:18081 (사용자 admin)
ssh -N -L 18081:127.0.0.1:8081 -i ~/.ssh/K15F104T.pem ubuntu@k15f104.p.ssafy.io
# 배포 상태 / 실패한 커밋 재시도 (서버에서)
f104-auto-deploy --check
f104-auto-deploy --retry-failed
```

Jenkins `admin` 비밀번호는 서버의 `~/.config/ssabangpalbang-f104/jenkins/secrets/F104_JENKINS_ADMIN_PASSWORD`에 있다.
