# GS1 TDS 2.3.0 对照范围与可复现案例

## 规范版本与项目终点

本项目将 **GS1 EPC Tag Data Standard (TDS) Release 2.3.0** 定为规范基线；该版本标注为 2025 年 10 月 Ratified。Tag Data Translation (TDT) **2.2.0** 作为机器可读定义/参考转换资料。版本固定，避免“遵循 GS1 标准”而没有可核对版本。

项目终点不是实现整个 TDS/TDT，而是对下列六种 **96-bit EPC binary encoding scheme**，完整实现并逐项验证它们在 TDS 2.3.0 中适用的标识字段、filter、partition、header、96 位布局、tag URI / pure-identity URI 映射及规范化输入输出：SGTIN-96、SSCC-96、SGLN-96、GRAI-96、数字型 GIAI-96、GDTI-96。验证还应覆盖所有合法 partition 选择、字段位宽/数值边界、filter 范围、96 位字节序、非法输入拒绝和 URI↔编码往返。规范条款范围锁定为 TDS 2.3.0 的 EPC 身份/Tag URI 定义（相关 §§6、10、12.3），EPC Binary Encoding 通用与 scheme-specific 规则（§§14、14.6 中六种对应子节），以及翻译组件符合性要求（§18.2.3）中与上述转换直接相关的条款。该“项目终点”是限定范围的完整符合性目标，不等同于已获得 GS1 认证，也不代表完整 TDS/TDT 支持。

