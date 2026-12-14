#!/home/ubuntu/shiseido-photo/.venv/bin/python
# 시세이도 상품 DB 매일 백업 (2026-12-14)
#  1) products.db 를 안전하게 복사(sqlite 온라인 백업) + 무결성 검사
#  2) gzip 으로 /var/backups/shiseido 에 30일 보관
#  3) 사진 버킷의 db-backups/ 에 업로드 (앱과 같은 접근 키, /etc/default/flaskapp)
# 설치 위치: /usr/local/bin/shiseido-db-backup.py, 실행: /etc/cron.d/shiseido-db-backup (root, 매일 03:30 KST)
import datetime, glob, gzip, os, shutil, sqlite3, sys, time

ENV = "/etc/default/flaskapp"
DB = "/home/ubuntu/shiseido-photo/data/products.db"
OUT = "/var/backups/shiseido"
KEEP_DAYS = 30

cfg = {}
for line in open(ENV, encoding="utf-8"):
    line = line.strip()
    if line and not line.startswith("#") and "=" in line:
        k, v = line.split("=", 1)
        cfg[k.strip()] = v.strip().strip('"').strip("'")

os.makedirs(OUT, mode=0o700, exist_ok=True)
stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
print(f"== {stamp} 시작")
tmp = os.path.join(OUT, f".products_{stamp}.db")
src = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
dst = sqlite3.connect(tmp)
src.backup(dst)
ok = dst.execute("PRAGMA integrity_check").fetchone()[0]
n_prod = dst.execute("SELECT COUNT(*) FROM products").fetchone()[0]
n_photo = dst.execute("SELECT COUNT(*) FROM photos").fetchone()[0]
dst.close()
src.close()
if ok != "ok":
    os.remove(tmp)
    print("무결성 검사 실패:", ok)
    sys.exit(1)

gz = os.path.join(OUT, f"shiseido_products_{stamp}.db.gz")
with open(tmp, "rb") as f, gzip.open(gz, "wb") as g:
    shutil.copyfileobj(f, g)
os.remove(tmp)
print(f"저장 {gz} ({os.path.getsize(gz) / 1024:.0f}KB, 상품 {n_prod} · 사진 {n_photo})")

cutoff = time.time() - KEEP_DAYS * 86400
for f in glob.glob(os.path.join(OUT, "shiseido_products_*.db.gz")):
    if os.path.getmtime(f) < cutoff:
        os.remove(f)

try:
    import boto3
    s3 = boto3.client(
        "s3",
        region_name=cfg.get("AWS_REGION") or "ap-northeast-2",
        aws_access_key_id=cfg.get("AWS_ACCESS_KEY_ID"),
        aws_secret_access_key=cfg.get("AWS_SECRET_ACCESS_KEY"),
    )
    key = "db-backups/" + os.path.basename(gz)
    s3.upload_file(gz, cfg["S3_BUCKET"], key)
    print(f"S3 업로드 완료 s3://{cfg['S3_BUCKET']}/{key}")
except Exception as e:
    print("S3 업로드 실패:", e)
    sys.exit(2)
print("== 끝")
