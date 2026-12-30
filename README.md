# Bài tập 4: Liên minh Docker Compose (Prometheus + App)

* **Môn học:** [BE-105] DevOps
* **Session:** 13 - Giám sát hệ thống với Prometheus
* **Học viên:** sonledev

## 1. Chạy

```bash
docker compose up -d --build
```

Xem ở `http://localhost:9090/targets`.

- [`docker-compose.yml`](docker-compose.yml): `ecommerce-api` (Spring Boot, mã ở [`ecommerce-api/`](ecommerce-api)) và `prometheus`.
- [`prometheus.yml`](prometheus.yml): cào bằng tên service `ecommerce-api:8080`.

Hai service nằm trong mạng mặc định của Compose nên gọi nhau bằng tên. `ecommerce-api` **không có `ports`**, chỉ có `expose`, nên 8080 không lộ ra ngoài. Chỉ mở 9090 cho Dev xem.

## 2. Nạp `prometheus.yml` từ Host vào container

```yaml
volumes:
  - ./prometheus.yml:/etc/prometheus/prometheus.yml:ro
```

Tương đương khi dùng `docker run`:

```bash
docker run -d -p 9090:9090 -v "$(pwd)/prometheus.yml:/etc/prometheus/prometheus.yml:ro" prom/prometheus
```

## 3. Bẫy: sửa file trên Host thì Prometheus có tự nhận không?

**Không tự nhận.** File trong container đổi theo ngay, nhưng Prometheus chỉ đọc cấu hình lúc khởi động hoặc khi được yêu cầu. **Cũng không cần restart**, chỉ cần gọi:

```bash
curl -X POST http://localhost:9090/-/reload
```

API này chỉ chạy khi có cờ `--web.enable-lifecycle` (đã bật trong Compose). Thiếu cờ thì bị 403. Không muốn bật cờ thì gửi tín hiệu, kết quả như nhau:

```bash
docker compose kill -s SIGHUP prometheus
```

Nên kiểm file trước khi nạp:

```bash
docker compose exec prometheus promtool check config /etc/prometheus/prometheus.yml
```

Hai điều cần nhớ:

- File sai cú pháp thì reload trả 500, Prometheus **vẫn chạy bằng cấu hình cũ**, không sập.
- Trên Linux, `sed -i` và một số trình soạn thảo không sửa file cũ mà tạo file mới thay vào. Container vẫn giữ file cũ, reload bao nhiêu lần cũng không ăn, phải `docker compose restart prometheus`. Muốn tránh hẳn thì mount cả thư mục thay vì một file.

## 4. Lưu ý bảo mật

Prometheus không có mật khẩu. Bật `--web.enable-lifecycle` thì ai vào được 9090 cũng gọi được `/-/quit` để tắt nó. Trên VPS nên đổi thành `"127.0.0.1:9090:9090"` rồi Dev xem qua `ssh -L 9090:127.0.0.1:9090 user@vps`, hoặc giới hạn IP ở tường lửa của nhà cung cấp.

## Kiểm tra

`./test.sh`, kết quả ở [`test-output.txt`](test-output.txt):

- Target `ecommerce-api:8080` UP, `ecommerce-api` không mở cổng nào.
- Sửa file: sau 20 giây vẫn cấu hình cũ; POST `/-/reload` trả 200 thì có cấu hình mới, container không restart.
- File sai: trả 500, cấu hình cũ còn nguyên.
- Thiếu cờ: 403. `sed -i` trên ổ Linux: container không thấy bản mới, restart mới thấy.

Chạy bằng app và Prometheus thật trên Docker Desktop (Windows), test mở cổng 9194 thay cho 9090. Lệnh SIGHUP, cách mount cả thư mục và SSH tunnel chưa chạy thử.
