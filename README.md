# MoonPine

MoonPine 是面向 Pinecone 向量数据库 API `2026-10` 的 MoonBit 原生 SDK 基础工程，包含离线语义仿真器、请求/响应编解码、错误分类与差分一致性测试骨架。目标是让 MoonBit 服务端、边缘与 Wasm 应用可以用同一套类型安全接口开发和验证向量检索逻辑。

> 当前版本为 `0.1.0` 开发者预览版。已经实现数据面核心语义和离线测试，不包含生产可用的 HTTP 传输层；未实现的操作会明确返回 `Unsupported`，不会发送形状错误的请求。

## 为什么做 MoonPine

- **填补生态空白**：MoonBit 已有 `moonrag` 等检索/RAG 方向探索，但缺少以 Pinecone `2026-10` API 为契约的原生客户端与离线验证工具。
- **发挥 MoonBit 优势**：代数数据类型表达指标、错误与查询结果；跨后端一致的数值实现；Wasm 友好的纯核心逻辑；严格维度检查把错误前移到请求边界。
- **可复现的语义基线**：先以内存仿真器固化 upsert、query、fetch、delete、namespace 隔离和确定性排序，再用同一批契约测试约束未来的真实 HTTP 适配器。
- **面向真实迁移**：API 版本显式钉死，响应解码容忍新增字段，敏感请求头默认脱敏，便于服务端升级而不静默破坏客户端。

## 当前能力

| 模块 | 已实现内容 |
| --- | --- |
| `metric.mbt` | `cosine`、`euclidean`、`dotproduct` 解析与评分；零向量保护；跨平台牛顿迭代开方 |
| `types.mbt` | `Vector`、`Match`、`QueryResult` 与默认 namespace 规范化 |
| `error.mbt` | 传输、HTTP、解码、维度、未找到、未支持操作六类错误 |
| `config.mbt` | `Api-Key` 与 `X-Pinecone-API-Version: 2026-10` 请求头构造及脱敏 |
| `simulator.mbt` | 按 id 覆盖写、先校验整批维度、metric 排序、top-k、fetch、幂等 delete、排序后的 id/namespace 枚举 |
| `wire.mbt` | upsert/query JSON 编码、query/upsert 响应解码、404 分类与操作白名单 |
| `cmd/main` | 不联网即可运行的 upsert + query 示例 |
| 测试 | 16 个白盒测试，覆盖核心语义、编码、错误路径和密钥脱敏 |

## 快速开始

需要 MoonBit 工具链 `0.1.20261218` 或兼容的新版本。

```powershell
moon check
moon test
moon run cmd/main
```

示例输出：

```text
upserted=3
namespace=docs
architecture 0.9986178293325098
vector-search 0.9938837346736189
```

最小 API 用法：

```moonbit
let index = Index::new("docs-demo", 2, Cosine)
let _ = index.upsert(Some("docs"), [
  Vector::new("architecture", [0.95, 0.05]),
  Vector::new("gardening", [0.05, 0.95]),
])
let result = index.query(Some("docs"), [1.0, 0.0], 2)
```

## 设计约束

- **先校验再写入**：一个批次中只要有向量维度不匹配，整个 upsert 在写入前失败。
- **确定性**：分数降序、同分按 id 升序；`list_ids` 与 `space_names` 均排序，避免哈希遍历顺序泄漏到结果。
- **默认 namespace 显式化**：省略、空字符串都规范化为 `__default__`，请求体始终携带 namespace。
- **版本固定**：当前仅面向 `2026-10`；升级必须同步更新契约测试，不静默漂移。
- **失败要可解释**：解码缺字段、错误 JSON、404 和未实现操作分别映射到稳定的 `ApiError`。
- **密钥不落日志**：`redacted_headers()` 将 `Api-Key` 替换为 `***`。

## 仓库结构

```text
.
├── cmd/main/              # 可运行示例
├── config.mbt             # 端点、版本和请求头
├── error.mbt              # 统一错误边界
├── metric.mbt             # 指标解析、距离与评分
├── simulator.mbt          # 离线语义仿真器
├── types.mbt              # 公共数据类型
├── wire.mbt               # JSON 编解码与响应分类
├── moonpine_wbtest.mbt    # 契约与回归测试
├── LICENSE                # Apache-2.0
└── README.md
```

## 路线图

1. 增加可注入的 HTTP transport 抽象，以及 native / Wasm 适配器。
2. 按官方 OpenAPI 补齐控制面与数据面剩余操作，并用差分测试对照真实服务。
3. 增加流式 bulk import、分页、重试退避与可观测性。
4. 发布 Mooncakes 包、API 文档站点和更多端到端示例。
5. 建立语义化版本策略与跨版本兼容测试矩阵。

## 许可证与合规

- 本项目以 [Apache License 2.0](LICENSE) 开源。
- API 形状参考 Pinecone 公开的 `2026-10` OpenAPI 描述；本项目不复制上游实现文件，所有代码为独立实现。
- Pinecone 是其权利人的商标。本项目是社区客户端，不代表 Pinecone 官方，也不暗示其背书。
- 贡献必须可追溯：每次提交只包含一个清晰变更，测试与文档随行为同步更新；禁止空提交或为数量拆分无意义提交。
