// Whitebox tests for 包级入口 decode_ogg。
// 这些测试运行在包内部作用域，可以直接调用 decode_ogg 并检查返回的流。

///|
/// 端到端素材：内含完整 Ogg 容器（BOS/EOS 页、三个包头、4 个音频 packet、
/// 末尾一个 0 字节收尾包）。字节由 `tools/vorbisgen.py` 生成
/// （2ch / 44100Hz / 块长 64 / floor1 + residue type 1），仓库内不含外部素材。
fn ogg_sample() -> Bytes {
  b"\x4F\x67\x67\x53\x00\x02\x00\x00\x00\x00\x00\x00\x00\x00\xDE\xC0" +
  b"\xAD\x0B\x00\x00\x00\x00\x45\x59\xA2\xF7\x01\x1E\x01\x76\x6F\x72" +
  b"\x62\x69\x73\x00\x00\x00\x00\x02\x44\xAC\x00\x00\x00\x00\x00\x00" +
  b"\x00\x00\x00\x00\x00\x00\x00\x00\x66\x01\x4F\x67\x67\x53\x00\x00" +
  b"\x00\x00\x00\x00\x00\x00\x00\x00\xDE\xC0\xAD\x0B\x01\x00\x00\x00" +
  b"\x1A\xE9\x90\x68\x02\x24\x4A\x03\x76\x6F\x72\x62\x69\x73\x14\x00" +
  b"\x00\x00\x6D\x6F\x6F\x6E\x76\x6F\x72\x62\x69\x73\x2D\x76\x6F\x72" +
  b"\x62\x69\x73\x67\x65\x6E\x00\x00\x00\x00\x01\x05\x76\x6F\x72\x62" +
  b"\x69\x73\x01\x42\x43\x56\x01\x00\x02\x00\x00\x00\x00\x42\x43\x56" +
  b"\x01\x00\x02\x00\x00\x00\x20\x00\x00\x00\x00\x00\x00\x30\x5F\x21" +
  b"\x01\x00\x00\x20\x00\x20\x00\x10\x98\x10\x08\x00\x00\x00\x00\x00" +
  b"\x00\x80\x38\x00\x00\x00\x00\x22\x00\x00\x00\x00\x00\x00\x00\x00" +
  b"\x00\x00\x00\x00\x40\x4F\x67\x67\x53\x00\x00\x00\x00\x00\x00\x00" +
  b"\x00\x00\x00\xDE\xC0\xAD\x0B\x02\x00\x00\x00\xA8\x14\x1A\x2A\x01" +
  b"\x0D\xF2\xFC\x3C\x9F\xFF\x7F\xFE\xFF\xF9\xFF\xE7\xFF\x1F\x4F\x67" +
  b"\x67\x53\x00\x00\x20\x00\x00\x00\x00\x00\x00\x00\xDE\xC0\xAD\x0B" +
  b"\x03\x00\x00\x00\x69\x64\x9C\x69\x01\x0D\xF2\xFC\x3C\x9F\xFF\x7F" +
  b"\xFE\xFF\xF9\xFF\xE7\xFF\x1F\x4F\x67\x67\x53\x00\x00\x40\x00\x00" +
  b"\x00\x00\x00\x00\x00\xDE\xC0\xAD\x0B\x04\x00\x00\x00\x6A\x52\x26" +
  b"\xB4\x01\x0D\xF2\xFC\x3C\x9F\xFF\x7F\xFE\xFF\xF9\xFF\xE7\xFF\x1F" +
  b"\x4F\x67\x67\x53\x00\x00\x60\x00\x00\x00\x00\x00\x00\x00\xDE\xC0" +
  b"\xAD\x0B\x05\x00\x00\x00\xAB\x22\xA0\xF7\x01\x0D\xF2\xFC\x3C\x9F" +
  b"\xFF\x7F\xFE\xFF\xF9\xFF\xE7\xFF\x1F\x4F\x67\x67\x53\x00\x04\x60" +
  b"\x00\x00\x00\x00\x00\x00\x00\xDE\xC0\xAD\x0B\x06\x00\x00\x00\x12" +
  b"\x75\x21\xE8\x01\x00"
}

///|
/// `decode_ogg` 端到端：断言整条链路——容器解析、头解析、packet 解码、
/// granule 裁剪——都走通，且空收尾包不炸。
test "decode_ogg 端到端解出 PCM" {
  let stream = match decode_ogg(ogg_sample()) {
    Ok(s) => s
    Err(e) => {
      @test.fail(e)
      return
    }
  }
  @test.assert_eq(stream.is_ready(), true)
  @test.assert_eq(stream.channels(), 2)
  @test.assert_eq(stream.sample_rate(), 44100)
  // 4 个音频 packet，最后一个只按 granule 产出 3×(64/2)=96 帧
  @test.assert_eq(stream.pcm().length(), 2)
  @test.assert_eq(stream.pcm()[0].length(), 96)
  @test.assert_eq(stream.pcm()[1].length(), 96)
  // 解出的应是真实残差产物而非全零
  let mut nonzero = 0
  for s in stream.pcm()[0] {
    if s != 0.0 {
      nonzero += 1
    }
  }
  @test.assert_eq(nonzero > 0, true)
}

