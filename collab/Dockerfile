# 协同中继运行镜像：只复制已打包的单文件（压缩混淆产物），不含源码
FROM docker.m.daocloud.io/library/node:20-alpine

WORKDIR /app
ENV NODE_ENV=production

COPY server.cjs ./server.cjs

EXPOSE 3002
CMD ["node", "--max-old-space-size=96", "server.cjs"]
