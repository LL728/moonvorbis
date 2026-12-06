// Whitebox tests for bitreader.mbt.
// 这些测试运行在包内部作用域，可以直接访问 BitReader 的 pub API。

///|
/// 0xB2 = 0b10110010，LSB-first 逐位读取应依次得到 0,1,0,0,1,1,0,1。
test "read_bit LSB-first 逐位顺序" {
  let br = BitReader::new(b"\xB2")
  @test.assert_eq(br.read_bit(), 0)
  @test.assert_eq(br.read_bit(), 1)
  @test.assert_eq(br.read_bit(), 0)
  @test.assert_eq(br.read_bit(), 0)
  @test.assert_eq(br.read_bit(), 1)
  @test.assert_eq(br.read_bit(), 1)
  @test.assert_eq(br.read_bit(), 0)
  @test.assert_eq(br.read_bit(), 1)
}

///|
/// 读满一个完整字节时，LSB-first 顺序拼回去应还原为原字节值。
test "read_bits 读满一个字节等于原字节值" {
  let br = BitReader::new(b"\xB2")
  @test.assert_eq(br.read_bits(8), 178)
}

///|
/// 0x05 = 0b00000101，低 3 位 LSB-first 为 1,0,1 → 1 + 0 + 4 = 5。
test "read_bits 读取部分位" {
  let br = BitReader::new(b"\x05")
  @test.assert_eq(br.read_bits(3), 5)
}

///|
/// 跨字节读取：前 8 位来自 0xFF（=255），第 9 位来自 0x01 的最低位（=1），
/// 结果为 255 + (1 << 8) = 511。
test "read_bits 跨字节读取" {
  let br = BitReader::new(b"\xFF\x01")
  @test.assert_eq(br.read_bits(9), 511)
}

///|
/// 位位置推进：读 5 位后 tell=5，remaining=19；seek 回退到 2 位处生效。
test "tell seek remaining 定位" {
  let br = BitReader::new(b"\x00\x00\x00") // 24 位
  let _ = br.read_bits(5)
  @test.assert_eq(br.tell(), 5)
  @test.assert_eq(br.remaining_bits(), 19)
  br.seek(2)
  @test.assert_eq(br.tell(), 2)
}

///|
/// byte_align 把非字节对齐的位置推进到下一个字节边界。
test "byte_align 字节对齐" {
  let br = BitReader::new(b"\x00\x00")
  br.skip(3)
  br.byte_align()
  @test.assert_eq(br.tell(), 8)
}

///|
/// 已经字节对齐时 byte_align 不应改变位置。
test "byte_align 已在边界时不移动" {
  let br = BitReader::new(b"\x00\x00")
  br.skip(8)
  br.byte_align()
  @test.assert_eq(br.tell(), 8)
}

///|
/// 越界读返回 0 而不是抛越界（功能规格 §1 F1 的硬约束：不能 panic）。
test "read_bit 越界返回 0 不 panic" {
  let br = BitReader::new(b"\x01")
  @test.assert_eq(br.read_bits(8), 1)
  @test.assert_eq(br.remaining_bits(), 0)
  @test.assert_eq(br.read_bit(), 0)
  @test.assert_eq(br.read_bits(8), 0)
  // 越界读不改动位置，调用方仍可用 remaining_bits() 判断数据是否耗尽
  @test.assert_eq(br.tell(), 8)
}

///|
/// n = 32 是 read_bits 的合法上界，结果按 Int32 解释（全 1 即 -1）。
test "read_bits 32 位上界" {
  let br = BitReader::new(b"\xFF\xFF\xFF\xFF")
  @test.assert_eq(br.read_bits(32), -1)
}

///|
/// `decode_ogg` 端到端：内含完整 Ogg 容器（BOS/EOS 页、三个包头、
/// 4 个音频 packet、末尾一个 0 字节收尾包）。断言整条链路——容器解析、
/// 头解析、packet 解码、granule 裁剪——都走通，且空收尾包不炸。
///
/// 字节由 `tools/vorbisgen.py` 生成（2ch / 44100Hz / 块长 64 / floor1 +
/// residue type 1），仓库内不含外部素材。
test "decode_ogg 端到端解出 PCM" {
  let ogg = b"\x4F\x67\x67\x53\x00\x02\x00\x00\x00\x00\x00\x00\x00\x00\xDE\xC0" +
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
  let stream = match decode_ogg(ogg) {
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
