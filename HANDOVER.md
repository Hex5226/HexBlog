---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: 0c7dbeb585f6008cc37be2d80691fbbb_6131e393f17f11f1b78a525400de85a5
    ReservedCode1: EVj/84JP9cMS9uWGp30djyxBr95XE6CP2ZvmpK+yUSNUrd9OSAlhi55hNPuxYzi55EuNHswZXjZDB1rgpBP89G6g7NcLaqr1F7FaHRKQLuX0TbzVTX8rzqiXUxfbczOTIcETL1lxZ+gfByPC6te7q+CNMTbRPnPUmiwZbsFlkfCxGgN0pnXqVegalG8=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: 0c7dbeb585f6008cc37be2d80691fbbb_6131e393f17f11f1b78a525400de85a5
    ReservedCode2: EVj/84JP9cMS9uWGp30djyxBr95XE6CP2ZvmpK+yUSNUrd9OSAlhi55hNPuxYzi55EuNHswZXjZDB1rgpBP89G6g7NcLaqr1F7FaHRKQLuX0TbzVTX8rzqiXUxfbczOTIcETL1lxZ+gfByPC6te7q+CNMTbRPnPUmiwZbsFlkfCxGgN0pnXqVegalG8=
---

# HexBlog 项目继承文档

> 撰写日期：2026-12-06
> 最后更新：2026-12-06（线上停摆事故复盘 + 自动部署流水线 + 性能优化）
> 用途：交接项目全貌、技术细节与历史改动，供后续维护者（或未来的自己）快速上手。

---

## 一、项目概览

| 项目 | 内容 |
|---|---|
| 站点名称 | HexBlog |
| 站点地址 | https://hexblog.top |
| 作者署名 | Hex |
| 站点副标题 | 🌸 技术小站 |
| 个人签名 | 希君生羽翼，一化北溟鱼。 |
| 仓库 | git@github.com:Hex5226/HexBlog.git（分支 main，公开仓库） |
| 本地路径 | `D:\Project\Blog` |
| 生产服务器 | 自有云服务器（Ubuntu，2 vCPU / 2 GB 内存 + 3 GB swap），SSH 端口 28822，仅密钥登录 |
| 主题来源 | 基于开源模板 Ryuchan（kobaridev/RyuChan）二次开发；`package.json` 中 name 已改为 `hexblog`，version 2.0.0 |
| 内容定位 | 计算机硬件/外设科普、系统排障笔记、编程学习笔记、动漫与音乐等杂项 |

站点是纯静态博客，构建产物为 `dist/`，无服务端运行时依赖。

---

## 二、技术栈

### 核心框架

| 组件 | 版本 | 说明 |
|---|---|---|
| Astro | ^5.9.0 | 静态站点生成，`output: "static"` |
| Tailwind CSS | ^3.4.17 | 原子化样式 |
| daisyUI | ^4.12.24 | 组件层，主题由 `data-theme` 属性驱动 |
| React | ^19.2.3 | 仅用于交互岛屿组件（如 ArchiveList） |
| TypeScript | ^5.8.3 | 类型支持，`astro check` 参与构建 |

### 功能插件

| 能力 | 实现 |
|---|---|
| 文章正文 | `@astrojs/mdx` + Astro Content Collections（Markdown/MDX） |
| 站内搜索 | Pagefind（构建后生成索引到 `public/pagefind`） |
| 代码高亮 | Shiki，自定义工具栏 + 复制按钮（见 `astro.config.mjs` 的 transformers） |
| 数学公式 | remark-math + rehype-katex |
| 页面过渡 | @swup/astro、astro-vtbot |
| 图片优化 | sharp（**关键依赖**，显式声明，见第四节） |
| 压缩优化 | @playform/compress、terser |
| RSS / 站点地图 | @astrojs/rss、@astrojs/sitemap |
| 音乐播放 | 自研组件 widgets/MusicPlayer + GlobalAudio |

### 本地运行环境

- Node.js：开发机 v24.16.0，服务器 v22.23.4（Astro 5 要求 ≥18.17）
- 包管理：开发机 pnpm 10.6.1，服务器 pnpm 12.16.1；锁文件 lockfileVersion 9.0，两端兼容
- 仓库带 `pnpm-lock.yaml`，请勿混用 npm/yarn

