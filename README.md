# HexBlog

Hex 的个人技术博客，基于 [Astro](https://astro.build) 构建的纯静态站点，线上地址：<https://hexblog.top>

内容以计算机硬件/外设科普、系统排障笔记、编程学习笔记为主，另有动漫、音乐等杂项。

## 技术栈

| 能力 | 实现 |
|---|---|
| 框架 | Astro 5（`output: "static"`） |
| 样式 | Tailwind CSS + daisyUI（主题由 `data-theme` 驱动） |
| 交互岛 | React 19（在线写作、归档列表等） |
| 内容 | Astro Content Collections（Markdown / MDX） |
| 搜索 | Pagefind（构建后生成索引） |
| 代码高亮 | Shiki + 自定义工具栏/复制按钮 |
| 数学公式 | remark-math + rehype-katex |
| 页面过渡 | @swup/astro、astro-vtbot |
| 其他 | RSS、Sitemap、图片优化（sharp）、压缩（@playform/compress） |

## 快速开始

```bash
pnpm install     # 安装依赖（请勿混用 npm / yarn）
pnpm dev         # 本地开发，默认 http://localhost:4321
pnpm check       # 类型检查（推送前的质量门）
pnpm build       # 完整构建：预取音乐时长 → astro check → astro build → Pagefind 索引
pnpm preview     # 预览构建产物
```

## 目录结构

```
.
├── astro.config.mjs        Astro 主配置（集成、Markdown、Shiki）
├── ryuchan.config.yaml     站点总配置（站点信息 / 用户 / GitHub / 菜单）
├── tailwind.config.mjs     Tailwind 配置（含 darkMode）
├── public/                 静态资源，原样拷贝到产物根目录
│   ├── image/<文章名>/      文章配图
│   ├── banner/             首页横幅
│   └── js/                 少量运行时脚本
├── scripts/
│   ├── fetch-music-duration.mjs   构建前预取音乐时长
│   └── ops/                       服务器运维脚本（自动部署/看门狗/备份）
├── src/
│   ├── content/blog/       文章（Markdown，文件名即 URL slug）
│   ├── pages/              路由页面
│   ├── components/         组件（含 sidebar / widgets / write 等子目录）
│   ├── layouts/            页面骨架
│   ├── styles/ utils/ lib/ 样式与工具
│   └── i18n/               界面文案（中英文）
└── HANDOVER.md             项目继承文档：架构、历史改动、运维约定（**维护前先读**）
```

## 写文章

文章放在 `src/content/blog/`，frontmatter 规范见 `src/content/config.ts`：

```yaml
---
title: 学习笔记：Python          # 必填
description: 一句话摘要          # 必填
pubDate: 2026-08-31             # 必填
updated: 2026-09-01             # 选填
image: /image/xxx/cover.webp    # 选填，封面
badge: 推荐                      # 选填，角标
draft: false                    # true 时不发布
categories: [学习笔记]           # 选填，需去重
tags: [编程, 学习笔记]            # 选填，需去重
---
```

图片放在 `public/image/<文章名>/`，正文用 `/image/<文章名>/xxx.webp` 引用。

## 部署

**推送即发布**：`git push` 后服务器在 1 分钟内自动拉取、构建、原子发布，失败自动回滚。

```bash
pnpm check        # 先本地自检
git push          # 之后无需任何操作
```

具体架构、回滚方式、服务器运维脚本与故障记录见 [HANDOVER.md](./HANDOVER.md)。

## 许可

基于开源模板 [RyuChan](https://github.com/kobaridev/RyuChan) 二次开发，遵循仓库内 [LICENSE](./LICENSE)。
