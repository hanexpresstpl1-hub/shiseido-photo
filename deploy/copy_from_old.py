"""기존(개인 계정) 사진 버킷 → 새(회사 계정) 버킷 복사 + 상품 DB 가져오기. 새 서버에서 실행.

    sudo bash ~/shiseido-photo/deploy/copy-from-old.sh <기존버킷이름>

- 새 버킷의 접근 키(/etc/default/flaskapp)로 실행한다. 기존 버킷에는 이 키가 읽을 수 있도록
  버킷 정책이 걸려 있어야 한다.
- 이미 같은 크기로 복사된 사진은 건너뛰므로 여러 번 실행해도 된다 (전환 직전 한 번 더 실행).
- 기존 서버가 올려 둔 _migration/products.db 가 있으면 data/products.db 로 내려받는다
  (기존 파일은 products.db.before_copy_<시각> 으로 남김).
"""
import os
import sys
import time
from pathlib import Path

import boto3

old = sys.argv[1] if len(sys.argv) > 1 else ""
new = os.environ.get("S3_BUCKET", "")
region = os.environ.get("AWS_REGION", "ap-northeast-2")
if not old or not new:
    sys.exit("사용법: copy_from_old.py <기존버킷>  (S3_BUCKET 등은 /etc/default/flaskapp 에서 읽음)")
if old == new:
    sys.exit("기존 버킷과 새 버킷 이름이 같습니다.")

s3 = boto3.client("s3", region_name=region)

existing = {}
for pg in s3.get_paginator("list_objects_v2").paginate(Bucket=new):
    for o in pg.get("Contents", []):
        existing[o["Key"]] = o["Size"]

copied = skipped = 0
size = 0
db_key = None
for pg in s3.get_paginator("list_objects_v2").paginate(Bucket=old):
    for o in pg.get("Contents", []):
        k = o["Key"]
        if k.startswith("_migration/"):
            if k == "_migration/products.db":
                db_key = k
            continue
        if existing.get(k) == o["Size"]:
            skipped += 1
            continue
        s3.copy_object(CopySource={"Bucket": old, "Key": k}, Bucket=new, Key=k, MetadataDirective="COPY")
        copied += 1
        size += o["Size"]
        if copied % 200 == 0:
            print(f"  ... {copied}개 복사", flush=True)

print(f"[사진] 새로 복사 {copied}개 ({size / 1048576:.1f}MB), 이미 있음 {skipped}개")

if db_key:
    data = Path(__file__).resolve().parent.parent / "data"
    target = data / "products.db"
    if target.exists():
        target.rename(data / f"products.db.before_copy_{time.strftime('%Y%m%d_%H%M%S')}")
    s3.download_file(old, db_key, str(target))
    print(f"[DB] {db_key} → {target} ({target.stat().st_size / 1048576:.1f}MB)")
else:
    print("[DB] 기존 버킷에 _migration/products.db 가 없습니다 (기존 서버에서 먼저 올려야 함)")