---

## 三、目录结构

```
D:\Project\Blog
├── astro.config.mjs        # Astro 主配置：集成、Markdown、Shiki、SCSS
├── ryuchan.config.yaml     # 站点总配置（站点信息/用户/GitHub/统计/评论）
├── tailwind.config.mjs     # Tailwind 配置（含 darkMode，关键）
├── pnpm-workspace.yaml     # 允许 esbuild/sharp/swup/unrs-resolver 的构建脚本
├── public/                 # 静态资源，原样拷贝到 dist 根
│   ├── banner/  image/  js/
│   ├── favicon.png  logo.png  profile.png  home.webp
│   ├── anime-list.json     # 追番数据
│   └── rss-style.xsl       # RSS 美化样式
├── scripts/
│   ├── fetch-music-duration.mjs   # 预取音乐时长（build 前置）
│   └── ops/                      # 服务器运维脚本（自动部署/看门狗/备份/初始化/vhost 副本）
└── src/
    ├── config.ts           # 解析 ryuchan.config.yaml 并导出常量
    ├── content/
    │   ├── config.ts               # 内容集合 schema（frontmatter 校验）
    │   ├── blog/                   # 正式文章目录（当前 10 篇）
    │   └── *.md                    # 首页栏目文章（新手必看/疑难杂症等 8 篇）
    ├── pages/              # 路由页面
    ├── components/         # 组件（含 sidebar/、widgets/、comments/、write/）
    ├── layouts/            # BaseLayout.astro 等
    ├── styles/  utils/  lib/  plugins/  i18n/  integration/  interface/
    └── assets/  data/
```

### 页面路由（src/pages）

`blog/`（文章列表与详情）、`write/`（在线写文章）、`project.astro`（项目展示）、`about.astro`、`friend.astro`（友链）、`music.astro`、`anime.astro`（追番）、`navigation.astro`（导航）、`config.astro`（可视化配置）、`404.astro`、`[...page].astro`（首页分页），以及 `rss.xml.ts`、`sitemap.xml.ts`、`robots.txt.ts`。

---

## 四、配置入口速查

| 想改什么 | 改哪个文件 |
|---|---|
| 站点标题、副标题、语言、favicon | `ryuchan.config.yaml` → `site` |
| 首页 Banner 图、高度、打字机文案 | `ryuchan.config.yaml` → `site.banner` / `site.pages.home` |
| 作者昵称、头像、个人主页、社交图标 | `ryuchan.config.yaml` → `user` |
| GitHub 信息卡片 | `ryuchan.config.yaml` → `github` |
| 统计 / 评论 | `ryuchan.config.yaml` → `umami` / `comments`（当前均为 `enable: false`） |
| 界面文案（中英文） | `src/i18n/translations.yaml` |
| 构建集成、代码高亮、数学公式 | `astro.config.mjs` |
| 深色模式规则 | `tailwind.config.mjs` → `darkMode` |
| 文章的字段约束 | `src/content/config.ts` |
| 部署与服务器运维 | `scripts/ops/`（详见第五节） |
| 线上 Nginx 配置副本 | `scripts/ops/nginx-hexblog.conf` |

### 文章 frontmatter 规范

```yaml
---
title: 学习笔记：Python          # 必填
description: 一句话摘要          # 必填
pubDate: 2026-08-31             # 必填
updated: 2026-09-01             # 选填
image: /image/cover.jpg         # 选填，封面
badge: 推荐                      # 选填，角标
draft: false                    # 草稿为 true 时不发布
categories: [学习笔记]           # 选填，需去重
tags: [编程, 学习笔记]            # 选填，需去重
---
```

文章放入 `src/content/blog/`，文件名即 URL slug。图片建议放 `public/image/`。

---

## 五、构建与部署

### 本地命令

```bash
pnpm install          # 安装依赖
pnpm dev              # 本地开发（默认 localhost:4321）
pnpm build            # 完整构建：预取音乐时长 → astro check → astro build → pagefind 索引
pnpm preview          # 预览构建产物
```

