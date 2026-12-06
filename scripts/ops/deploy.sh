#!/usr/bin/env bash
# HexBlog 服务器端自动部署脚本
#
# 流程：检测远端新提交 -> 快进拉取 ->（按需）安装依赖 -> 构建 -> 发布到 releases
#       -> 原子切换 current 软链 -> 健康检查 -> 失败自动回滚 -> 清理旧版本
#
# 用法：
#   deploy.sh            # 有更新则部署
#   deploy.sh --check    # 只检测（供 cron 每分钟调用）
#   deploy.sh --force    # 强制用当前 HEAD 重新构建发布
set -uo pipefail

REPO_DIR=/www/wwwroot/hexblog
RELEASES_DIR=/www/wwwroot/hexblog-releases
CURRENT_LINK=/www/wwwroot/hexblog-current
BUILD_ROOT="$REPO_DIR/.build"
LOG_FILE=/www/wwwlogs/hexblog-deploy.log
LOCK_FILE=/var/lock/hexblog-deploy.lock
OPS_DIR=/opt/hexblog-ops
BRANCH=main
HEAP_MB=1024
KEEP_RELEASES=3
SITE_HOST=hexblog.top

PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/root/.local/share/pnpm
export PATH

MODE="${1:-}"

log() { printf '[%s] %s\n' "$(date '+%F %T')" "$*" >>"$LOG_FILE"; }

# 抑制重复报错刷屏：$1=key $2=间隔秒 $3=消息
log_throttled() {
    local f="/var/run/hexblog-$1.throttle" now last
    now=$(date +%s)
    last=$(cat "$f" 2>/dev/null || echo 0)
    if [ $((now - last)) -ge "$2" ]; then
        echo "$now" >"$f"
        log "$3"
    fi
}

mkdir -p "$(dirname "$LOG_FILE")" /var/run 2>/dev/null

# 单实例锁，避免 cron 与手动部署重叠
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    log_throttled "lock" 300 "已有部署任务在运行，跳过本次触发"
    exit 0
fi

cd "$REPO_DIR" || { log "错误：仓库目录 $REPO_DIR 不存在"; exit 1; }

# ---------- 1. 检测远端更新 ----------
if ! git fetch --prune --quiet origin "$BRANCH" 2>>"$LOG_FILE"; then
    log_throttled "fetch" 900 "警告：git fetch 失败（网络或 GitHub 不可达），保持当前版本"
    exit 0
fi

LOCAL=$(git rev-parse HEAD)
REMOTE=$(git rev-parse "origin/$BRANCH" 2>/dev/null)

if [ -z "$REMOTE" ]; then
    log "错误：无法解析 origin/$BRANCH"
    exit 1
fi

if [ "$MODE" != "--force" ]; then
    if [ "$LOCAL" = "$REMOTE" ]; then
        exit 0
    fi
    if git merge-base --is-ancestor "$REMOTE" "$LOCAL"; then
        log_throttled "local-ahead" 900 "本地仓库领先远端（$LOCAL），跳过部署"
        exit 0
    fi
fi

log "===== 开始部署：$LOCAL -> $REMOTE（模式：${MODE:-auto}）====="

# ---------- 2. 拉取源码 ----------
if ! git merge --ff-only "origin/$BRANCH" >>"$LOG_FILE" 2>&1; then
    log "错误：无法快进合并，仓库存在本地改动或分叉，已放弃部署"
    exit 1
fi
NEW_HEAD=$(git rev-parse --short HEAD)

# ---------- 3. 依赖变更时安装 ----------
CHANGED_FILES=$(git diff --name-only "$LOCAL" "$NEW_HEAD" 2>/dev/null || true)
if echo "$CHANGED_FILES" | grep -qE '^(package\.json|pnpm-lock\.yaml)$'; then
    log "检测到依赖变更，执行 pnpm install --frozen-lockfile"
    if ! pnpm install --frozen-lockfile --prefer-offline >>"$LOG_FILE" 2>&1; then
        log "错误：依赖安装失败，保持当前线上版本"
        exit 1
    fi
fi

# ---------- 4. 构建 ----------
# 说明：服务器仅 2 GB 内存，astro check 峰值超过 1 GB 会 OOM，
#       类型检查保留为本地 quality gate（pnpm check），服务器只做构建。
rm -rf "$BUILD_ROOT"
mkdir -p "$BUILD_ROOT"

# 内存守卫：可用内存不足时跳过本轮，等下一分钟重试，避免把 nginx 一起拖垮
AVAIL_KB=$(awk '/MemAvailable/ {print $2}' /proc/meminfo)
if [ "${AVAIL_KB:-0}" -lt 900000 ]; then
    log_throttled "mem" 300 "警告：可用内存仅 $((AVAIL_KB / 1024)) MB，暂缓构建"
    rmdir "$BUILD_ROOT" 2>/dev/null || true
    exit 0