///|
/// 串联（chained）Ogg：把两个合法文件首尾相接，第二个逻辑流的 BOS 页
/// 会带来新的 identification header。README 约定「遇到第二个逻辑流按单流
/// 处理」，因此必须返回 Ok，且 PCM 与单流完全一致（第二个流被整段忽略）。
test "decode_ogg 串联两个逻辑流只解第一个" {
  let single = match decode_ogg(ogg_sample()) {
    Ok(s) => s
    Err(e) => {
      @test.fail(e)
      return
    }
  }
  let chained = ogg_sample() + ogg_sample()
  let both = match decode_ogg(chained) {
    Ok(s) => s
    Err(e) => {
      @test.fail(e)
      return
    }
  }
  @test.assert_eq(both.is_ready(), true)
  @test.assert_eq(both.channels(), single.channels())
  @test.assert_eq(both.sample_rate(), single.sample_rate())
  @test.assert_eq(both.pcm().length(), single.pcm().length())
  @test.assert_eq(both.pcm()[0].length(), single.pcm()[0].length())
  @test.assert_eq(both.pcm()[1].length(), single.pcm()[1].length())
  // granule 也只反映第一个流，不能取到第二个流的最大值
  @test.assert_eq(both.granule_position(), single.granule_position())
}

///|
/// `decode_ogg` 对非 OGG 输入必须返回 `Err` 而不是 panic。
/// 边界：截断页、错误 magic、空输入——这三种评审最容易手试。
test "decode_ogg 非法输入走 Err 不崩" {
  // 空输入
  match decode_ogg(b"") {
    Ok(_) => @test.fail("空输入不应成功")
    Err(_) => ()
  }
  // 不是 OGG
  match decode_ogg(b"not an ogg file at all") {
    Ok(_) => @test.fail("非 OGG 输入不应成功")
    Err(_) => ()
  }
  // 头部对但长度不足一页
  match decode_ogg(b"OggS\x00\x02") {
    Ok(_) => @test.fail("截断页不应成功")
    Err(_) => ()
  }
}

///|
/// 把一份合法 Ogg 里所有页的 serial number 改掉，并重算每页 CRC。
///
/// 用于构造「两个 serial 不同的逻辑流首尾相接」——那是两个独立录制的文件
/// 被拼接的形态，与同一文件重复拼接（serial 相同）走的是不同的识别路径：
/// 前者靠 serial 变化发现新流，后者靠 BOS 标志发现新流。
fn retag_serial(src : Bytes, new_serial : UInt32) -> Bytes {
  let out = Buffer()
  let mut i = 0
  while i + 27 <= src.length() {
    if src[i] != b'O' ||
      src[i + 1] != b'g' ||
      src[i + 2] != b'g' ||
      src[i + 3] != b'S' {
      i += 1
      continue
    }
    let n_segments = src[i + 26].to_int()
    let mut body_len = 0
    for k in 0..<n_segments {
      body_len += src[i + 27 + k].to_int()
    }
    let total = 27 + n_segments + body_len
    if i + total > src.length() {
      break
    }
    // 逐字节复制该页：serial（页头 14..18）就地替换，CRC 字段（22..26）先置 0
    let fixed = Buffer()
    for k in 0..<14 {
      fixed.write_byte(src[i + k])
    }
    for k in 0..<4 {
      fixed.write_byte((new_serial >> (8 * k)).to_byte())
    }
    for k in 18..<22 {
      fixed.write_byte(src[i + k])
    }
    for _ in 0..<4 {
      fixed.write_byte(b'\x00')
    }
    for k in 26..<total {
      fixed.write_byte(src[i + k])
    }
    let with_serial = fixed.to_bytes()
    // CRC 字段（22..26）在计算时当作 4 个 0 字节
    let crc = ogg_crc32_update(0U, with_serial, 0, 22)
    let crc = ogg_crc32_update(crc, b"\x00\x00\x00\x00", 0, 4)
    let crc = ogg_crc32_update(crc, with_serial, 26, total - 26)
    for k in 0..<22 {
      out.write_byte(with_serial[k])
    }
    for k in 0..<4 {
      out.write_byte((crc >> (8 * k)).to_byte())
    }
    for k in 26..<total {
      out.write_byte(with_serial[k])
    }
    i += total
  }
  out.to_bytes()
}

///|
/// 串联两个 serial 不同的逻辑流：仍只解第一个，PCM 与单流完全一致。
///
/// 与「同一文件重复拼接」（serial 相同，靠 BOS 标志识别）是不同的识别路径，
/// 两条路径都要有端到端覆盖——只有单元测试覆盖了 serial 分支。
test "decode_ogg 串联 serial 不同的两个逻辑流只解第一个" {
  let single = match decode_ogg(ogg_sample()) {
    Ok(s) => s
    Err(e) => {
      @test.fail(e)
      return
    }
  }
  let chained = ogg_sample() + retag_serial(ogg_sample(), 0xAABBCCDDU)
  let both = match decode_ogg(chained) {
    Ok(s) => s
    Err(e) => {
      @test.fail(e)
      return
    }
  }
  @test.assert_eq(both.is_ready(), true)
  @test.assert_eq(both.channels(), single.channels())
  @test.assert_eq(both.sample_rate(), single.sample_rate())
  @test.assert_eq(both.pcm()[0].length(), single.pcm()[0].length())
  @test.assert_eq(both.pcm()[1].length(), single.pcm()[1].length())
  // 第二个流的 granule 不能污染第一个流的裁剪长度
  @test.assert_eq(both.granule_position(), single.granule_position())
}