`pnpm build` 会串联执行 `prefetch:music`、`astro check`、`astro build`、`pagefind --site dist`，任何一环失败都会中断。

### 自动化部署（当前方式）

**日常只需 `git push`，服务器会在 1 分钟内自动完成构建与上线。**

```
本地 git push → GitHub main
      ↓ 服务器 cron 每分钟 git fetch，发现新提交
git pull --ff-only →（package.json / pnpm-lock.yaml 有变更时）pnpm install --frozen-lockfile
      ↓
astro build（NODE_OPTIONS 堆上限 1024 MB）→ pagefind 索引
      ↓
发布到 /www/wwwroot/hexblog-releases/<时间戳>-<commit>
      ↓
原子切换软链 /www/wwwroot/hexblog-current → 新版本
      ↓
健康检查（本机 HTTPS 首页含 "HexBlog" + /blog/ 返回 200）
      ↓ 失败则自动切回上一版本并删除半成品
保留最近 3 个 release，更早的自动清理
```

核心实现是 `scripts/ops/deploy.sh`，服务器实际执行 `/opt/hexblog-ops/` 下的副本（部署成功后自动从仓库同步更新，避免脚本自改中断）。

手动操作：

```bash
bash /opt/hexblog-ops/deploy.sh --check   # 仅检测远端是否有新提交
bash /opt/hexblog-ops/deploy.sh --force   # 用当前 HEAD 重新构建发布
tail -f /www/wwwlogs/hexblog-deploy.log   # 查看部署日志
```

> **推送通道**：`origin` 使用 HTTPS，本机凭据保存在系统凭据管理器（令牌文件在仓库之外），`git push` 可直接使用。换机器时需自备凭据，或改用 SSH 密钥（配好后 `git remote set-url origin git@github.com:Hex5226/HexBlog.git` 即可）。

> **为什么服务器不跑 `astro check`**：该机 2 GB 内存，`astro check` 峰值超过 1 GB 会 OOM（实测 1024 MB 堆即触发）。类型检查保留为本地质量门（推送前 `pnpm check`），服务器只负责构建。
>
> **内存守卫**：构建前检查 MemAvailable，低于 900 MB 自动推迟到下一分钟；nginx 已设 `OOMScoreAdjust=-900`，极端情况下被 OOM 的是构建进程而不是站点。

### 回滚

- 自动：健康检查失败时脚本自动切回上一版本。
- 手动：软链切换是原子的，无需 reload nginx。

```bash
ls -1 /www/wwwroot/hexblog-releases/
ln -sfn /www/wwwroot/hexblog-releases/<目标版本> /www/wwwroot/hexblog-current
```

### 服务器运维脚本

| 脚本 | 作用 | 调度 |
|---|---|---|
| `/opt/hexblog-ops/deploy.sh` | 检测远端 → 构建 → 原子发布 → 健康检查/回滚 | 每分钟（`/etc/cron.d/hexblog`） |
| `/opt/hexblog-ops/watchdog.sh` | 探测首页，连续 2 次失败则清 pid 并重启 nginx | 每 2 分钟 |
| `/opt/hexblog-ops/backup.sh` | 备份 nginx 配置、证书、运维脚本 | 每天 04:30，保留 14 份 |
| `/opt/hexblog-ops/install.sh` | 幂等初始化（目录/脚本/cron/logrotate/首次迁移） | 手动 |

日志：`/www/wwwlogs/hexblog-deploy.log`、`hexblog-watchdog.log`、`hexblog-backup.log`，由 `/etc/logrotate.d/hexblog` 轮转（nginx 日志按天保留 14 天）。备份目录 `/www/backup/hexblog/`。

### 部署架构

- 服务器：自有云服务器（Ubuntu，2 vCPU / 2 GB 内存 + 3 GB swap），Nginx 1.20.2 承载静态站点
- 站点根目录：软链 `/www/wwwroot/hexblog-current` → `/www/wwwroot/hexblog-releases/<版本>`
- 源码镜像：`/www/wwwroot/hexblog`（含 `.git`，`origin` 为 HTTPS 公开仓库，服务器无需任何凭据即可拉取）
- 兼容处理：`/www/wwwroot/hexblog/dist` 也是指向 `hexblog-current` 的软链，宝塔面板里的旧目录设置因此仍然有效
- 历史遗留的桌面脚本 `deploy-hexblog.ps1` / `一键部署HexBlog.bat` 已不再使用，仅作应急参考

