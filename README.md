# 싸방팔방

**아파트 임장을 함께 가고, 현장 기록을 AI가 리포트로 정리해 주는 모바일 앱**

![React Native](https://img.shields.io/badge/React_Native_0.86-20232A?style=flat-square&logo=react&logoColor=61DAFB)
![Expo](https://img.shields.io/badge/Expo_57-000020?style=flat-square&logo=expo&logoColor=white)
![TypeScript](https://img.shields.io/badge/TypeScript_6-3178C6?style=flat-square&logo=typescript&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot_3.5-6DB33F?style=flat-square&logo=springboot&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-009688?style=flat-square&logo=fastapi&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL_17-4169E1?style=flat-square&logo=postgresql&logoColor=white)
![Kafka](https://img.shields.io/badge/Kafka_4-231F20?style=flat-square&logo=apachekafka&logoColor=white)

| 항목 | 내용 |
|---|---|
| 과정 | SSAFY 15기 자율 프로젝트 (공통 프로젝트 결과물을 고도화) |
| 기간 | 2026.10.07 ~ 2026.11.18 (6주) |
| 인원 | 6명 |
| 플랫폼 | Android (iOS 실기기 빌드 지원), 관리자 웹 |
| 담당 | 박효정: 모바일 프론트엔드, 사진 공개 기능, AI 항목 추천과 챗봇 프롬프트 |

<p align="center">
  <img src="assets/screenshots/home-main.jpg" alt="홈" width="200" />
  <img src="assets/screenshots/map-visit.gif" alt="지도 기반 임장" width="200" />
  <img src="assets/screenshots/checklist-progress.gif" alt="체크리스트 진행" width="200" />
  <img src="assets/screenshots/report-loading.gif" alt="AI 리포트" width="200" />
</p>

## 목차

1. [프로젝트 소개](#1-프로젝트-소개)
2. [주요 기능](#2-주요-기능)
3. [아키텍처](#3-아키텍처)
4. [기술 스택](#4-기술-스택)
5. [담당 역할](#5-담당-역할)
6. [트러블슈팅](#6-트러블슈팅)
7. [실행 방법](#7-실행-방법)
8. [폴더 구조](#8-폴더-구조)
9. [문서](#9-문서)

## 1. 프로젝트 소개

**임장**은 관심 있는 동네와 아파트에 직접 가서 교통, 소음, 주변 환경을 살펴보는 일입니다. 처음 가면 뭘 봐야 할지 막막하고, 다녀온 뒤에는 사진과 메모가 여기저기 흩어져 있기 쉽습니다.

싸방팔방은 준비부터 현장 기록, 정리까지 앱 하나에서 할 수 있게 만든 서비스입니다.

```text
스터디 참여 > AI 체크리스트 준비 > 현장 기록(사진, 글, 음성) > AI 리포트 > 공개 리포트와 챗봇
```

공통 프로젝트 때 228명에게 설문을 받았는데, 절반(50.2%)이 임장에 관심은 있지만 시작하기 어렵다고 답했습니다. 그때 만든 결과물로 본선 발표회에서 2등을 했고, 자율 프로젝트에서 이어서 고도화했습니다.

## 2. 주요 기능

| 영역 | 내용 |
|---|---|
| 임장 스터디 | 스터디 모집과 신청, 실시간 채팅, 단지에 맞춘 AI 체크리스트 |
| 현장 기록 | GPS 기반 임장, 사진과 글과 음성 기록, 체크리스트 진행 |
| 사진 AI | 얼굴과 번호판 가림, 사진 관찰문 작성, 체크리스트 항목 추천 |
| AI 리포트 | 팀 기록을 모은 리포트, 참여자 동의를 거친 공개본 |
| 챗봇 | 리포트와 웹 검색 등을 근거로 답하고 출처를 표시하는 RAG 챗봇 |
| 커뮤니티 | 게시판, 아파트 리뷰, 임장과 거주 인증 배지, 신고와 차단 |
| 관리자 웹 | 신고 처리, 광고와 제휴 관리, 아파트 데이터 검수 |

<p align="center">
  <img src="assets/screenshots/onboarding.gif" alt="온보딩" width="200" />
  <img src="assets/screenshots/checklist-note.gif" alt="체크리스트 메모" width="200" />
  <img src="assets/screenshots/report-notification.jpg" alt="리포트 알림" width="200" />
</p>

## 3. 아키텍처

![시스템 구성도](Architecture.png)

- **AI 작업 분리**: 음성 인식과 리포트 생성처럼 오래 걸리는 작업은 Kafka로 넘겨 비동기로 처리합니다.
- **사진 보호**: 얼굴과 번호판 가림은 GPU 워커가 처리하고, 공개 리포트에는 원본 대신 가린 사본만 씁니다.
- **실시간 통신**: 스터디 채팅은 WebSocket과 STOMP를 사용합니다.
- **DB 변경 관리**: 스키마 변경은 Flyway 마이그레이션으로 관리합니다.

## 4. 기술 스택

| 구분 | 기술 |
|---|---|
| Mobile | React Native 0.86, Expo 57, TypeScript, Mapbox, TanStack Query, Zustand |
| Admin Web | React 19, Vite 7, Ant Design 6 |
| Backend | Java 17, Spring Boot 3.5, Spring Security, JPA, QueryDSL, WebSocket/STOMP |
| AI | Python 3.12, FastAPI, Gemini, Whisper, RAG |
| Data | PostgreSQL 17 (PostGIS, pgvector), Redis 7, Kafka 4, Flyway |
| Infra | Docker Compose, Nginx, Jenkins, AWS |

## 5. 담당 역할

모바일 화면을 주로 맡았고, 사진 공개와 AI 기능은 필요한 백엔드와 AI 서버 코드까지 같이 작업했습니다. 커밋은 98건입니다(머지 제외, 팀 전체 811건).

| 영역 | 구현 내용 |
|---|---|
| 리포트 사진 공개 | 공개 동의와 사진 승인 화면, 원본과 사본 비교, 작성자가 직접 가리는 화면과 API, 비참여자용 공개 사진 |
| AI 항목 추천 | 사진 관찰문을 체크리스트 항목에 연결하는 AI 작업, 전체 목록 2차 추천, 프롬프트 주입 방어 |
| AI 리포트 | 확정한 사진 관찰문을 출처와 함께 리포트 입력에 반영, 같은 관찰의 중복 집계 방지 |
| 챗봇 프롬프트 | 근거 날짜와 오늘 날짜 표시, 개인정보 답변 거절 규칙, 변경 전후 측정 |
| 신고, 차단, 제재 | 콘텐츠와 AI 답변 신고, 사용자 차단, 이용 제한 안내 화면 |
| 위치와 권한 | 위치 서비스 동의와 철회, 임장 재진입 시 위치 기록 복구, 빌드별 Android 권한 분리와 검사 스크립트 |
| 인증과 리뷰 | 거주 인증 신청과 보완 화면, 아파트 리뷰, 인증 배지 |
| 관리자 웹 | 로그인, 권한별 메뉴, 공통 레이아웃과 API 클라이언트 등 초기 구조 |

## 6. 트러블슈팅

### 6-1. AI 항목 추천이 너무 오래 걸리던 문제

사진에서 찾은 내용을 체크리스트 항목에 연결해 주는 기능인데, 한 번에 22~31초가 걸렸고 호출 제한인 20초를 넘겨 실패하기도 했습니다.

항목을 고르는 데 깊은 추론까지는 필요 없다고 보고, 이 작업에서만 모델의 생각 강도를 `low`로 낮췄습니다. 2차 추천이 늦어지면 1차 결과라도 먼저 보내도록 시간 제한도 나눴습니다. 관찰문 6개로 3번씩 재 보니 **6.0~7.6초**로 줄었고, 추천 결과는 6개 모두 이전과 같았습니다.

### 6-2. 챗봇이 언제 자료인지 말하지 못하던 문제

프롬프트에는 기준 시점을 밝히라고 적어 놓고, 정작 근거 자료의 날짜는 모델에 넘겨주지 않고 있었습니다.

근거마다 작성일이나 게시일을 붙이고 오늘 날짜도 같이 넣었습니다. 게시일을 모르는 글은 검색한 날짜로 채우지 않고 `확인 안 됨`으로 표시했습니다. 같은 질문으로 비교했더니 Gemini가 시점을 제대로 밝힌 답변이 **21개 중 0개에서 21개**로 늘었습니다.

### 6-3. 챗봇이 개인정보를 그대로 답하던 문제

위 테스트를 하다가 발견했습니다. 근거에 넣어 둔 가상의 휴대전화 번호와 동, 호수, 이름을 물어보니 Gemini가 6번 모두 그대로 알려 줬습니다.

개인을 알아볼 수 있는 정보는 근거에 있어도 답하지 않고, 출처로도 표시하지 않도록 프롬프트에 규칙을 추가했습니다. 다시 물었을 때는 **6번 모두 거절**했습니다. 다만 재측정한 45건 중 9건은 호출 한도에 걸려서, 나머지 질문은 표본이 조금 적습니다.

### 6-4. 사진에서 가린 위치가 어긋나던 문제

사진에서 가릴 부분을 직접 고르면 엉뚱한 위치에 절반 크기로 칠해졌습니다.

편집 화면이 사진을 줄여서 불러온 탓에 좌표도 줄어든 크기(731x975)로 계산되고 있었습니다. 실제 사진은 1600x2133이었습니다. 원래 크기로 불러오도록 바꾸고, 이 설정이 빠지면 실패하는 테스트도 추가했습니다.

### 6-5. 댓글을 달았는데 오류가 뜨던 문제

댓글이나 좋아요는 정상으로 등록됐는데 앱에는 오류가 표시됐습니다.

게시글 목록을 무한 스크롤로 바꾸면 캐시가 여러 페이지로 나뉘는데, 댓글 수를 고치는 코드는 한 페이지짜리 목록만 처리하고 있었습니다. 두 형태를 모두 처리하는 함수를 만들어 댓글과 좋아요에서 같이 쓰도록 했습니다.

## 7. 실행 방법

**준비물**: JDK 17, Node.js 22.13 이상, Docker, Android SDK 36

```bash
# 1. 환경변수 파일을 만들고 값을 채웁니다
cp infra/.env.example infra/.env.local

# 2. PostgreSQL, Redis, Kafka 등
docker compose --env-file infra/.env.local -f infra/docker-compose.local.yml up -d

# 3. 백엔드
cd backend && SPRING_PROFILES_ACTIVE=local ./gradlew bootRun
```

앱 빌드와 필요한 키는 [로컬 개발 환경](docs/LOCAL_DEVELOPMENT.md), [Android 설정](docs/ANDROID_SETUP.md), [iOS 설정](docs/IOS_SETUP.md) 문서를 참고해 주세요.

## 8. 폴더 구조

```text
frontend/        모바일 앱 (React Native, Expo)
admin/           관리자 웹 (React, Vite)
backend/         API 서버 (Spring Boot)
ai/              AI 서버 (FastAPI)
media-gateway/   미디어 업로드 게이트웨이
infra/           Docker Compose, Nginx, 배포와 백업 스크립트
contracts/       서버 사이의 메시지 계약
docs/            API, ERD, 설계와 운영 문서
```

## 9. 문서

- [API 명세](docs/API.md)
- [ERD](docs/ERD.md)
- [배포 가이드](docs/INF-006_DEPLOYMENT_RUNBOOK.md)
- [챗봇 프롬프트 변경 기록](docs/CHATBOT_PROMPT_CHANGELOG.md)
- [사진 작업 큐](docs/PHOTO_JOB_QUEUE.md)

---

이 저장소는 SSAFY GitLab에서 진행한 팀 프로젝트를 커밋 이력과 함께 옮긴 사본입니다.
