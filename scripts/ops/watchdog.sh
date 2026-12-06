#!/usr/bin/env bash
# HexBlog 站点看门狗：本地探测首页，连续失败则清理残留 pid 并重启 nginx
# 建议 cron：*/2 * * * * root /opt/hexblog-ops/watchdog.sh
set -uo pipefail

SITE_HOST=hexblog.top
URL=http://127.0.0.1/
LOG_FILE=/www/wwwlogs/hexblog-watchdog.log
STATE_FILE=/var/run/hexblog-watchdog.fail
FAIL_THRESHOLD=2

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" >>"$LOG_FILE"; }

probe() {
    local code body
    code=$(curl -sk -o /dev/null -w '%{http_code}' --max-time 8 --resolve "$SITE_HOST:443:127.0.0.1" "https://$SITE_HOST/" 2>/dev/null)
    if [ "$code" != "200" ]; then
        echo "http-$code"
        return 1
    fi
    body=$(curl -sk --max-time 8 --resolve "$SITE_HOST:443:127.0.0.1" "https://$SITE_HOST/" 2>/dev/null)
    echo "$body" | grep -qi "hexblog" || { echo "content"; return 1; }
    return 0
}

if probe; then
    [ -f "$STATE_FILE" ] && { rm -f "$STATE_FILE"; log "站点已恢复正常"; }
    exit 0
fi

REASON=$(probe 2>&1 || true)
COUNT=$(cat "$STATE_FILE" 2>/dev/null || echo 0)
COUNT=$((COUNT + 1))
echo "$COUNT" >"$STATE_FILE"
log "探测失败（$REASON），连续第 $COUNT 次"

if [ "$COUNT" -lt "$FAIL_THRESHOLD" ]; then
    exit 0
fi

log "达到阈值，尝试恢复 nginx"
# 空/陈旧 pid 文件会让宝塔的启动脚本误判“已在运行”，先清掉
rm -f /www/server/nginx/logs/nginx.pid
if systemctl restart nginx >>"$LOG_FILE" 2>&1; then
    log "nginx 重启命令已执行"
else
    log "错误：nginx 重启失败，请人工检查"
fi

sleep 3
if probe; then
    log "恢复成功，站点已可访问"
    rm -f "$STATE_FILE"
    exit 0
fi

REASON2=$(probe 2>&1 || true)
log "严重：重启后仍不可用（$REASON2），需人工介入"
exit 1
