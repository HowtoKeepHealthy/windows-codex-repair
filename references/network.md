# 首条消息出现“正在重新连接 5/5”

1. 在 PowerShell 中从本技能目录执行 `& '.\scripts\Test-CodexNetwork.ps1'`。它优先使用运行中桌面 app-server 的同一可执行文件，缺失时使用 PATH 的 codex.exe 并且 DesktopStart 为空。后者只证明该 CLI 的状态。按需用 `-Minutes 30` 或传入经过确认的当前 `-ThreadId`。不显示密钥、代理地址或完整对话。仅在有 sqlite3 和兼容数据库时返回近期事件，最多 30 条。日志缺失或过时不能证明成功。
2. 对照本次消息时间、进程和线程。典型记录为 WS attempt，prewarm failed，stream retry 数次，HTTP fallback，随后普通 HTTP 请求成功。此时同一会话后续消息可能已很快。旧会话可能仍绑定 openai，即使配置文件选中了 openai_http。HTTP 401/405 仅说明端点有响应，禁用 WebSocket 时 doctor 的 ok 也不代表握手通过。
3. 只在已确认使用官方 ChatGPT 登录、Windows 已有用户信任的可用代理且需要测两条路径时，加 `-CompareOpenAI`。这会临时用内置 openai 分别禁用和启用 respect_system_proxy，均不持久化。若是第三方服务、已有代理环境变量、代理未启动或受管理设备，先解释其影响，别替用户切换服务或移除设置。若 doctor 参数或 JSON 字段不兼容，用同一 exe 的 `doctor --help`、`features list` 核实。旧版本没有该功能时说明更新选项。
4. 用户要求修复且禁用时 WebSocket 超时/拒绝、启用时得到 HTTP 101，才把此设置持久化。若两边均失败或已通，排查本轮错误、代理连通性与认证，避免反复改配置。对 401 鉴权失败、429 限流、服务错误和本地执行器的连接错误分别处理。
5. 先记录原值和是否存在，按当前文件内容做最小补丁。在实际生效的用户 config.toml 的唯一 `[features]` 下设置 `respect_system_proxy = true`。已有表或点式键就地修改，避免重复定义。默认内置 openai 无需显式设置。若确认是此前为本次故障新增的 openai_http 临时方案，可把顶层 `model_provider` 改回 `"openai"`，保留旧 provider 定义供旧会话使用。不要覆盖用户自选 provider。不要将 supports_websockets=false 当成内置连接的通用开关。
6. 不带临时覆盖重跑脚本两次，核实 Provider、RespectSystemProxy 和 Handshake。若解析失败或连通性变差，仅撤销本次补丁、复查。若后台启动早于配置修改，告知保存工作、从托盘完全退出一次然后重新打开。收到测试消息时检查新进程启动时间、该消息的重试与回退记录，结合用户实际体验报告。只能确认探针时明确标注，避免重复要求重启。
 
依据：[OpenAI 的 Windows 系统代理选项与重启说明](https://github.com/openai/codex/pull/58157) 和 [更新日志](https://learn.chatgpt.com/docs/changelog)。以本机功能列表和探针为准。
