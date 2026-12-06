// Whitebox tests for vorbis_stream.mbt.
// Vorbis 按块编码，最后一个 packet 常解出超过原始长度的样本，
// 必须按 granule position 裁掉——这些测试锁住这个行为。

///|
/// 构造一个只填了 PCM 与 granule 的流，用于单独验证裁剪逻辑。
fn stream_with(pcm : Array[Array[Float]], granule : Int64) -> VorbisStream {
  {
    assembler: PacketAssembler::new(),
    header_state: 3,
    info: None,
    comment: None,
    decoder: None,
    pcm,
    last_granule: granule,
    serial: None,
    finished: false,
  }
}

///|
/// 构造一个只有页头字段的页；用于直接驱动 push_page 的新逻辑流检测分支
/// （命中即返回，不会走到 packet 重组，所以不需要真实的 segment/body）。
fn page_with(serial : UInt32, header_type : Int32, granule : Int64) -> OggPage {
  {
    data: b"",
    offset: 0,
    header_type,
    granule_position: granule,
    serial_number: serial,
    page_sequence: 0,
    checksum: 0,
    n_segments: 0,
    body_len: 0,
  }
}

///|
/// serial 与第一个流不同 = 另一条逻辑流，直接忽略（不报错、不动 PCM/granule）。
test "push_page 忽略 serial 不同的逻辑流" {
  let stream = stream_with([[1.0, 2.0]], 2L)
  stream.serial = Some(7U)
  match stream.push_page(page_with(9U, 0, 999L)) {
    Ok(_) => ()
    Err(e) => @test.fail(e)
  }
  @test.assert_eq(stream.pcm()[0].length(), 2)
  @test.assert_eq(stream.granule_position(), 2L)
}

///|
/// 同 serial 首尾相接靠 BOS 标志识别：header 已就绪后再出现 BOS 页即停止，
/// 该页的 granule 也不能被计入（否则会按第二个流的长度裁错 PCM）。
test "push_page 在 header 就绪后遇到 BOS 页即停止" {
  let stream = stream_with([[1.0]], 1L)
  stream.serial = Some(7U)
  match stream.push_page(page_with(7U, FLAG_BOS, 999L)) {
    Ok(_) => ()
    Err(e) => @test.fail(e)
  }
  @test.assert_eq(stream.pcm()[0].length(), 1)
  @test.assert_eq(stream.granule_position(), 1L)
}

///|
/// granule 短于已解出的样本时应裁掉尾部。
test "trim_to_granule 裁掉尾部多余样本" {
  let stream = stream_with([[1.0, 2.0, 3.0, 4.0, 5.0]], 3L)
  stream.trim_to_granule()
  @test.assert_eq(stream.pcm()[0].length(), 3)
  @test.assert_eq(stream.pcm()[0][2], 3.0)
}

///|
/// 多声道时每个声道裁到同一长度。
test "trim_to_granule 逐声道裁剪" {
  let stream = stream_with([[1.0, 2.0, 3.0], [4.0, 5.0, 6.0]], 2L)
  stream.trim_to_granule()
  @test.assert_eq(stream.pcm()[0].length(), 2)
  @test.assert_eq(stream.pcm()[1].length(), 2)
  @test.assert_eq(stream.pcm()[1][1], 5.0)
}

///|
/// 没有 granule（-1）时不应改动数据。
test "trim_to_granule 在 granule 缺失时原样保留" {
  let stream = stream_with([[1.0, 2.0, 3.0]], -1L)
  stream.trim_to_granule()
  @test.assert_eq(stream.pcm()[0].length(), 3)
}

///|
/// granule 大于已解出的样本数时不能扩张数组。
test "trim_to_granule 不扩张数组" {
  let stream = stream_with([[1.0, 2.0]], 100L)
  stream.trim_to_granule()
  @test.assert_eq(stream.pcm()[0].length(), 2)
}

///|
/// comment 头还没解析时 metadata() 返回 None。
test "metadata 在 comment 头之前为 None" {
  let stream = stream_with([[1.0]], -1L)
  match stream.metadata() {
    None => ()
    Some(_) => @test.fail("expected no metadata")
  }
}

///|
/// comment 头解析后 metadata() 暴露元数据，且查询大小写不敏感。
test "metadata 在 comment 头之后可用" {
  let stream = stream_with([[1.0]], -1L)
  stream.comment = Some({ vendor: "moonx", comments: ["TITLE=X"], })
  match stream.metadata() {
    Some(c) => {
      @test.assert_eq(c.vendor, "moonx")
      @test.assert_eq(c.get("title"), Some("X"))
    }
    None => @test.fail("expected metadata")
  }
}
