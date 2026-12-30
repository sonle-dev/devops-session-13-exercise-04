#!/usr/bin/env bash
# Chạy trên bản sao, không sửa prometheus.yml gốc.
set -euo pipefail
cd "$(dirname "$0")"
export MSYS_NO_PATHCONV=1
fail() { echo "FAIL: $1"; exit 1; }
T=$(mktemp -d); cp -r docker-compose.yml prometheus.yml ecommerce-api test "$T/"; cd "$T"
dc() { docker compose -p s13e4 -f docker-compose.yml -f test/ports.yml "$@"; }
trap 'dc down -v -t 1 >/dev/null 2>&1; docker rm -f s13e4-ino >/dev/null 2>&1; docker volume rm s13e4-cfg >/dev/null 2>&1; cd /; rm -rf "$T"' EXIT
U=http://127.0.0.1:9194
dc up -d --build >/dev/null 2>&1 || fail "không khởi động được"

echo "== 1. Prometheus cào bằng tên service"
for i in $(seq 60); do r=$(dc exec -T prometheus promtool query instant http://localhost:9090 up 2>/dev/null || true); [[ $r == *"=> 1 "* ]] && break; sleep 1; done
echo "$r"; [[ $r == *'ecommerce-api:8080'*"=> 1 "* ]] || fail "chưa UP"

echo "== 2. Port mở ra máy chủ"
echo "ecommerce-api: $(docker port "$(dc ps -q ecommerce-api)" | grep . || echo 'không mở')"
[[ -z $(docker port "$(dc ps -q ecommerce-api)") ]] || fail "api bị lộ"
echo "prometheus:    $(docker port "$(dc ps -q prometheus)") (bản nộp là 9090)"

echo "== 3. Bẫy: sửa file trên Host"
has() { [[ $(curl -s $U/api/v1/status/config) == *"job_name: tu-giam-sat"* ]]; }
printf "  - job_name: 'tu-giam-sat'\n    static_configs:\n      - targets: ['localhost:9090']\n" >> prometheus.yml
dc exec -T prometheus grep -q tu-giam-sat /etc/prometheus/prometheus.yml && echo "File trong container: đã mới"
sleep 20
has && fail "tự nhận cấu hình?" || echo "Sau 20 giây, cấu hình đang chạy: vẫn cũ"
echo "POST /-/reload -> $(curl -s -X POST -w '%{http_code}' $U/-/reload)"; sleep 1
has && echo "Cấu hình đang chạy: đã mới, không phải restart" || fail reload
[[ $(docker inspect -f '{{.RestartCount}}' "$(dc ps -q prometheus)") == 0 ]] || fail restart

echo "== 4. Nạp file sai cú pháp"
cp prometheus.yml ok.yml; echo "  sai cu phap" >> prometheus.yml
echo "promtool: $(dc exec -T prometheus promtool check config /etc/prometheus/prometheus.yml 2>&1 | grep -i -m1 fail || true)"
echo "POST /-/reload -> $(curl -s -X POST -w ' %{http_code}' $U/-/reload | tr '\n' ' ' | cut -c1-200)"
has && echo "Prometheus vẫn chạy bằng cấu hình cũ" || fail "mất cấu hình"
cat ok.yml > prometheus.yml

echo "== 5. Hai trường hợp reload không ăn (ổ đĩa Linux)"
docker volume create s13e4-cfg >/dev/null
v() { docker run --rm -i -v s13e4-cfg:/w -w /w alpine sh -c "$1"; }
v 'cat > p.yml && chmod 644 p.yml' < ok.yml
docker run -d --name s13e4-ino -v /var/lib/docker/volumes/s13e4-cfg/_data/p.yml:/etc/prometheus/prometheus.yml:ro prom/prometheus:latest >/dev/null; sleep 2
echo "a) Quên --web.enable-lifecycle: $(docker exec s13e4-ino wget -qO- --post-data= http://localhost:9090/-/reload 2>&1 | head -1)"
in_c() { docker exec s13e4-ino grep -c "$1" /etc/prometheus/prometheus.yml || true; }
v "sed -i 's/tu-giam-sat/ten-moi/' p.yml"
echo "b) sed -i trên Host (tạo file mới, đổi inode): trong container thấy tên mới = $(in_c ten-moi), tên cũ = $(in_c tu-giam-sat)"
docker restart -t 1 s13e4-ino >/dev/null; echo "   sau docker restart: tên mới = $(in_c ten-moi)"
echo "== PASS"
