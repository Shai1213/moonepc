# MoonEPC

中文文档：[README.zh-CN.md](README.zh-CN.md)。
设计说明：[docs/design.md](docs/design.md)；版本记录：[CHANGELOG.md](CHANGELOG.md)。

MoonEPC 提供 GS1 EPC 标识与 RFID tag-memory 编解码库和命令行工具。核心库用纯 MoonBit 实现，CLI 使用各运行时的参数、退出和标准错误流接口。它把严格校验的 EPC tag URI、pure-identity URI 与 SGTIN-96、SSCC-96、SGLN-96、GRAI-96、GIAI-96、GDTI-96 的 96 位十六进制表示互相转换，适用于读写器适配层、供应链标识服务和协议测试工具。

当前范围限于 SGTIN-96、SSCC-96、SGLN-96、GRAI-96、数字型 GIAI-96 与 GDTI-96。项目不实现通用 GS1 Application Identifier/条码解析、GS1 Digital Link、EPCIS 事件、RFID 空口帧、CRC、硬件读写器驱动，也不声称覆盖完整 GS1 Tag Data Standard / Tag Data Translation。

## 环境与安装

- MoonBit 编译器固定为 `1.0.0-rc3+59b6157b9`（CLI `0.1.20261218`），与 CI 一致。
- 已验证目标：`wasm`、`wasm-gc`、`js`、Linux `native`；JS 使用 Node.js，Linux native 使用 GCC。Windows native 需要 MSVC，本轮未验证。
- 包坐标：[`Shai1213/moonepc@0.1.5`](https://mooncakes.io/docs/Shai1213/moonepc@0.1.5/)。
- 通用入口：`parse_epc96_tag_uri` 按 tag URI 前缀识别编码；`parse_epc96_identity_uri` 解析身份 URI 并要求调用方提供 tag filter；`decode_epc96` 按 EPC header 识别 hex 输入。

在消费者项目的 `moon.mod` 中加入精确版本依赖：

```moonbit
import {
  "Shai1213/moonepc@0.1.5",
}
```

在调用包的 `moon.pkg` 中加入导入：

```moonbit
import {
  "Shai1213/moonepc",
}
```

然后在消费者项目运行 `moon update` 和 `moon check --target wasm --deny-warn`。下方 CLI 命令在本项目源码根目录运行；API 示例放入消费者的 `fn main` 或测试块后运行。

在包中导入 `Shai1213/moonepc`，使用各 scheme 对应的 `parse_*_tag_uri` 构造校验过的值，再调用 `encode_hex`；`decode_sgtin96`、`decode_sscc96`、`decode_sgln96`、`decode_grai96`、`decode_giai96` 与 `decode_gdti96` 负责反向解码。所有可预期输入错误通过 `Result[..., EpcError]` 返回。

## 快速开始

```sh
moon run --target wasm cmd/main -- sgtin-encode urn:epc:tag:sgtin-96:3.0614141.812345.6789
# 3074257bf7194e4000001a85

moon run --target wasm cmd/main -- sgtin-decode 3074257bf7194e4000001a85
# urn:epc:tag:sgtin-96:3.0614141.812345.6789

moon run --target wasm cmd/main -- sscc-encode urn:epc:tag:sscc-96:0.123456789012.12345

moon run --target wasm cmd/main -- sgln-encode urn:epc:tag:sgln-96:3.0614141.00123.456
moon run --target wasm cmd/main -- grai-encode urn:epc:tag:grai-96:5.0614141.81234.123456
# 33b4257bf44f54800001e240

moon run --target wasm cmd/main -- giai-encode urn:epc:tag:giai-96:6.999999.123456789
# 34dbd08fc0000000075bcd15

moon run --target wasm cmd/main -- gdti-encode urn:epc:tag:gdti-96:3.0614141.12345.6789
# 2c74257bf460720000001a85
```

命令为 `sgtin-encode/decode`、`sscc-encode/decode`、`sgln-encode/decode`、`grai-encode/decode`、`giai-encode/decode`、`gdti-encode/decode`。URI 必须使用 tag URI 形式；解码器要求恰好 96 位（24 个 hex 字符），接受大小写十六进制输入。

不知道具体 scheme 时可使用统一 CLI 分派：

```sh
moon run --target wasm cmd/main -- encode urn:epc:tag:gdti-96:3.0614141.12345.6789
# 2c74257bf460720000001a85

moon run --target wasm cmd/main -- decode 2c74257bf460720000001a85
# urn:epc:tag:gdti-96:3.0614141.12345.6789

moon run --target wasm cmd/main -- identity-encode 3 urn:epc:id:gdti:0614141.12345.6789
# 2c74257bf460720000001a85

moon run --target wasm cmd/main -- bits-encode urn:epc:tag:sgtin-96:3.0614141.812345.6789
# 001100000111010000100101011110111111011100011001010011100100000000000000000000000001101010000101
```

`bits-encode` 输出恰好 96 个按网络位序排列的 `0`/`1` 字符；`bits-decode` 接受该表示并根据 header 分派。字节接口为 12 字节网络序，不包含读写器协议头或 CRC。

## API 示例

CLI 使用 `--help` 或 `-h` 查看命令列表，使用 `--version` 或 `-V` 查看当前包版本。

```mbt
let epc = @moonepc.parse_sgtin_tag_uri(
  "urn:epc:tag:sgtin-96:3.0614141.812345.6789",
).unwrap()
let encoded = epc.encode_hex().unwrap()
let decoded = @moonepc.decode_sgtin96(encoded).unwrap()
assert_eq(decoded.to_tag_uri(), epc.to_tag_uri())
```

pure-identity URI 不含物理标签 filter。`parse_epc96_identity_uri` 与各 scheme 的 `parse_*_identity_uri` 都要求调用者显式提供 filter，避免把身份标识和标签用途混为一谈。SSCC 提供相同的 identity/tag 转换 API。

对位级适配可用 `encode_bit_string` 和 `decode_epc96_bit_string` 在 96 字符二进制表示与 EPC 值之间转换。固定长度读写器记录可用 `encode_epc96_records` 与 `decode_epc96_records` 指定记录步长和 EPC 在记录内的偏移；编码时周边字节使用指定填充值，解码时每条记录独立返回结果。批量 URI 解析 API 保留输入顺序，identity 批量解析要求 URI 与 filter 数组长度相同。

### 0.1.5 的输入与输出约定

hex 和 bytes 长度错误以位数报告；位数超过 Int32 上限时返回 `InvalidField("bit_length_overflow")`，不会回绕为负数。

六种 tag URI 在 `urn:epc:tag:` 后可带按 `att`、`umi`、`xpc` 排列的控制字段。例如：

```sh
moon run --target wasm cmd/main -- encode 'urn:epc:tag:[att=x01][umi=1][xpc=x0004]:sgtin-96:3.0614141.812345.6789'
# 3074257bf7194e4000001a85
```

`to_tag_uri()` 和内存中的 `to_identity().to_epc96()` 保留控制字段。纯身份 URI 不含控制字段或 filter；96 位 EPC 载荷包含 filter，但不包含控制字段。仅用 hex、bits 或 bytes 解码不能恢复这些字段，需要保留完整 tag URI。这里不执行读写器的控制字写入。

CLI 成功时将结果写到 stdout；失败时以状态码 1 退出，诊断和随附用法只写 stderr。`--help` 和 `--version` 正常写 stdout。`InvalidField("company_prefix_length")` 表示公司前缀不是 6–12 位；`InvalidPartition(7)` 专指二进制分区异常。

记录解码要求 `0 <= start <= buffer.length()`、`count >= 0`、`stride >= 12` 且 `0 <= record_offset <= stride - 12`。条件不满足时整体返回错误；满足时，缺失或截断的 EPC 按行报告逻辑偏移，超过 Int32 范围则报告 `record_offset_overflow`。调用方须限制输入长度、记录数和总分配字节数。

## 开发与验证

```sh
moon info
moon fmt
python3 scripts/generate_tds_vectors.py --check
python3 -O scripts/test_verification.py
node scripts/test_reference.cjs
moon build --target all --deny-warn
moon check --target all --deny-warn
moon test --target wasm --deny-warn
moon test --target wasm-gc --deny-warn
moon test --target js --deny-warn
moon test --target native --deny-warn
moon run --target wasm cmd/main -- sgtin-decode 3074257bf7194e4000001a85
```

GitHub Actions 固定上述工具链，在 push、pull request 和手动触发时检查格式、接口和独立向量完整性，严格构建/检查全目标，运行四目标测试及 CLI 正反向/参数错误回归。本地 native 验证平台为 Linux/GCC；不能据此宣称 Windows native 已通过。

## 验证与限制

当前源码的 61 个测试用例在 `wasm`、`wasm-gc`、`js`、Linux `native` 各通过 61/61。独立 Python 大整数 oracle 不调用 MoonEPC：按规范字段表生成 1008 条固定正向向量（6 schemes × 7 partitions × 8 filters × 零值/上界/非对称值），同时验证 typed/generic URI、hex、bytes、bits 和 identity+filter；另含 83 条非法二进制和 448 条非法数字/filter URI。回归还覆盖 SSCC 全部 24 个保留位、250 个不支持 header、缓冲区原子失败及 offset/stride 边界。这些是合成固定样本，不是官方测试集，也非输入空间穷举。

当前不支持 SGTIN-198、GRAI-170、字母数字型 GIAI、CPI、GID 等其他 scheme，以及 EPC URI 通用解析。遇到未知 header、错误长度、非法字符或字段越界时返回错误，而不是猜测或修复输入。

## 标准、来源与许可

规范基线固定为 GS1 EPC Tag Data Standard (TDS) Release 2.3.0，TDT 2.2.0 作为机器可读参考；项目只针对 SGTIN-96、SSCC-96、SGLN-96、GRAI-96、数字型 GIAI-96、GDTI-96 定义范围内的符合性目标，不声称支持完整 TDS/TDT 或已取得 GS1 认证。TDS 2.3.0 新增的 “++” schemes 不在当前范围。固定 GS1 TDT 参考实现与 1008 条合成样本比较：编码 960/1008、解码 888/1008 原样一致；其余差异分别涉及 partition 0 空字段及大整数精度，未伪装为全部一致。明确目标、差异依据、测试覆盖和六个代表性 I/O 见 [TDS 2.3.0 conformance scope](docs/gs1-tds-2.3-conformance.md)。本项目为独立 MoonBit 实现，不复制上游实现代码或生成数据。官方标准：[TDS 2.3.0](https://ref.gs1.org/standards/tds/2.3.0/)；[TDT 2.2.0](https://ref.gs1.org/standards/tdt/2.2.0/)。

代码按 Apache-2.0 许可发布，详见 [LICENSE](LICENSE)。本项目使用 AI 辅助编写与审阅代码、测试及文档；协议行为仍须以标准来源和可复现测试验证。

[来源与分发说明](docs/gs1-tds-2.3-conformance.md#来源与分发)区分项目自有代码和测试、GS1 标准、外部参考工具与标准库。公开源码包不包含 GS1 文档、TDT 工具或其 JSON 数据，也不内置标准库源码。