### 性能要点

- 缓存分层：`/_astro/*`（文件名带哈希）1 年、`/pagefind/*` 7 天、`/image/` `/banner/` 与其他静态资源 30 天、HTML `no-cache`
- 安全与传输：HSTS、`X-Content-Type-Options`、`X-Frame-Options`、`Referrer-Policy`、`Permissions-Policy`；TLS 1.2/1.3 + `ssl_session_cache`
- 压缩：gzip 生效（首页 150 KB → 31 KB）
- 图片：头像由 5.9 MB 压缩到 35 KB；横幅均为 3 KB 级 webp
- 字体：Google Fonts 改为 `media="print" + onload` 异步加载，国内网络下不再阻塞首屏

> **不要在服务器上手工 `pnpm build`。** 2 GB 内存限制仍在，构建一律走 `deploy.sh`（带堆上限、内存守卫与自动回滚）。

---

## 六、历史改动记录

按时间顺序，记录每次动刀的原因、落点与结果。

### 1. 仓库环境与同步

本地仓库 `D:\Project\Blog` 曾落后远程多个提交。Windows 下 git 会因目录所有者不匹配报 `dubious ownership`，解决办法：

```bash
git -c safe.directory='*' status
```

### 2. 项目栏目与 Gitee / GitHub 双源发布

- `src/pages/project.astro` 新增「Windows 更新管理工具」展示卡片，下载按钮指向 Gitee Releases 外链
- 双源同步策略：源码同步推 Gitee 与 GitHub，exe 二进制走 Gitee Releases 供国内下载
- 当前版本：v1.0.2，链接 `.../windows-update-tool-source/releases/download/v1.0.2/win_update_tool_v102.exe`，卡片 badge 显示 v1.0.2
- 相关提交：`0713da8`（新增卡片）、`bc9dd42`（更新至 v1.0.2）

### 3. Vercel 构建失败修复（sharp）

- 现象：Vercel 构建报 `MissingSharp`
- 根因：Astro 图片优化依赖 sharp，原先是可选传递依赖，未被安装
- 修复：`package.json` 显式声明 `sharp: ^0.35.4`，并在 `pnpm-workspace.yaml` 的 `allowBuilds` 中放行
- 结果：本地 `pnpm build` 退出码 0，共生成 40 个页面
- 相关提交：`fdf1598`

### 4. 主题与配色修复

| 问题 | 根因 | 处理 |
|---|---|---|
| 白天模式导航栏文字看不清 | 颜色变量未按 `data-theme` 区分 | 调整 `Navbar.astro` 等组件的文字色 |
| 默认应进入夜间模式 | 无 localStorage 时初始化值不对 | `BaseLayout.astro` 初始化脚本默认写入 `dracula`（`data-theme="dracula"`、`data-theme-type="dark"`） |
| 主题切换按钮图标反了 | `ThemeToggle.astro` / `MobileSettings.astro` 的 `if (isDark)` 显隐分支写反 | 反转分支：dark 显示月亮、light 显示太阳 |

> 说明：用户曾反馈「明明设了默认夜间却显示白天」，排查确认是浏览器 localStorage 残留旧值（`light` / `corporate`）优先于默认值导致，非代码缺陷。清缓存后表现正常。

### 5. Banner 与其他界面增强

- `f2182a0`：light / dark 双套 Banner 渐变 + CSS 漂移动画
- `ecbb69c`：修复搜索页重复 UI 与索引问题
- `5a1823a`：`moduleResolution` 改为 `bundler`，回退部分 toolbox 改动

### 6. 云服务器迁移与宝塔环境

- 从 Vercel 迁到自有服务器（静态托管），目的是国内访问速度与免备案
- 环境：Ubuntu、Node.js v20.20.2、pnpm 12.16.1、Nginx 1.20.2，配置 1 GB swap
- 站点绑定 IP 与域名，根目录指向 `/www/wwwroot/hexblog/dist`
- 坑：宝塔 Web 面板异常时（返回 404），曾绕过 HTTP 层直接调用面板内部 API 建站；`nginx.conf` 被清空时需按模板重写

