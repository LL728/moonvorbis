# 第三方软件声明（Third-Party Notices）

本项目 `LL728/moonvorbis` 自身代码以 Apache-2.0 授权（见 [LICENSE](LICENSE)）。

本节先给出随附义务的三个载体，三处都包含 `moonbitlang/core` NOTICE 的**完整原文**
（不再只摘录个别段落），任何一处随分发物交付即可读到全部归属声明：

- 仓库根目录 [`NOTICE`](NOTICE)：上游 NOTICE 原文原样复现，固定来源 commit
  `a17e86dcb672278329f5aac2f86e8605448de1de`。首段即
  `International Digital Economy Academy (https://www.idea.edu.cn/)` 机构归属，
  其后依次为 fdlibm / V8、Go、musl / Arm / Rich Felker、FreeBSD、Orson Peters 等
  全部段落；
- `demo/NOTICE` 与 `demo/THIRD_PARTY_NOTICES.md`：与演示页、`demo/moonvorbis.wasm`
  同目录随附的副本，CI 用 `cmp` 保证与根目录文件逐字节一致；
- `demo/moonvorbis.wasm` 末尾的 `third_party_notices` 自定义段：**内嵌 NOTICE
  全文**（含 IDEA 归属），单个 `.wasm` 被单独分发时也自带全部归属声明，不依赖外部
  链接。

构建产物 `demo/moonvorbis.wasm` 是**二进制再分发**：它静态链接了 MoonBit 标准库
`moonbitlang/core` 的部分函数，其中若干源自 fdlibm（Sun Microsystems），再经
V8 / musl / FreeBSD 转写。这些许可要求**二进制分发时在文档中复现版权声明与许可全文**，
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
- 其 NOTICE 文件载明下列归属；节选见 1.1–1.3，**完整原文见 §4 与根目录 `NOTICE`**。

### 1.1 机构归属（International Digital Economy Academy）

core 的 NOTICE 首段原文：

```
This product includes software developed at
International Digital Economy Academy (https://www.idea.edu.cn/).
```

本项目 wasm 静态链接了 core 的 math / buffer / encoding，按 Apache-2.0 §4(d)
随附此归属——NOTICE 中的归属声明须整体保留，不得只挑选与某个第三方许可相关的段落。

### 1.2 fdlibm（Sun Microsystems）—— 经 V8 / FreeBSD 转写

上游 NOTICE（commit `a17e86d`）载明：`double/exp.mbt`、`double/pow_nonjs.mbt`
改编自 V8（V8 又改编自 fdlibm）；`math/hypot.mbt` 改编自 fdlibm `e_hypot.c`，
其缩放部分改编自 musl `hypot.c`（Copyright (c) 2005-2020 Rich Felker, et al.，
MIT）；`double/scalbn.mbt` 等源自 musl / FreeBSD，同含 Sun Microsystems 版权。
本项目 wasm 中实际链接的是 `exp`、`scalbnf`、`hypot`（另有 `atan`、`sinf`、
`cosf`、`cos` 路径），因此下列声明适用；musl / Arm / Rich Felker 的 MIT 全文、
FreeBSD BSD 全文等完整条文见 §4 原样复现。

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

MoonBit core NOTICE 另载明 Go（`random`、`internal/strconv`、`bigint`、
`hash/*`、`encoding/*`、`mime`、`math/complex` 等）、Orson Peters 的 Shift-DFA
（Zlib）等来源。本项目 wasm 与解码路径**未使用**这些模块，故不构成再分发；
但为满足 Apache-2.0 §4(d)「NOTICE 归属声明不得裁剪」的要求，§4 仍将其原文
一并复现。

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

---

## 4. moonbitlang/core NOTICE 原文（完整复现）

固定来源：<https://github.com/moonbitlang/core/blob/a17e86dcb672278329f5aac2f86e8605448de1de/NOTICE>
（raw：<https://raw.githubusercontent.com/moonbitlang/core/a17e86dcb672278329f5aac2f86e8605448de1de/NOTICE>）。
以下为该文件全文，逐字照录；仓库根目录 `NOTICE` 与 `demo/NOTICE` 与此处内容一致，
`demo/moonvorbis.wasm` 的 `third_party_notices` 自定义段同样内嵌该全文。

