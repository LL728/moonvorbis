# 第三方软件声明（Third-Party Notices）

本项目 `LL728/moonvorbis` 自身代码以 Apache-2.0 授权（见 [LICENSE](LICENSE)）。

构建产物 `demo/moonvorbis.wasm` 是**二进制再分发**：它静态链接了 MoonBit 标准库
`moonbitlang/core` 的部分函数，其中若干源自 fdlibm（Sun Microsystems），再经
V8 / FreeBSD 转写。这些许可要求**二进制分发时在文档中复现版权声明与许可全文**，
因此本文件即为该义务的履行载体，必须与 wasm 一同分发，不得删除。

核对方式（可复现）：对 `demo/moonvorbis.wasm` 做静态字节扫描，可检出
`e_exp.c` 的 `invln2`(0x3ff71547652b82fe)、`ln2_lo`(0x3dea39ef35793c76)
以及 P1–P5 系数（0x3fc555555555553e / 0xbf66c16c16bebd93 / 0x3f11566aaf25de2c /
0xbebbbd41c5d26bf1 / 0x3e66376972bea4d0），还有 `e_hypot.c` 的掩码
0x7fe0000000000000。这些常量是 fdlibm 实现的指纹。wasm 按 IEEE-754 小端存放
双精度常量，用下面的脚本即可逐项复核（全部为 `True` 才说明确实链接了这些实现）：

```python
import struct

D = open("demo/moonvorbis.wasm", "rb").read()
for v in (
    0x3FF71547652B82FE, 0x3DEA39EF35793C76,
    0x3FC555555555553E, 0xBF66C16C16BEBD93,
    0x3F11566AAF25DE2C, 0xBEBBBD41C5D26BF1,
    0x3E66376972BEA4D0, 0x7FE0000000000000,
):
    print(f"{v:#018x}", struct.pack("<Q", v) in D)
```

本项目通过 `@math.*` 引入这些实现的具体位置：

| 源文件 | 调用 | 说明 |
| --- | --- | --- |
| `floor0.mbt` | `@math.exp`（gain 计算）、`@math.atan`、`@math.cos` | `exp` 即上述 `e_exp.c` 指纹的来源 |
| `window.mbt` | `@math.sinf` | Vorbis 加窗 |
| `mdct.mbt` | `@math.cosf` | IMDCT |
| `codebook.mbt` | `@math.scalbnf` | core 的 `math/scalbn.mbt` 头部标注源自 FreeBSD `e_powf.c`，同为 Sun 版权 |

`atan` / `cos` / `sinf` / `cosf` 在 core 中按 Apache-2.0 提供，源文件未单独标注
第三方来源；列入上表只是为了覆盖全部 `@math` 调用点，纳入本声明不改变其许可。

---

## 1. MoonBit 标准库 moonbitlang/core

- 项目：MoonBit 核心库，<https://github.com/moonbitlang/core>
- 许可：Apache License 2.0
- 本项目用法：作为编译期依赖被静态链接进 wasm（`moon.pkg` 中 `moonbitlang/core/math`、
  `buffer`、`encoding/base64`、`encoding/utf8`）
- 其 NOTICE 文件载明下列归属，随本文件一并复现。

### 1.1 机构归属（International Digital Economy Academy）

core 的 NOTICE 首段原文：

```
This product includes software developed at
International Digital Economy Academy (https://www.idea.edu.cn/).
```

本项目 wasm 静态链接了 core 的 math / buffer / encoding，按 Apache-2.0 §4(d)
随附此归属——NOTICE 中的归属声明须整体保留，不得只挑选与某个第三方许可相关的段落。

### 1.2 fdlibm（Sun Microsystems）—— 经 V8 / FreeBSD 转写

MoonBit core 的 `math/exp.mbt`（core NOTICE 中记作 `double/exp.mbt`）、
`math/pow_nonjs.mbt`、`math/hypot.mbt` 改编自 V8，V8 又改编自 fdlibm；
`math/scalbn.mbt` 头部标注源自 FreeBSD `e_powf.c`，同样是 Sun 版权代码。
本项目 wasm 中实际链接的是 `exp`、`scalbnf`、`hypot`（另有 `atan`、`sinf`、
`cosf`、`cos` 路径），因此下列声明适用。

fdlibm 许可原文：

```
Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
Developed at SunSoft, a Sun Microsystems, Inc. business.
Permission to use, copy, modify, and distribute this
software is freely granted, provided that this notice
is preserved.
```

V8 修改声明与 BSD 三条款许可原文：

```
The original source code covered by the above license above has been
modified significantly by Google Inc.
Copyright 2016, the V8 project authors. All rights reserved.
Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above
      copyright notice, this list of conditions and the following
      disclaimer in the documentation and/or other materials provided
      with the distribution.
    * Neither the name of Google Inc. nor the names of its
      contributors may be used to endorse or promote products derived
      from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
"AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

### 1.3 其他 core 归属（本项目未链接，列出以示完整）

MoonBit core NOTICE 另载明 `random`（Go `math/rand/v2`）、`internal/strconv`
（Go 1.26.2）、`bigint`（Go `math/big`）等来源，均为 Go Authors BSD 三条款。
本项目的 wasm 与解码路径**未使用**这些模块，故不构成再分发；若后续引入，
须在本文件补充对应声明。

---

## 2. 参考实现（未并入本仓库，无再分发义务）

以下项目仅作规范读法与输出对照，源码未并入，**不产生随附义务**：

| 项目 | 链接 | 许可证 | 参考范围 |
| --- | --- | --- | --- |
| stb_vorbis | <https://github.com/nothings/stb> | public domain | 规范的确定性读法，用于定位理解偏差 |
| libvorbis | <https://github.com/xiph/vorbis> | BSD-3-Clause | `sequence_p` 歧义裁决；脚本输出对照 |

---

## 3. wasm 二进制内的声明

除本文件外，`demo/moonvorbis.wasm` 末尾附带一个名为
`third_party_notices` 的 WebAssembly 自定义段（custom section），
内容为本声明的摘要与指向本文件的指引。该段由
`tools/add_notice_section.py` 在构建后注入，可用

```bash
python tools/add_notice_section.py --verify demo/moonvorbis.wasm
```

复核。删除该段会违反 fdlibm「notice is preserved」的要求。

脚本幂等：先剥离同名旧段再追加，连续执行多次字节不变。注入前后用
`node tools/wasm_smoke.mjs` 解同一个 `demo/sample.ogg`，得到的 WAV 逐字节相同
（SHA-256 `8aee7414a248bd481e7c0d0e48a5a490ac4652a27bd08050cdfe154d5e8605ae`），
证明自定义段不影响解码行为。
