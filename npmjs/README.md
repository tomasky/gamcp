# gamcp

用 MoonBit 实现的 Google Analytics MCP 服务器（stdio），对应
[googleanalytics/google-analytics-mcp](https://github.com/googleanalytics/google-analytics-mcp) 的只读/写工具集合。

## 安装与运行

### npm

```sh
npx -y @tomasko/gamcp --allow-write
```

首次运行会从 GitHub Releases 下载匹配平台的预编译二进制到用户缓存目录。

### 直接下载二进制

GitHub Releases 提供：

- `gamcp-linux-x86_64`（静态链接，musl，任意发行版可用）
- `gamcp-linux-aarch64`（静态链接，musl）
- `gamcp-darwin-aarch64`
- 每个文件都有对应的 `.sha256`

### 从源码构建

需要 MoonBit 工具链：

```sh
moon update
moon build --target native --release
./_build/native/release/build/cmd/gamcp/gamcp.exe --help
```

Linux 静态构建脚本（需要 `musl-tools`、`perl`、`curl`）：

```sh
GAMCP_OPENSSL_SHA256=967311f84955316969bdb1d8d4b983718ef42338639c621ec4c34fddef355e99 \
  ./scripts/build-linux-static.sh dist/gamcp-linux-x86_64
```

脚本会编译 musl 版 OpenSSL 并静态链接，把 `dlopen`/`dlsym` 指向二进制内的 OpenSSL 符号。
CI 的 `static-linux` 任务和 `Release` 工作流都使用这个脚本。

## 命令行

```
gamcp [--allow-write] [--transport stdio]
```

- `--allow-write`：启用写工具（创建注释、自定义维度、关键事件）。默认关闭，也可用环境变量 `ANALYTICS_MCP_ALLOW_WRITE`。
- `--transport stdio`：只支持 stdio。
- `--help`：显示帮助。

## 凭据

按以下顺序获取 access token：

1. `GOOGLE_ACCESS_TOKEN`：直接提供 Google OAuth access token。
2. `GOOGLE_APPLICATION_CREDENTIALS`：指向凭据 JSON 文件，或默认的 ADC 文件 `~/.config/gcloud/application_default_credentials.json`。
   只支持 `"type": "authorized_user"` 文件（由 `gcloud auth application-default login` 生成），用其中的 refresh token 换取 access token。`"type": "service_account"` 密钥文件不支持。
3. 可选 `GOOGLE_CLOUD_PROJECT`：设置 `x-goog-user-project` 请求头。

## MCP 客户端配置

```json
{
  "mcpServers": {
    "analytics-mcp": {
      "command": "npx",
      "args": ["-y", "@tomasko/gamcp"],
      "env": {
        "GOOGLE_APPLICATION_CREDENTIALS": "PATH_TO_CREDENTIALS_JSON"
      }
    }
  }
}
```

也可以用 `GOOGLE_ACCESS_TOKEN` 代替凭据文件。
需要写工具时在 `args` 中加 `--allow-write`。

## 工具

只读工具（默认启用，10 个）：

- `get_account_summaries`
- `list_google_ads_links`
- `get_property_details`
- `list_property_annotations`
- `list_key_events`
- `get_custom_dimensions_and_metrics`
- `run_report`
- `run_realtime_report`
- `run_funnel_report`
- `run_conversions_report`

写工具（需要 `--allow-write`，3 个）：

- `create_property_annotation`
- `create_custom_dimension`
- `create_key_event`

## 与原版的差异

- 只实现 stdio 传输；未实现 Streamable HTTP、多租户、内置 OAuth 2.1。
- 只支持用户凭据（`authorized_user` ADC）或 `GOOGLE_ACCESS_TOKEN`；不支持 `service_account` 密钥签名。
- 工具名称、参数和返回内容与原版等价；JSON 空格的排版不逐字符一致。

## 开发

```sh
moon check --target native --deny-warn
moon test --target native
moon info && moon fmt
cd npmjs && node --test
```