fi

log "开始 astro build（可用内存 $((AVAIL_KB / 1024)) MB，堆上限 ${HEAP_MB} MB）"
if ! NODE_OPTIONS="--max-old-space-size=$HEAP_MB" ./node_modules/.bin/astro build --outDir "$BUILD_ROOT/dist" >>"$LOG_FILE" 2>&1; then
    log "错误：构建失败，保持当前线上版本"
    exit 1
fi

log "生成 Pagefind 搜索索引"
if ! ./node_modules/.bin/pagefind --site "$BUILD_ROOT/dist" >>"$LOG_FILE" 2>&1; then
    log "警告：Pagefind 索引生成失败，站内搜索可能不可用"
fi

# ---------- 5. 发布到 releases ----------
mkdir -p "$RELEASES_DIR"
REL_NAME="$(date +%Y%m%d-%H%M%S)-$NEW_HEAD"
REL_DIR="$RELEASES_DIR/$REL_NAME"
if ! mv "$BUILD_ROOT/dist" "$REL_DIR"; then
    log "错误：移动构建产物失败"
    exit 1
fi
chmod -R a+rX "$REL_DIR"
rmdir "$BUILD_ROOT" 2>/dev/null || true

PREV_TARGET=$(readlink -f "$CURRENT_LINK" 2>/dev/null || true)

# ---------- 6. 原子切换 ----------
TMP_LINK="$CURRENT_LINK.tmp.$$"
ln -sfn "$REL_DIR" "$TMP_LINK"
if ! mv -Tf "$TMP_LINK" "$CURRENT_LINK"; then
    log "错误：切换 current 软链失败"
    exit 1
fi

# ---------- 7. 健康检查与回滚 ----------
health_check() {
    local code body
    code=$(curl -sk -o /dev/null -w '%{http_code}' --max-time 8 --resolve "$SITE_HOST:443:127.0.0.1" "https://$SITE_HOST/" 2>/dev/null)
    [ "$code" = "200" ] || { echo "$code"; return 1; }
    body=$(curl -sk --max-time 8 --resolve "$SITE_HOST:443:127.0.0.1" "https://$SITE_HOST/" 2>/dev/null)
    echo "$body" | grep -qi "hexblog" || { echo "content-mismatch"; return 1; }
    local page
    page=$(curl -sk -o /dev/null -w '%{http_code}' --max-time 8 --resolve "$SITE_HOST:443:127.0.0.1" "https://$SITE_HOST/blog/" 2>/dev/null)
    [ "$page" = "200" ] || { echo "blog-$page"; return 1; }
    return 0
}

OK=0
for i in 1 2 3; do
    if health_check; then OK=1; break; fi
    sleep 2
done

if [ "$OK" != "1" ]; then
    REASON=$(health_check 2>&1 || true)
    log "错误：健康检查失败（$REASON），执行回滚"
    if [ -n "$PREV_TARGET" ] && [ -d "$PREV_TARGET" ]; then
        ln -sfn "$PREV_TARGET" "$TMP_LINK" && mv -Tf "$TMP_LINK" "$CURRENT_LINK"
        log "已回滚到上一版本：$(basename "$PREV_TARGET")"
        rm -rf "$REL_DIR"
    else
        log "严重：没有可回滚的历史版本，请人工介入"
    fi
    exit 1
fi

log "✅ 部署成功：$NEW_HEAD -> $REL_NAME"

# ---------- 8. 同步运维脚本（仓库为准） ----------
if [ -d "$OPS_DIR" ] && [ -d "$REPO_DIR/scripts/ops" ]; then
    for f in "$REPO_DIR"/scripts/ops/*.sh; do
        [ -f "$f" ] || continue
        b=$(basename "$f")
        if ! cmp -s "$f" "$OPS_DIR/$b"; then
            cp -f "$f" "$OPS_DIR/.$b.new" && chmod 755 "$OPS_DIR/.$b.new" && mv -f "$OPS_DIR/.$b.new" "$OPS_DIR/$b"
            log "已同步运维脚本：$b"
        fi
    done
fi

# ---------- 9. 清理旧版本 ----------
CURRENT_TARGET=$(readlink -f "$CURRENT_LINK" 2>/dev/null || true)
KEPT=0
for d in $(ls -1dt "$RELEASES_DIR"/*/ 2>/dev/null); do
    d=${d%/}
    [ "$d" = " $CURRENT_TARGET" ] && continue
    [ "$d" = "$CURRENT_TARGET" ] && { KEPT=$((KEPT + 1)); continue; }
    KEPT=$((KEPT + 1))
    if [ "$KEPT" -gt "$KEEP_RELEASES" ]; then
        rm -rf "$d"
    fi
done

log "===== 部署流程结束 ====="
exit 0
