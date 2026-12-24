# odx — 纯 Racket 的 ODX 诊断数据库读取

[English](README.md) · **中文**

`odx` 是家族 ODX 包：诊断数据库格式层（ISO 22901 ODX 2.x），家族的
ECU 工具——工作台与刷写器——共用，两座读同一份整车诊断描述。

当前交付：

- **`odx`（单入口）**——`read-odx` / `read-odx-bytes` 读取诚实子集：
  `DIAG-LAYER-CONTAINER` 的 `BASE-VARIANTS` / `ECU-VARIANTS`，各层的
  `DIAG-COMMS` / `DIAG-SERVICE`（短名、请求/响应引用、语义），以及
  `REQUESTS` / `RESPONSES` 定义与 `PARAMS`（语义、字节位置、位长；
  `CODED-CONST` 给出固定值，`VALUE`/`RESERVED` 保持动态）。
- **编码面**——`odx-service-request` 铺出服务的静态请求字节（编码常
  量按字节跨度大端铺放；动态参数以 `0x00` 占位并报告字节位置，控制
  台据此高亮待填项）；`odx-layer-services*` 列层内服务供 UI 与 agent。
- **未读记账**——文件里其余内容（COMPARAM-SPEC、数据字典、状态机、
  功能组）在 db 上计数并带首样本：永不静默丢弃。

中立面纪律（家族规矩）：

- 错误在包边界抛 `exn:fail:contract?` 参数错误；产品在自家边界包裹
  为稳定键。
- 这里没有产品、UI 或传输概念——只有格式。

## 安装

```sh
raco pkg install git+https://github.com/turlamai-labs/odx.git
```

## 许可

AGPL-3.0（见 [LICENSE](LICENSE)）。
