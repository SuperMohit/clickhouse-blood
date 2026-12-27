SET allow_experimental_json_type = 1, allow_experimental_variant_type = 1, allow_experimental_dynamic_type = 1,
 allow_suspicious_variant_types = 1, allow_suspicious_low_cardinality_types = 1;
SELECT
 materialize('{"a":{"b":42},"s":"x y","f":1.5,"t":true,"n":null,"l":[1,2],"o":[{"k":1},{"k":"z"}],"e":[]}')::JSON AS j,
 materialize('{"a":{"b":42},"c":7,"z":1}')::JSON(max_dynamic_paths = 8, a.b UInt32, SKIP z, SKIP REGEXP 'q.*') AS typed,
 CAST(toUInt64(7), 'Variant(UInt64, String, Array(UInt8))') AS v0,
 CAST('x', 'Variant(UInt64, String, Array(UInt8))') AS v1,
 CAST(NULL, 'Variant(UInt64, String)') AS v2,
 [CAST(NULL, 'Dynamic'), CAST(materialize(toUInt8(1)), 'Dynamic'), CAST(materialize(toUInt16(2)), 'Dynamic'), CAST(materialize(toUInt32(3)), 'Dynamic'),
  CAST(materialize(toUInt64(4)), 'Dynamic'), CAST(materialize(toUInt128(5)), 'Dynamic'), CAST(materialize(toUInt256(6)), 'Dynamic'), CAST(materialize(toInt8(-1)), 'Dynamic'),
  CAST(materialize(toInt16(-2)), 'Dynamic'), CAST(materialize(toInt32(-3)), 'Dynamic'), CAST(materialize(toInt64(-4)), 'Dynamic'), CAST(materialize(toInt128(-5)), 'Dynamic'),
  CAST(materialize(toInt256(-6)), 'Dynamic'), CAST(materialize(toFloat32(1.5)), 'Dynamic'), CAST(materialize(toFloat64(-0.25)), 'Dynamic')] AS numbers,
 [CAST(materialize(toDate('2024-01-02')), 'Dynamic'), CAST(materialize(toDate32('1960-01-01')), 'Dynamic'), CAST(materialize(toDateTime(1704164645)), 'Dynamic'),
  CAST(materialize(toDateTime(1704164645, 'UTC')), 'Dynamic'), CAST(materialize(CAST(materialize(1704164645.678), 'DateTime64(3)')), 'Dynamic'),
  CAST(materialize(CAST(materialize(1704164645.678), 'DateTime64(3, \'UTC\')')), 'Dynamic'), CAST(materialize(toFixedString('ab', 3)), 'Dynamic'),
  CAST(materialize(CAST(materialize('b'), 'Enum8(\'a\' = 1, \'b\' = -2)')), 'Dynamic'), CAST(materialize(CAST(materialize('c'), 'Enum16(\'c\' = 1000)')), 'Dynamic'),
  CAST(materialize(toDecimal32('-1.05', 2)), 'Dynamic'), CAST(materialize(toDecimal64('1.05', 2)), 'Dynamic'), CAST(materialize(toDecimal128('1.05', 2)), 'Dynamic'),
  CAST(materialize(toDecimal256('1.05', 2)), 'Dynamic'), CAST(materialize(toUUID('00112233-4455-6677-8899-aabbccddeeff')), 'Dynamic')] AS scalars,
 [CAST(materialize([1, 2]::Array(Nullable(UInt8))), 'Dynamic'), CAST(materialize((1, 'x')::Tuple(UInt8, String)), 'Dynamic'),
  CAST(materialize((1, 'x')::Tuple(a UInt8, b String)), 'Dynamic'), CAST(materialize(map('k', 1)::Map(String, UInt8)), 'Dynamic'),
  CAST(materialize(['lc']::Array(LowCardinality(String))), 'Dynamic'), CAST(materialize(toIPv4('1.2.3.4')), 'Dynamic'), CAST(materialize(toIPv6('::1')), 'Dynamic'),
  CAST(materialize(true), 'Dynamic'), CAST(materialize([CAST(materialize('v'), 'Variant(String, UInt8)')]), 'Dynamic'), CAST(materialize([CAST(materialize('d'), 'Dynamic')]), 'Dynamic'),
  CAST(materialize(['{"p":1}'::JSON(q UInt8, SKIP r, SKIP REGEXP 's')]), 'Dynamic')] AS nested
FORMAT RowBinaryWithNamesAndTypes
