# 本地 HTTPS：ydsgf.top + Caddy + DNS-01

- 状态：已部署（2026-12-02）
- 目标：不经过 Cloudflare，域名直连内网 IP，证书受信任，T3 只监听 loopback。
- 域名：`ydsgf.top`（阿里云 DNS，NS `dns19/dns20.hichina.com`）

## 1. 最终拓扑

```
手机/电脑
   │ https://office1.ydsgf.top  (DNS A → 10.226.101.94)
   ▼
Caddy :443（TLS 终止）
   │ reverse_proxy
   ▼
127.0.0.1:13773（T3 server，仅 loopback）

office2 同理：office2.ydsgf.top → 10.226.100.119 → Caddy :443 → 127.0.0.1:9876
```

- 没有 Cloudflare quick tunnel；旧 trycloudflare 进程已停止。
- 没有公网入站；域名 A 记录指向 RFC1918 地址，只有内网可达。
- T3 的 HTTP 端口不再暴露到 LAN。

## 2. DNS 记录（阿里云）

| 主机记录  | 类型 | 值               | TTL |
| --------- | ---- | ---------------- | --- |
| `office1` | A    | `10.226.101.94`  | 600 |
| `office2` | A    | `10.226.100.119` | 600 |
| `office`  | A    | `10.226.101.94`  | 600 |

验证：

```powershell
Resolve-DnsName office1.ydsgf.top
Resolve-DnsName office2.ydsgf.top
```

## 3. 证书（Let's Encrypt DNS-01）

- 客户端：`lego` v5.8.2（`C:\certs\lego\lego.exe`）
- DNS 提供商：`alidns`（阿里云 RAM 专用用户 `acme-dns`）
- 凭据：`C:\certs\aliyun.key` / `aliyun.secret`（ACL 仅当前用户）
- 关键参数：必须指定 IPv4 解析器，否则 lego 会尝试 IPv6 Cloudflare DNS 并失败：

```powershell
$env:ALICLOUD_ACCESS_KEY_FILE='C:\certs\aliyun.key'
$env:ALICLOUD_SECRET_KEY_FILE='C:\certs\aliyun.secret'
lego run --accept-tos --email acme@ydsgf.top --dns alidns `
  --dns.resolvers 223.5.5.5:53 --dns.resolvers 8.8.8.8:53 `
  --domains office1.ydsgf.top --path C:\certs
```

证书位置：

```
C:\certs\certificates\office1.ydsgf.top.crt
C:\certs\certificates\office1.ydsgf.top.key
C:\certs\certificates\office2.ydsgf.top.crt
C:\certs\certificates\office2.ydsgf.top.key
```

office2 的证书在 office1 签发后通过 scp 复制到 office2 的同一路径。

## 4. Caddy

两台都装了 `C:\caddy\caddy.exe`（v2.11.9），配置：

`C:\caddy\Caddyfile`（office1）：

```caddyfile
{
    auto_https off
}

https://office1.ydsgf.top {
    tls C:/certs/certificates/office1.ydsgf.top.crt C:/certs/certificates/office1.ydsgf.top.key
    reverse_proxy 127.0.0.1:13773
}
```

office2 改成 `office2.ydsgf.top` 和 `127.0.0.1:9876`。

`office1` 的 Caddyfile 还包含统一入口 `office.ydsgf.top`（同样反代 `127.0.0.1:13773`，独立证书），用于固定书签/快捷方式。

- 显式证书 + `auto_https off`，不做 ACME/80 重定向。
- Caddy 自动处理 WebSocket、Host、`X-Forwarded-*`。
- 已验证：`/ws?orchestrationProtocol=2` 经 Caddy 返回 401（缺凭据），说明 WS 升级被正确转发。

## 5. 常驻任务

| 机器    | 任务名                  | 内容                                     |
| ------- | ----------------------- | ---------------------------------------- |
| office1 | `Overmind Server 13773` | T3 `serve --host 127.0.0.1 --port 13773` |
| office1 | `Overmind Caddy 443`    | Caddy `:443`                             |
| office2 | `Overmind Server 9876`  | T3 `serve --host 127.0.0.1 --port 9876`  |
| office2 | `Overmind Caddy 443`    | Caddy `:443`                             |

全部是 **At logon / Interactive / Limited**，不存密码。

启动方式：任务动作是 `wscript.exe //B //Nologo <vbs>`，VBS 用 `WScript.Shell.Run ..., 0, True` 以隐藏窗口启动 PowerShell wrapper，因此不会出现前台 cmd/PowerShell 窗口。

```
G:\MessiahDocs\start-overmind-1.ps1
C:\caddy\start-caddy.ps1
D:\MessiahDocs\start-overmind-2.ps1

G:\MessiahDocs\run-server-hidden.vbs
C:\caddy\run-caddy-hidden.vbs
D:\MessiahDocs\run-server-hidden.vbs
```

注意：

- Caddy wrapper 不能用 `$ErrorActionPreference='Stop'`，否则 Caddy 写 stderr 日志会被 PowerShell 当成终止错误。当前用 `'Continue'`。
- 不要用命令行模式批量杀进程（例如按 `*start-overmind*` 匹配），会把执行命令的 shell/agent runner 自己也匹配掉；按端口 owner 或已知 PID 停。

## 6. 验证命令

```powershell
Invoke-WebRequest https://office1.ydsgf.top/ -UseBasicParsing
Invoke-WebRequest https://office2.ydsgf.top/ -UseBasicParsing
curl.exe -sS -o NUL -w "%{http_code} %{ssl_verify_result}
" https://office1.ydsgf.top/
```

配对：

```powershell
node apps/server/src/bin.ts pair --base-dir <home> --ttl 12h
# 把打印的 http://127.0.0.1:<port> 换成 https://office1.ydsgf.top
```

## 7. 续期（待自动化）

Let's Encrypt 证书 90 天有效。续期需要：

1. `lego renew --days 30 --path C:\certs`（带同样的 DNS 解析器参数）。
2. office2 的证书重新 scp 到 `GIH-D-27302`。
3. 重启两台的 `Overmind Caddy 443` 任务。

建议后续加一个月度计划任务；当前证书到期前手动执行一次即可。

## 8. 固定入口与 origin

- 环境目录存在浏览器的 IndexedDB（`t3code:connection-runtime` / `catalog` / `document`），按 **origin** 隔离。
- `https://office.ydsgf.top/` 是新的 origin，首次使用需要在它下面把各环境 Add 一次；之后固定不变。
- `https://office1.ydsgf.top/` 是另一个 origin，已有环境不会自动迁移到 `office`。
- 桌面 `Overmind.url` 指向 `https://office.ydsgf.top/`。
- 新设备仍然需要一次 enrollment；要实现“一个链接/二维码自动导入多台”，需要 Overmind 的 Fleet bundle / device-key enrollment 功能，T3 原生没有。

## 9. 安全注意

- `C:\certs\aliyun.key` / `.secret` 是 DNS 管理凭据，权限只给当前用户；不要提交、不要外发。
- 阿里云 RAM 用户只开 DNS 权限；如果担心泄露，签发后可轮换 AccessKey。
- 域名 A 记录指向内网 IP，公网不可达；不要给根域或其它子域加公网 A。
- T3 只绑 loopback，LAN 上只有 443 暴露；Caddy 是唯一入口。
- 旧的 quick tunnel 已停止；如果还有客户端保存了 trycloudflare environment，应删除并换成域名。
