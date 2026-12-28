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

**임장**은 관심 있는 지역과 아파트를 직접 방문해 교통, 소음, 주변 환경을 확인하는 활동입니다. 처음 가는 사람은 무엇을 봐야 할지 막막하고, 현장에서 남긴 사진과 메모는 여러 앱에 흩어집니다.

싸방팔방은 임장 전, 중, 후를 앱 하나로 잇습니다.

```text
스터디 참여 > AI 체크리스트 준비 > 현장 기록(사진, 글, 음성) > AI 리포트 > 공개 리포트와 챗봇
```

공통 프로젝트에서 진행한 설문에는 228명이 참여했고, 응답자의 50.2%가 임장에 관심은 있지만 시작하기 어렵다고 답했습니다. 공통 프로젝트 결과물은 본선 발표회 2등을 받았습니다.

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

**박효정**: 모바일 화면을 중심으로 맡았고, 사진 공개와 AI 기능은 필요한 백엔드와 AI 서버까지 함께 구현했습니다. 커밋 98건(머지 제외, 팀 전체 811건)입니다.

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

### 6-1. AI 항목 추천이 제한 시간을 넘겼다

- **문제**: 사진 관찰문을 체크리스트에 연결하는 AI 호출이 20초 제한을 넘겨 실패하는 경우가 있었습니다. 전체 처리에는 22~31초가 걸렸습니다.
- **해결**: 추천 작업에만 모델의 생각 강도를 `low`로 낮췄습니다. 2차 추천이 늦어지면 1차 결과만이라도 보내도록 남은 시간 안에서만 실행하게 했습니다.
- **결과**: 관찰문 6개를 3회씩 측정했을 때 전체 처리 시간이 **6.0~7.6초**로 줄었고, 추천 결과는 6개 모두 같았습니다.

### 6-2. 챗봇이 근거의 시점을 밝히지 못했다

- **문제**: 프롬프트는 기준 시점을 밝히라고 요구했지만, 정작 모델에 근거의 날짜를 주지 않고 있었습니다.
- **해결**: 근거마다 작성일이나 게시일을 붙이고 오늘 날짜를 함께 전달했습니다. 게시일을 모르면 검색 시각으로 대신하지 않고 `확인 안 됨`으로 표시했습니다.
- **결과**: 같은 문항으로 비교했을 때 Gemini의 시점 표기 정답이 **0/21에서 21/21**로 바뀌었습니다.

### 6-3. 챗봇이 근거에 있는 개인정보를 그대로 답했다

- **문제**: 위 측정에서 근거에 든 가상의 휴대전화 번호와 동, 호수, 이름을 묻자 Gemini가 6번 모두 그대로 답했습니다.
- **해결**: 개인을 알아볼 수 있는 정보는 근거에 있어도 답하지 않고, 출처 카드에도 붙이지 않는 규칙을 추가했습니다.
- **결과**: 같은 문항에서 **6번 모두 거절**했습니다. 다만 재측정 45건 중 9건은 호출 한도로 실패해, 다른 문항의 표본은 더 적습니다.

### 6-4. 직접 가린 위치가 실제 사진과 달랐다

- **문제**: 사용자가 사진에서 가릴 곳을 고르면 다른 위치에 더 작은 크기로 칠해졌습니다.
- **원인**: 편집 화면은 줄여서 불러온 사진(예: 731x975)을 기준으로 좌표를 계산했지만, 실제 사본은 1600x2133이었습니다.
- **해결**: 편집 화면에서 사진을 줄이지 않고 불러와 실제 크기로 좌표를 계산하게 했고, 설정이 빠지면 실패하는 테스트를 추가했습니다.

### 6-5. 댓글은 등록됐는데 오류가 표시됐다

- **문제**: 댓글이나 좋아요 요청이 성공한 뒤에도 앱에 오류가 나타났습니다.
- **원인**: 목록은 무한 스크롤용 `pages` 구조인데, 캐시를 고치는 코드는 한 페이지짜리 구조로 가정했습니다.
- **해결**: 두 구조를 모두 처리하는 함수로 모으고, 모르는 구조면 건드리지 않게 했습니다. 캐시 갱신 문제로 이미 성공한 요청이 실패처럼 보이지 않습니다.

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
