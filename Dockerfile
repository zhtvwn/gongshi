# ---- 构建阶段 ----
FROM node:18-alpine AS builder
WORKDIR /app
COPY package.json package-lock.json ./
# 按 lockfile 精确安装，保证 NAS 上构建可复现
RUN npm ci --omit=dev

# ---- 运行阶段 ----
FROM node:18-alpine
WORKDIR /app
COPY --from=builder /app/node_modules ./node_modules
COPY package.json ./
COPY server.js ./
COPY data/ ./data/
COPY public/ ./public/

# 关键修复：从 NAS / SMB 共享复制进来的文件可能带 0600、属 root 的权限，
# 以非 root 的 node 用户运行时就会报 EACCES: open '/app/server.js'。
# 这里统一授予属主为 node，并补上全局读/执行位（a+rX 只给目录加 x）。
RUN chown -R node:node /app && chmod -R a+rX /app

ENV PORT=3000
ENV NODE_ENV=production
ENV HOME=/home/node

EXPOSE 3000

# 以非 root 用户运行（应用只读静态文件与数据，无需写权限）
USER node

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- "http://127.0.0.1:${PORT}/api/health" >/dev/null || exit 1

CMD ["node", "server.js"]