### 7. 域名解析与 HTTPS

- 阿里云 DNS 添加 A 记录：`hexblog.top` 与 `www.hexblog.top` 均指向服务器 IP
- 用 acme.sh 申请 Let's Encrypt ECC 证书，证书位于 `/www/server/panel/vhost/cert/hexblog.top/`
- 续期钩子使用 `/etc/init.d/nginx reload`（`force-reload` 会报错）
- 跳转规范化：HTTP → HTTPS（301）、`www` → 主域（301）、主域 HTTPS 返回 200

### 8. Umami 统计残留清理

- 现象：配置里 `umami.enable: false`，但每个页面 HTML 仍内联 `umami-gules-sigma.vercel.app` 域名
- 根因：`ProfileBar.astro` 中的 `<script>` 未受 `enable` 判断包裹，`define:vars` 会无条件输出
- 修复：用条件包裹整段 script 标签
- 结果：重新构建后 HTML 中不再出现 `vercel.app`
- 注意：统计与评论方案**已正式放弃**，配置项保留但保持 `enable: false`，不要再接回来

### 9. 娱乐板块主题切换不同步（最后一个功能提交）

- 现象：切换主题时音乐播放器会「慢半拍」变色，普通卡片立即生效
- 排查：用浏览器实测采样，确认根因不是主题触发机制，而是过渡动画——播放器容器带 `transition-colors duration-300`，卡片是 `transition-duration: 0s`
- 修复两步：
  1. `tailwind.config.mjs` 增加 `darkMode: ['selector', '[data-theme-type="dark"]']`，让 Tailwind 的 `dark:` 变体跟随站点主题，而非系统偏好
  2. `MusicPlayer.astro` 主屏容器改为 `transition-none`；`GlobalAudio.astro` 迷你卡片改为 `transition-[transform,opacity]`
- 结果：dark ↔ light 均在同一帧到位，与普通卡片完全同步
- 提交：`d4af08e`（8 文件 +31/−12），涉及 `Navbar.astro`、`sidebar/ProfileBar.astro`、`widgets/GlobalAudio.astro`、`widgets/MobileSettings.astro`、`widgets/MusicPlayer.astro`、`widgets/ThemeToggle.astro`、`layouts/BaseLayout.astro`、`tailwind.config.mjs`

### 10. 部署脚本化

将「本地构建 → 打包 → 上传 → 原子替换 → 验证」固化成 PowerShell 脚本，避免每次手工敲命令和漏步骤。见第五节。

> 该脚本已于 2026-12-06 被服务器端自动部署流水线取代，不再使用。

### 11. 2026-12-06 线上停摆事故与运维重建

**事故**：站点自 2026-11-27 06:00 起不可访问，持续 9 天 16 小时，期间无人发现。

- 表象：ICMP 通（62 ms），TCP 22/80/443 全部超时（本机与 6 个外部节点结果一致），初判像防火墙黑洞。
- 实际：SSH 不在 22 而是 **28822**；ufw 只放行 28822/80/443/28888，因此其他端口超时属于正常表现。
- 根因：11-27 06:00:37 一次 stop→start 循环，4 个 worker 残留未退出；`/etc/init.d/nginx` 的启动判断只检查 pid 文件里的进程号是否存在于 `ps`，误判「已在运行」并 `exit 1`。此后 nginx 再未启动，`nginx.pid` 留成 0 字节。
- 恢复：删除空 pid 文件后 `systemctl start nginx`，验证 200 / 301 跳转 / 证书 / 子页面全部正常。
- 同窗口有 `unattended-upgrades`（06:00:29 起升级 4 个库包）与 PackageKit 调用，但 dpkg 与 auth 日志已轮转，**无法 100% 归因触发者**。

**重建**（本次改动）：

