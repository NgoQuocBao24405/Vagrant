# viqora/dns:1.0 – DNS nội bộ zone viqora.lab (may_chu_dns, 192.168.20.53)
# Build context = GỐC repo, để dùng chung một nguồn cấu hình configs/may_chu_dns/
#   docker build -t viqora/dns:1.0 -f docker/dns/Dockerfile .
FROM alpine:3.24
RUN apk add --no-cache bind bind-tools iproute2 \
 && mkdir -p /run/named /var/bind \
 && chown -R named:named /run/named /var/bind
COPY configs/may_chu_dns/named.conf /etc/bind/named.conf
COPY configs/may_chu_dns/db.viqora.lab /etc/bind/db.viqora.lab
# Cấu hình sai thì build thất bại ngay, không đợi tới lúc chạy
RUN named-checkconf /etc/bind/named.conf && named-checkzone viqora.lab /etc/bind/db.viqora.lab
EXPOSE 53/udp 53/tcp
HEALTHCHECK --interval=10s --timeout=3s --retries=3 \
  CMD dig @127.0.0.1 web.viqora.lab +short | grep -q 192.168.20.10
CMD ["named", "-g", "-4", "-u", "named", "-c", "/etc/bind/named.conf"]
