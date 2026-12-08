#!/usr/bin/env bash
# 시세이도 상품관리 사이트 - 새 Lightsail(Ubuntu 24.04) 서버 최초 설치
#
# 사용법 (새 서버 SSH에서, 파일로 받아 실행):
#   curl -fsSL https://raw.githubusercontent.com/hanexpresstpl1-hub/shiseido-photo/main/deploy/setup-server.sh -o /tmp/setup.sh && bash /tmp/setup.sh </dev/null
#
# 하는 일: 패키지·가상환경 설치, 서비스(flaskapp)·nginx·배포 스크립트 등록, 설정 파일 틀 만들기.
# 설정값(버킷·접근 키·비밀번호)은 /etc/default/flaskapp 에 직접 넣은 뒤 서비스를 시작한다.
set -e

REPO="https://github.com/hanexpresstpl1-hub/shiseido-photo.git"
DIR="$HOME/shiseido-photo"
ENVF=/etc/default/flaskapp

echo "[1/6] 패키지 설치"
sudo apt-get update </dev/null
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y python3-venv python3-pip nginx git certbot python3-certbot-nginx </dev/null

echo "[2/6] 소스 받기"
if [ -d "$DIR/.git" ]; then git -C "$DIR" pull; else git clone "$REPO" "$DIR"; fi
mkdir -p "$DIR/data/tmp_master_upload"

echo "[3/6] 가상환경·라이브러리"
[ -x "$DIR/.venv/bin/python" ] || python3 -m venv "$DIR/.venv"
"$DIR/.venv/bin/pip" install -q --upgrade pip </dev/null
"$DIR/.venv/bin/pip" install -q -r "$DIR/requirements.txt" </dev/null

echo "[4/6] 설정 파일 틀 ($ENVF, 관리자만 읽기)"
if ! sudo test -f "$ENVF"; then
  SECRET="$(python3 -c 'import secrets;print(secrets.token_hex(32))')"
  sudo tee "$ENVF" >/dev/null <<EOF
# 시세이도 상품관리 설정 (관리자만 읽을 수 있음). 값 수정 후: sudo systemctl restart flaskapp
S3_BUCKET=
AWS_REGION=ap-northeast-2
AWS_ACCESS_KEY_ID=
AWS_SECRET_ACCESS_KEY=
FLASK_SECRET_KEY=$SECRET
VIEW_PASSWORD=
EDIT_PASSWORD=
COOKIE_SECURE=1
EOF
  sudo chmod 600 "$ENVF"; sudo chown root:root "$ENVF"
  echo "  · 새로 만듦 (값은 아직 비어 있음)"
else
  echo "  · 이미 있음 (그대로 둠)"
fi

echo "[5/6] 서비스·배포 스크립트"
sudo cp "$DIR/deploy/flaskapp.service" /etc/systemd/system/flaskapp.service
sudo cp "$DIR/deploy/deploy_shiseido.sh" /usr/local/bin/deploy_shiseido.sh
sudo chmod 755 /usr/local/bin/deploy_shiseido.sh
sudo systemctl daemon-reload
sudo systemctl enable flaskapp

echo "[6/6] nginx"
sudo cp "$DIR/deploy/nginx-flaskapp.conf" /etc/nginx/sites-available/flaskapp
sudo ln -sf /etc/nginx/sites-available/flaskapp /etc/nginx/sites-enabled/flaskapp
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx

echo ""
echo "설치 완료. 다음 단계:"
echo "  1) 설정값 넣기:   sudo nano $ENVF"
echo "  2) 서비스 시작:   sudo systemctl restart flaskapp && sudo systemctl status flaskapp --no-pager"
echo "  3) HTTPS:        bash $DIR/deploy/setup-https.sh"
