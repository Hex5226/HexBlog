#!/usr/bin/env bash
# HexBlog 配置备份：nginx 站点配置、证书、运维脚本、logrotate/cron
# 站点内容本身由 git 托管，无需每日打包；此处备份的是“重建服务器所需”的配置。
# 建议 cron：30 4 * * * root /opt/hexblog-ops/backup.sh
set -uo pipefail

DEST=/www/backup/hexblog
LOG_FILE=/www/wwwlogs/hexblog-backup.log
KEEP=14
TS=$(date +%Y%m%d-%H%M%S)

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" >>"$LOG_FILE"; }

mkdir -p "$DEST"
chmod 700 "$DEST"

TAR_FILE="$DEST/config-$TS.tar.gz"
FILES=(
    www/server/panel/vhost/nginx/82.158.230.76.conf
    www/server/panel/vhost/cert/hexblog.top
    opt/hexblog-ops
    etc/logrotate.d/hexblog
    etc/cron.d/hexblog
)

# 只打包存在的路径
EXISTING=()
for f in "${FILES[@]}"; do
    [ -e "/$f" ] && EXISTING+=("$f")
done

if ! tar -czf "$TAR_FILE" -C / "${EXISTING[@]}" 2>>"$LOG_FILE"; then
    log "错误：备份打包失败"
    exit 1
fi

log "备份完成：$(du -h "$TAR_FILE" | cut -f1)  $TAR_FILE"

# 仅保留最近 N 份
ls -1t "$DEST"/config-*.tar.gz 2>/dev/null | tail -n +$((KEEP + 1)) | while read -r old; do
    rm -f "$old"
done

exit 0