TDS 2.3.0 新增的 “++” schemes、其他 EPC schemes/编码长度、TDS 中与本库 API 无关的 EPC/UII 内存组织及额外 AIDC 数据均不在本项目目标中。GS1 Digital Link、AI/条码、EPCIS、空口协议/CRC 和硬件读写器也不支持。对应范围说明见 [TDS](https://ref.gs1.org/standards/tds/2.3.0/) 与 [TDT 2.2.0](https://ref.gs1.org/standards/tdt/2.2.0/)。

## Tag 控制字段（当前源码）

按 §12.2.2 表 12-1、§12.4 与 `HexComponent`，六种 tag URI 支持按序且不重复的 `[att=xHH]`、`[umi=0]` 或 `[umi=1]`、`[xpc=xHHHH]`，控制区与 scheme 用冒号隔开。`H` 仅为 `0–9` 或 `A–F`，与可以大小写混用的独立 EPC hex 参数不同。另按 §15.2.4 接收带第二字的 `[xpc=xHHHHHHHH]`，此时首字最高位须置位。校验范围是 URI 结构，不推断硬件状态。

控制字段不属于 96 位 EPC 数据区。只保留位串或纯身份文本时无法复原；要往返完整文本，应保留 tag URI。`to_identity_uri()` 按 §12.3.3 去除控制字段和 filter，`to_identity()` 在进程内另外保留原标签。下面的 1008 条外部对照不含控制字段，这部分由另设回归测试验证。

## 六种编码的覆盖矩阵

| Scheme | 已实现的输入/输出 | 独立规范向量 | 固定 TDT 编码一致 | 固定 TDT 解码一致 |
| --- | --- | ---: | ---: | ---: |
| SGTIN-96 | tag URI、identity URI+filter、96-bit hex/bytes/bits | 168/168 | 168/168 | 168/168 |
| SSCC-96 | 同上；保留 24 位必须为 0 | 168/168 | 168/168 | 168/168 |
| SGLN-96 | 同上；partition 0 的 location reference 为空，extension 必填 | 168/168 | 168/168 | 144/168 |
| GRAI-96 | 同上；partition 0 的 asset type 为空，serial 必填 | 168/168 | 168/168 | 144/168 |
| 数字型 GIAI-96 | 同上；asset reference 使用最高 62 位整数字段 | 168/168 | 120/168 | 120/168 |
| GDTI-96 | 同上；partition 0 的 document type 为空，serial 必填 | 168/168 | 168/168 | 144/168 |

### 独立预期及边界回归

`scripts/generate_tds_vectors.py` 用 Python 大整数和手工转录的六种位布局、分区宽度计算预期值，不读取、导入或调用 MoonEPC。生成的 `tds_vectors_test.mbt` 包含 1008 条正向样本（6 种方案 × 7 个分区 × 8 个 filter × 零值、最大值、非对称值），覆盖专用和通用 URI 接口、hex、bytes、bits 及 identity 加显式 filter。GIAI 样本包含超出 JavaScript 安全整数范围的数值。另有 83 条非法二进制（含十进制容量溢出和 partition 7）及 448 条非法数字/filter URI。

每条正向样本只存 URI 和 24 个十六进制数字。测试辅助函数 `tds_expected_binary` 从左到右将每两个数字按高位在前合成一个字节，并依次用掩码 `8、4、2、1` 将每个数字独立展开为四位，不调用被测编解码器。测试直接比较全部 12 个网络序字节和 96 位二进制串，再分别解码回原 URI。若编码和解码同时交换高低半字节，往返仍能成功，但直接比较会失败。

修改生成器后依次执行 `python3 scripts/generate_tds_vectors.py`、`moon fmt` 和 `python3 scripts/generate_tds_vectors.py --check`。检查覆盖数据、辅助函数及断言；`python3 -O scripts/test_verification.py` 验证普通与优化模式都能拒绝删掉断言或颠倒位序的文件。

`review_regression_test.mbt` 用覆盖全部 16 个十六进制数字的手写样本校验辅助函数，还验证 SSCC 每一个保留位、partition 0 空字段规则、250 个不支持的 header、异常长度，以及写入/offset/stride 失败时缓冲区不变。当前共 62 个 MoonBit 测试，CI 配置为用 `1.0.0-rc3+59b6157b9` 在 wasm、wasm-gc、js 和 Linux native（GCC）运行。Windows native 未验证。这些测试不穷举所有输入，也不代表 GS1 认证。

### 固定官方参考实现及真实差异

复现参考比较（需要 Python 3.10+、Node 20+ 和 HTTPS 访问 GitHub）：

```sh
python3 scripts/compare_gs1_reference.py
```

脚本下载固定 revision 的 `demo/TDTtranslator.js` 与 `demo/TDT_JSON_artefacts.zip`，核对内置 SHA-256 后执行原样转换器；只在临时目录加载上游资料，不改写上游算法、不将其复制进本项目发行包。可用 `--source-dir` 指定包含 `tdt-TDTtranslator.js` 和 `tdt-TDT_JSON_artefacts.zip` 的离线目录，仍执行相同摘要检查；`--output` 可保存完整结果。比较的预期来自独立规范 oracle，实际库对这些预期的核验由四目标 MoonBit 测试完成。成功退出表示计数与已分类差异可复现，不表示参考实现全部比较通过。


参考为 [gs1/TDT](https://github.com/gs1/TDT/tree/a655cc35bff6bad4f60b41c4d40d324e4caaef77) 的 `a655cc35bff6bad4f60b41c4d40d324e4caaef77`，上游代码按 Apache-2.0 许可，上游 README 标注 TDS 2.2 / TDT 2.2，而本项目规范基线为 TDS 2.3.0。比较执行未修改的 `TDTtranslator.js` 与同 revision 的 JSON ZIP，显式提供 GCP 长度及 filter，不启用真实 GCP 分配查询。上述 1008 条输入为独立合成数据，不是官方发布的测试语料，也不证明任何前缀真实获分配。原样比较结果：编码 **960/1008**、解码 **888/1008** 一致，不能记作 1008/1008。

- **72 条解码差异**：SGLN/GRAI/GDTI 的 partition 0，参考输出把零位数字字段写成 `0`；MoonEPC 保持空字段。TDS 2.3.0 §14.4.3 明确 K=0 时该字段为空，产生相邻的两个点。例如 SGLN 的 `...123456789012..1`，不是 `...123456789012.0.1`。
- **48 条 GIAI 编码差异及同样 48 条解码差异**：partition 4/5/6 的最大值与非对称值超过 `2^53-1`。固定参考 JS 在一般翻译路径对字段调用 `parseInt`（解码行 2132，编码行 2422），发生 Number 精度损失；MoonEPC 与独立 Python 大整数布局一致。例：`urn:epc:tag:giai-96:0.99999999.36028797018963967` 应为 `3412faf07fffffffffffffff`，固定参考编码却为 `3412FAF07FC00000000000000`，解码末段为 `36028797018963970`。TDS §14.4.4 与 GIAI-96 partition 表允许该位宽范围，不能为匹配参考错误而截断。

这些差异依据具体输入、固定上游代码和规范判定，不修改参考算法、不将差异转换为“通过”。原有六个代表性向量仍全部一致。标准及参考实现不随本项目复制；MoonEPC 独立源码和生成的合成测试按 Apache-2.0 提供，GS1 标准和参考项目各自权利/许可不变。

## 六条可复现的代表性输入/输出

下列是仓库 `moonepc_test.mbt` 中与固定 TDT 工具核对过的项目样例（不是官方测试集），方向为 tag URI → EPC-96 网络序十六进制，再解码回相同 tag URI（hex 书写形式为高位字节在前）：

| Scheme | Tag URI | 96-bit hex |
| --- | --- | --- |
| SGTIN-96 | `urn:epc:tag:sgtin-96:3.0614141.812345.6789` | `3074257bf7194e4000001a85` |
| SSCC-96 | `urn:epc:tag:sscc-96:0.123456789012.12345` | `310072fa6468503039000000` |
| SGLN-96 | `urn:epc:tag:sgln-96:3.0614141.00123.456` | `3274257bf400f600000001c8` |
| GRAI-96 | `urn:epc:tag:grai-96:5.0614141.81234.123456` | `33b4257bf44f54800001e240` |
| 数字型 GIAI-96 | `urn:epc:tag:giai-96:6.999999.123456789` | `34dbd08fc0000000075bcd15` |
| GDTI-96 | `urn:epc:tag:gdti-96:3.0614141.12345.6789` | `2c74257bf460720000001a85` |

可在项目根目录复现一个端到端例子：

```sh
moon run --target wasm cmd/main -- sgtin-encode urn:epc:tag:sgtin-96:3.0614141.812345.6789
# 3074257bf7194e4000001a85
moon run --target wasm cmd/main -- sgtin-decode 3074257bf7194e4000001a85
# urn:epc:tag:sgtin-96:3.0614141.812345.6789
```

表中六个代表性向量用于快速复现；结合上面的独立向量、错误路径和差异分析作为范围内证据，不单独证明完整标准符合性或官方认证。

对照脚本对差异逐条核对，不按方案或位宽整类放行。空字段仅允许对应位置改写成 `0`，编码必须相同；大整数须符合该字段的 Number 舍入和参考编码的末尾补位，不能改动其他字段。可离线运行 `node scripts/test_reference.cjs` 和 `python3 -O scripts/test_verification.py` 验证负对照。

## 来源与分发

- **本项目**：MoonBit 库、CLI、配套脚本和自生成测试按 [Apache-2.0](../LICENSE) 发布。再分发时附许可证，保留适用的版权、专利、商标和署名声明，对修改过的文件作显著说明；有相关 NOTICE 时按许可保留适用内容。此许可不替第三方资料授权。
- **规范与样本**：[TDS 2.3.0](https://ref.gs1.org/standards/tds/2.3.0/) 和 [TDT 2.2.0](https://ref.gs1.org/standards/tdt/2.2.0/) 为 GS1 AISBL 的规范资料。分区数值按 TDS §§14.3、14.4 的字段表手工录入，[向量生成器](../scripts/generate_tds_vectors.py) 列出表号并用大整数计算预期值。包内没有标准原文。文档版权和实施标准可能涉及的其他权利应按 GS1 的条款、免责声明及 IP Policy 分别核实。
- **可选对照工具**：[gs1/TDT 固定版本](https://github.com/gs1/TDT/tree/a655cc35bff6bad4f60b41c4d40d324e4caaef77) 的转换器代码采用 Apache-2.0。[比较脚本](../scripts/compare_gs1_reference.py) 校验外部 JS 与 JSON ZIP 的摘要，在临时目录运行对照；它们不是库的运行时依赖，也不随源码包分发。不能由工具许可推定标准数据的再分发授权。
- **构建依赖**：工具链提供 `moonbitlang/core`（`1.0.0-rc3+59b6157b9`），包括 CLI 引用的 `core/env` 和 native 诊断使用的 `core/encoding/utf8`。`cmd/main/stderr.c` 是本项目编写的标准错误流适配，按项目许可分发，未复制第三方 C 代码。标准库采用 Apache-2.0 并附第三方 NOTICE。此处发布源码，不内置标准库；另行分发可执行文件时应检查实际包含的组件并附相应许可和适用声明。