1. 自动部署流水线：push 后 1 分钟内自动构建、原子发布、健康检查、失败回滚（见第五节）。
2. 看门狗：每 2 分钟探测，连续失败则清 pid 并拉起 nginx，避免同类事故再次长期无人察觉。
3. 日志轮转：`/etc/logrotate.d/hexblog`，此前访问日志单文件已涨到 60 MB 且无轮转。
4. 配置备份：每天 04:30 备份 vhost / 证书 / 运维脚本，保留 14 份。
5. swap 由 1 GB 扩到 3 GB 并写入 fstab；nginx 增加 `OOMScoreAdjust=-900`。
6. 性能：静态资源分层缓存、安全响应头、TLS 会话缓存；头像 5.9 MB → 35 KB；字体异步加载；删除未使用资源（`home.webp`/`logo.png`/`sakura.png`）与失效的 Vercel 统计注入；修复 `astro.config.mjs` 中重复的 `vite` 键（导致 `define`/`envPrefix` 被覆盖）。
7. 清理：`dist_bak`、仓库外残留构建目录、旧 vhost `.bak`、`/tmp` 遗留包，并删除本地游离分支 `cobalt-analytical`。

---

## 七、维护约定与注意事项

1. **密钥不落库**：GitHub / Gitee 令牌存放在仓库目录之外（如 `D:\Project\github.txt`、`D:\Project\Gitee.txt`），禁止写入 `.git/config`、禁止提交、禁止在日志或对话中明文回显。
2. **推送即发布**：改完代码本地 `pnpm check`（或 `pnpm build`）通过后再 `git push`，服务器 1 分钟内自动上线。不要再手工构建上传，也不要在服务器上手工 `pnpm build`。
3. **主题体验基准**：默认进入夜间模式；白天模式导航栏文字为深色；切换按钮图标语义必须是「light 显示太阳、dark 显示月亮」。
4. **服务器只做构建，不做类型检查**：2 GB 内存下 `astro check` 会 OOM；服务器构建由 `deploy.sh` 负责（堆上限 1024 MB + 内存守卫 + 自动回滚）。
5. **不要手改线上产物**：`/www/wwwroot/hexblog-current` 是软链，内容全部来自 git，手工改动会在下次部署被覆盖。
6. **vhost 有仓库副本**：线上 `82.158.230.76.conf` 与 `scripts/ops/nginx-hexblog.conf` 对应，改了线上配置记得回写仓库，避免下次迁移丢失。
7. **面板与 SSH 凭据**：由站点所有者单独保管，不写入本文档、不提交仓库。SSH 仅密钥登录、端口 28822。
8. **版本基线**：自动化部署流水线于 2026-12-06 落地并完成推送即发布验证，具体提交以 `git log` 为准。

---

## 八、待定事项

以下问题尚未有结论，接手者可自行判断：

- 监控告警尚未外发：看门狗只写本地日志，未接邮件 / IM 通知（可接宝塔告警或第三方探活）
- 宝塔面板 28888 对公网开放，建议改为仅本机监听 + SSH 隧道，或在防火墙限制来源 IP
- Google Fonts 在国内不可达，当前为异步加载 + 系统字体兜底，后续可考虑自托管字体子集
- 未接入 CDN（静态资源缓存头已就绪，接 CDN 时需注意发布后刷新缓存）
- `nav.hexblog.top` 导航子站是否迁到自有服务器（当前与主站分离）
- 迁到自有服务器后，Vercel 上的旧部署是否彻底停用（仓库内 `vercel.json` 已于 2026-12-07 移除，需要时从 git 历史恢复）
- 搜索引擎收录情况未主动提交
- 流量统计口径不统一：Clarity 仍在线（`BaseLayout.astro` 硬编码），Umami 已废弃

---

## 九、快速上手清单

1. 装 Node.js ≥ 20 与 pnpm
2. `cd D:\Project\Blog && pnpm install`
3. `pnpm dev` 起本地服务，访问 `http://localhost:4321`
4. 改配置优先看 `ryuchan.config.yaml`，改样式看 `tailwind.config.mjs` 与 `src/styles/`
5. 写文章丢进 `src/content/blog/`，`draft: false` 才会发布
6. 推送前 `pnpm check` 通过，然后 `git push`；1 分钟内自动部署，回滚方式见第五节
*（内容由AI生成，仅供参考）*
