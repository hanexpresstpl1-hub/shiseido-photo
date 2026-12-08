#!/usr/bin/env bash
# 무료 HTTPS(Let's Encrypt). 인자 없으면 <고정IP>.sslip.io 주소 사용, 회사 도메인이 생기면 도메인을 넘긴다.
#   bash ~/shiseido-photo/deploy/setup-https.sh            # 예: https://3-34-1-2.sslip.io
#   bash ~/shiseido-photo/deploy/setup-https.sh 도메인       # DNS A레코드 → 고정IP 먼저
# Lightsail 방화벽에 443(HTTPS)이 열려 있어야 한다.
set -e
DOMAIN="${1:-}"
if [ -z "$DOMAIN" ]; then
  IP="$(curl -fsS http://checkip.amazonaws.com | tr -d ' \r\n')"
  DOMAIN="$(echo "$IP" | tr . -).sslip.io"
fi
sudo sed -i "s/server_name .*;/server_name $DOMAIN;/" /etc/nginx/sites-available/flaskapp
sudo nginx -t && sudo systemctl reload nginx
# --nginx: 인증서 발급 + 443 설정 + http→https 넘김을 nginx 설정에 자동으로 넣는다. 갱신은 certbot 타이머가 처리.
sudo certbot --nginx -d "$DOMAIN" --redirect --agree-tos --register-unsafely-without-email --non-interactive </dev/null
echo ""
echo "완료! 새 주소: https://$DOMAIN/"