```text
This product includes software developed at
International Digital Economy Academy (https://www.idea.edu.cn/).

File double/exp.mbt, double/pow_nonjs.mbt is adapted from v8 (https://v8.dev), which is adapted from fdlibm (http://www.netlib.org/fdlibm).

File `math/hypot.mbt` is adapted from fdlibm `e_hypot.c`.

License from fdlibm:
Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
Developed at SunSoft, a Sun Microsystems, Inc. business.
Permission to use, copy, modify, and distribute this
software is freely granted, provided that this notice
is preserved.

License from v8:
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

Files `random/random.mbt`, `random/pcg.mbt`, and `random/pcg_test.mbt` are
adapted from Golang's [`math/rand/v2`](https://pkg.go.dev/math/rand/v2) package
(including `src/math/rand/v2/pcg.go` and `src/math/rand/v2/pcg_test.go`,
Copyright 2023 The Go Authors. All rights reserved.).

Files `internal/strconv/strconv_eisel_lemire.mbt` and
`internal/strconv/strconv_eisel_lemire_table.mbt` are adapted from Go 1.26.2's
`internal/strconv/atofeisel.go` and generated `internal/strconv/pow10tab.go`.

Files `bigint/arith_wide.mbt` and `bigint/bigint_wide.mbt` are adapted from
Go's `math/big` package, specifically `src/math/big/arith.go`,
`src/math/big/nat.go`, `src/math/big/natmul.go`, and
`src/math/big/natdiv.go`.

Files `hash/crc64/crc64.mbt` and `hash/crc64/crc64_test.mbt` are adapted from
Go's `hash/crc64` package (`src/hash/crc64/crc64.go` and
`src/hash/crc64/crc64_test.go`).

Files `hash/fnv/fnv.mbt` and `hash/fnv/fnv_test.mbt` are adapted from
Go's `hash/fnv` package (`src/hash/fnv/fnv.go` and
`src/hash/fnv/fnv_test.go`, Copyright 2011 The Go Authors).

Files `hash/maphash/maphash.mbt`, `hash/maphash/maphash_test.mbt`, and
`hash/maphash/maphash_wbtest.mbt` are adapted from Go's `hash/maphash` and
`runtime` packages (`src/hash/maphash/maphash.go`,
`src/hash/maphash/maphash_test.go`, Copyright 2019 The Go Authors;
`src/hash/maphash/maphash_purego.go`, Copyright 2023 The Go Authors;
`src/runtime/hash64.go`, Copyright 2014 The Go Authors).

File `encoding/csv/csv_test.mbt` includes test vectors adapted from Go's
`encoding/csv` package (`src/encoding/csv/reader_test.go` and
`src/encoding/csv/writer_test.go`, Copyright 2011 The Go Authors).

Files `encoding/html/entity_table_gen.mbt`, `encoding/html/html.mbt`,
`encoding/html/html_test.mbt`, and `encoding/html/html_bench_test.mbt` are
adapted from Go's `html` package (`src/html/entity.go`, `src/html/escape.go`,
Copyright 2010 The Go Authors; `src/html/escape_test.go`, Copyright 2013 The Go
Authors).

Files `mime/mime_test.mbt` and `mime/mime_wbtest.mbt` include test vectors
adapted from Go's `mime` package (`src/mime/mediatype_test.go`, Copyright
2010 The Go Authors), and the `mime` package follows the semantics of Go's
`mime` package (`src/mime/mediatype.go` and `src/mime/grammar.go`, Copyright
2010 The Go Authors; `src/mime/encodedword.go`, Copyright 2015 The Go
Authors).

Files `encoding/pem/pem.mbt`, `encoding/pem/pem_test.mbt`, and
`encoding/pem/pem_wbtest.mbt` are adapted from Go's `encoding/pem` package
(`src/encoding/pem/pem.go` and `src/encoding/pem/pem_test.go`, Copyright 2009
The Go Authors).

Files `math/complex/complex.mbt`, `math/complex/elem.mbt`,
`math/complex/trig.mbt`, `math/complex/invtrig.mbt`, and
`math/complex/complex_test.mbt` include algorithms and test vectors adapted from
Go's `math/cmplx` and `runtime` packages (`src/math/cmplx/*.go` and
`src/runtime/complex.go`, Copyright 2010 The Go Authors; with complex
elementary function formulas originally from the Cephes Math Library Release
2.8, Copyright 1984, 1987, 1989, 1992, 2000 by Stephen L. Moshier, freely
redistributable without warranty).

License from Golang:
Copyright 2009 The Go Authors.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are
met:

   * Redistributions of source code must retain the above copyright
notice, this list of conditions and the following disclaimer.
   * Redistributions in binary form must reproduce the above
copyright notice, this list of conditions and the following disclaimer
in the documentation and/or other materials provided with the
distribution.
   * Neither the name of Google LLC nor the names of its
contributors may be used to endorse or promote products derived from
this software without specific prior written permission.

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

File `float/exp.mbt`, `float/log.mbt`, `double/mod_nonjs.mbt` and `double/scalbn.mbt` is adapted from
[musl](https://www.musl-libc.org/). Specifically:

- `float/log.mbt` is adapted from `src/math/logf.c`, `src/math/logf_data.h`,
  and `src/math/logf_data.c`.
- `float/exp.mbt` is adapted from `src/math/expf.c`, `src/math/exp2f_data.h`,
  and `src/math/exp2f_data.c`.
- `double/mod_nonjs.mbt` is adapted from `src/math/fmod.c`.
- `double/scalbn.mbt` is adapted from `src/math/scalbn.c`.
- `math/hyperbolic.mbt` is adapted from `src/math/sinh.c`, `src/math/cosh.c`,
`src/math/tanh.c`, `src/math/asinh.c`, `src/math/acosh.c`, and `src/math/atanh.c`.
- The scaling in `math/hypot.mbt` is adapted from `src/math/hypot.c`.

`float/log.mbt` and `float/exp.mbt` files are Copyright (c) 2017-2018 Arm Limited and licensed under the MIT
license.

`math/hypot.mbt` includes code Copyright (c) 2005-2020 Rich Felker, et al.,
licensed under the MIT license.

Here is a copy of MIT license:

Copyright (c) 2017-2018 Arm Limited.
Copyright (c) 2005-2020 Rich Felker, et al.

Permission is hereby granted, free of charge, to any person obtaining a copy of
this software and associated documentation files (the “Software”), to deal in
the Software without restriction, including without limitation the rights to
use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
the Software, and to permit persons to whom the Software is furnished to do so,
subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED “AS IS”, WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

`double/mod_nonjs.mbt`, `double/scalbn.mbt`, `math/algebraic.mbt`,
`math/log.mbt` and `math/pow.mbt` are licensed under the following license:

Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.

Developed at SunPro, a Sun Microsystems, Inc. business.
Permission to use, copy, modify, and distribute this
software is freely granted, provided that this notice
is preserved.

Copyright (c) 1992-2026 The FreeBSD Project.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:
1. Redistributions of source code must retain the above copyright
   notice, this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright
   notice, this list of conditions and the following disclaimer in the
   documentation and/or other materials provided with the distribution.

THIS SOFTWARE IS PROVIDED BY THE AUTHOR AND CONTRIBUTORS ``AS IS'' AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
ARE DISCLAIMED.  IN NO EVENT SHALL THE AUTHOR OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS
OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
SUCH DAMAGE.

The Shift-DFA in `async/websocket/utf8_dfa.mbt` is adapted from Orson Peters's
“A Better UTF-8 Automaton” (https://orlp.net/blog/utf8-dfa/). The MoonBit
adaptation integrates the DFA with the WebSocket streaming validator.

Zlib license (https://orlp.net/):
Copyright (c) 2024 Orson Peters

This software is provided 'as-is', without any express or implied warranty. In
no event will the authors be held liable for any damages arising from the use of
this software.

Permission is granted to anyone to use this software for any purpose, including
commercial applications, and to alter it and redistribute it freely, subject to
the following restrictions:

 1. The origin of this software must not be misrepresented; you must not claim
    that you wrote the original software. If you use this software in a product,
    an acknowledgment in the product documentation would be appreciated but is
    not required.

 2. Altered source versions must be plainly marked as such, and must not be
    misrepresented as being the original software.

 3. This notice may not be removed or altered from any source distribution.
```
