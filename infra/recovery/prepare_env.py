"""Build the production env file from the saved one. Prints key names and states only, never values."""
import os
import re
import secrets
import sys

src, dst = sys.argv[1], sys.argv[2]
has_firebase = sys.argv[3] == "yes"
# A previous result wins: its generated tokens and DB passwords are already in use on the server.
base = dst if os.path.exists(dst) else src
lines = open(base, encoding="utf-8-sig").read().replace("\r\n", "\n").rstrip("\n").split("\n")
LINE = re.compile(r"^([A-Za-z_][A-Za-z0-9_]*)=(.*)$")


def get(key):
    for line in lines:
        m = LINE.match(line)
        if m and m.group(1) == key:
            return m.group(2).strip().strip("'\"")
    return None


def put(key, value):
    if not re.fullmatch(r"[A-Za-z0-9_./:+=@,-]*", value):
        if "'" in value or "\n" in value:
            sys.exit(f"{key}: unsupported character in value")
        value = f"'{value}'"
    for i, line in enumerate(lines):
        m = LINE.match(line)
        if m and m.group(1) == key:
            lines[i] = f"{key}={value}"
            return
    lines.append(f"{key}={value}")


def unset(key):
    value = get(key)
    return not value or "change_me" in value.lower()


def default(key, value):
    if unset(key):
        put(key, value)


entered = []
for key in ("GMS_KEY", "MEDIA_S3_BUCKET", "MEDIA_AWS_ACCESS_KEY_ID", "MEDIA_AWS_SECRET_ACCESS_KEY",
            "PUBLIC_DATA_SERVICE_KEY"):
    value = os.environ.get("IN_" + key, "").strip()
    if value:
        put(key, value)
        entered.append(key)
    elif get(key) is None:
        put(key, "")

generated = []
for key in ("REPORT_INTERNAL_TOKEN", "MEDIA_GATEWAY_INTERNAL_TOKEN", "BATCH_INTERNAL_TOKEN",
            "DEIDENTIFICATION_INTERNAL_TOKEN", "RAG_DB_PASSWORD", "RAG_INDEX_DB_PASSWORD",
            "AI_REPORT_DB_PASSWORD"):
    if unset(key):
        put(key, secrets.token_hex(32))
        generated.append(key)

put("RAG_DB_USER", "f104_rag_reader")
put("RAG_INDEX_DB_USER", "f104_rag_indexer")
put("AI_REPORT_DB_USER", "f104_report_reader")
default("APARTMENT_IMAGE_PUBLIC_BASE_URL", "https://k15f104.p.ssafy.io")
put("MEDIA_GATEWAY_BASE_URL", "http://media-gateway:8090")
put("MEDIA_GATEWAY_ENABLED", "true")
default("MEDIA_AWS_REGION", "ap-northeast-2")
put("AI_API_KEY", get("GMS_KEY") or "")
# Push stays off on the first start: the restored November data could send old reminders to real members.
push = has_firebase and os.environ.get("F104_PUSH") == "on"
if push or not has_firebase or unset("FCM_ENABLED"):
    put("FCM_ENABLED", "true" if push else "false")

# Flags documented as production values on 2026-11-17 (exec/README.md section 5).
ai = "true" if get("GMS_KEY") else "false"
for key in ("REPORT_KAFKA_ENABLED", "REPORT_WORKER_ENABLED", "PHOTO_JOB_ENABLED"):
    put(key, ai)
for key in ("RAG_ENABLED", "AI_REPORT_DB_ENABLED", "DEIDENTIFICATION_ENABLED",
            "PHOTO_DRAFT_ANALYSIS_ENABLED", "PHOTO_DRAFT_CATALOG_SUGGESTION_ENABLED",
            "STT_ENABLED", "STT_KAFKA_ENABLED"):
    put(key, "true")
put("STT_PROVIDER", "faster-whisper")
put("STT_MODEL", "large-v3-turbo")
# The GPU worker host is separate and not confirmed yet, so speech runs on this server's CPU.
default("STT_GPU_WORKER_ENABLED", "false")
default("TTS_GPU_WORKER_ENABLED", "false")
# The nightly ingest writes to the production DB; turn it on after the service is verified.
default("BATCH_SCHEDULE_ENABLED", "false")

tmp = dst + ".tmp"
fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
os.replace(tmp, dst)

print("entered now:   ", ", ".join(entered) or "-")
print("auto-generated:", ", ".join(generated) or "- (kept from previous run)")
print("still empty:   ", ", ".join(k for k in (
    "GMS_KEY", "MEDIA_S3_BUCKET", "MEDIA_AWS_ACCESS_KEY_ID", "MEDIA_AWS_SECRET_ACCESS_KEY",
    "PUBLIC_DATA_SERVICE_KEY", "KAKAO_REST_API_KEY", "NAVER_CLIENT_ID", "JWT_SECRET",
    "POSTGRES_PASSWORD", "REDIS_PASSWORD") if unset(k)) or "-")
print("Firebase key:  ", "found" if has_firebase else "NOT found", "| push:", "on" if push else "off until verified")
