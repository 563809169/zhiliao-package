# plugins 目录

服务端容器以只读方式挂载本目录到 `/data/plugins`，用于存放可选插件安装包（如飞书 CLI 各平台 zip）。
留空即可，服务端会在需要时按配置回源下载（`ZHILIAO_PLUGIN_REMOTE_FALLBACK=true`，默认开启）。
如需离线部署，可把对应 zip 放入本目录后重启 server 容器。
