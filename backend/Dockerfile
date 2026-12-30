# 后端运行镜像：只复制预构建 jar，不包含源码、不执行编译
FROM docker.m.daocloud.io/library/eclipse-temurin:17-jre

WORKDIR /app

# graphviz：图表（PlantUML 等）布局引擎；中文字体：保证中文标签排版准确
RUN sed -i -E 's@https?://(archive|security)\.ubuntu\.com/ubuntu@http://mirrors.aliyun.com/ubuntu@g; s@https?://ports\.ubuntu\.com/ubuntu-ports@http://mirrors.aliyun.com/ubuntu-ports@g' /etc/apt/sources.list.d/ubuntu.sources \
    && apt-get update \
    && apt-get install -y --no-install-recommends wget graphviz fonts-wqy-microhei \
    && rm -rf /var/lib/apt/lists/*

COPY zhiliao-server-0.2.0.jar /app/app.jar

EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
