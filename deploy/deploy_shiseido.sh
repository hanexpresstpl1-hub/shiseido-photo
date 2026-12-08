#!/bin/bash
# GitHub Actions(deploy.yml)가 main 에 푸시될 때마다 SSH로 실행: sudo /usr/local/bin/deploy_shiseido.sh
set -eu
DIR=/home/ubuntu/shiseido-photo
cd "$DIR"

# 최신 코드 반영 (서버 파일 소유자 ubuntu 로)
sudo -u ubuntu git pull

# 라이브러리 목록이 바뀌었으면 설치
sudo -u ubuntu "$DIR/.venv/bin/pip" install -q -r requirements.txt

# 서비스 재시작 + 상태
systemctl restart flaskapp.service
sleep 2
systemctl status flaskapp.service --no-pager
