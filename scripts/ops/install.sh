#!/usr/bin/env bash
# HexBlog 服务器运维初始化（幂等，可重复执行）
# 用法：sudo bash install.sh
#
# 完成：目录准备、脚本安装、首次版本迁移、cron 与 logrotate 落地。
# 注意：nginx 站点配置（root 指向 /www/wwwroot/hexblog-current）需单独更新，见 HANDOVER.md。
set -uo pipefail

REPO_DIR=/www/wwwroot/hexblog
OPS_DIR=/opt/hexblog-ops
SRC_DIR=$(cd "$(dirname "$0")" && pwd)
RELEASES_DIR=/www/wwwroot/hexblog-releases
CURRENT_LINK=/www/wwwroot/hexblog-current
LOG_FILE=/www/wwwlogs/hexblog-install.log

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" | tee -a "$LOG_FILE"; }

if [ "$(id -u)" != "0" ]; then
    echo "请以 root 运行"
    exit 1
fi

# 1. 目录与脚本
mkdir -p "$OPS_DIR" "$RELEASES_DIR" /www/backup/hexblog
chmod 700 /www/backup/hexblog
for f in "$SRC_DIR"/*.sh; do
    [ -f "$f" ] || continue
    b=$(basename "$f")
    install -m 755 "$f" "$OPS_DIR/$b.new" && mv -f "$OPS_DIR/$b.new" "$OPS_DIR/$b"
    log "安装脚本：$b"
done

# 2. 首次迁移：把现有 dist 变成第一个 release 并建立 current 软链
if [ ! -e "$CURRENT_LINK" ]; then
    if [ -d "$REPO_DIR/dist" ]; then
        FIRST_REL="$RELEASES_DIR/$(date +%Y%m%d-%H%M%S)-initial"
        cp -a "$REPO_DIR/dist" "$FIRST_REL"
        chmod -R a+rX "$FIRST_REL"
        ln -sfn "$FIRST_REL" "$CURRENT_LINK"
        log "已迁移现有 dist -> $FIRST_REL，并创建 current 软链"
    else
        log "警告：未找到 $REPO_DIR/dist，跳过首次迁移（首次部署会自动创建）"
    fi
else
    log "current 软链已存在：$(readlink -f "$CURRENT_LINK")"
fi

# 3. cron
cat >/etc/cron.d/hexblog <<'EOF'
# HexBlog 自动化任务（由 scripts/ops/install.sh 生成）
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# 每分钟检测远端仓库，有新提交则自动构建并发布
* * * * * root /opt/hexblog-ops/deploy.sh --check
# 每 2 分钟站点健康探测，连续失败自动拉起 nginx
*/2 * * * * root /opt/hexblog-ops/watchdog.sh
# 每天 04:30 备份配置与证书
30 4 * * * root /opt/hexblog-ops/backup.sh
EOF
chmod 644 /etc/cron.d/hexblog
log "已写入 /etc/cron.d/hexblog"

# 4. logrotate
cat >/etc/logrotate.d/hexblog <<'EOF'
/www/wwwlogs/82.158.230.76.log /www/wwwlogs/82.158.230.76.error.log /www/wwwlogs/nginx_error.log {
    su www www
    daily
    rotate 14
    missingok
    notifempty
    compress
    delaycompress
    sharedscripts
    postrotate
        if [ -f /www/server/nginx/logs/nginx.pid ]; then
            kill -USR1 "$(cat /www/server/nginx/logs/nginx.pid)" 2>/dev/null || true
        fi
    endscript
}

/www/wwwlogs/hexblog-deploy.log /www/wwwlogs/hexblog-watchdog.log /www/wwwlogs/hexblog-backup.log /www/wwwlogs/hexblog-install.log {
    weekly
    rotate 8
    missingok
    notifempty
    compress
    delaycompress
    copytruncate
}
EOF
chmod 644 /etc/logrotate.d/hexblog
log "已写入 /etc/logrotate.d/hexblog"

# 5. 校验
if command -v logrotate >/dev/null 2>&1; then
    if logrotate -d /etc/logrotate.d/hexblog >/dev/null 2>&1; then
        log "logrotate 配置校验通过"
    else
        log "警告：logrotate 配置校验失败，请检查"
    fi
fi

log "初始化完成"
echo
echo "下一步：更新 nginx 站点配置 root 指向 $CURRENT_LINK，然后 nginx -t && systemctl reload nginx"
