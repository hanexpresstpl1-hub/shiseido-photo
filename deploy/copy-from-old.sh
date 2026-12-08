#!/usr/bin/env bash
# 새 서버에서: sudo bash ~/shiseido-photo/deploy/copy-from-old.sh <기존버킷이름>
# /etc/default/flaskapp(새 버킷·키)을 읽어 copy_from_old.py 실행 후, 받은 DB 소유자를 ubuntu로 맞춘다.
set -e
DIR=/home/ubuntu/shiseido-photo
[ -n "${1:-}" ] || { echo "사용법: sudo bash $DIR/deploy/copy-from-old.sh <기존버킷이름>"; exit 1; }
set -a; . /etc/default/flaskapp; set +a
"$DIR/.venv/bin/python" "$DIR/deploy/copy_from_old.py" "$1"
chown ubuntu:ubuntu "$DIR"/data/products.db* 2>/dev/null || true
