# MessagePack · phase 7

Reserved package. Begin with a bounded binary cursor and an event reader using the [MessagePack format specification](https://github.com/msgpack/msgpack/blob/master/spec.md). Keep production dependencies at stdlib. A binary payload and UTF-8 string must stay distinguishable.

## Wire API

```oberon
PROCEDURE Take*(VAR r: Reader; src: ARRAY OF BYTE;
                VAR remaining: Bytes.Range; VAR item: Event): INTEGER;
PROCEDURE Finish*(VAR r: Reader; remaining: Bytes.Range): INTEGER;
PROCEDURE WriteInt*(VAR dst: ARRAY OF BYTE; VAR used: INTEGER; value: INTEGER): INTEGER;
```

```oberon
ASSERT(Bytes.Prefix(input, used, rest));
code := M.Take(reader, input, rest, event);
IF code = M.Ready THEN Handle(event, input) END
```

- [ ] Implement positive and negative fixints, nil, Booleans, fixed and explicit-length arrays and maps, strings, binary and integer tags. Emit container starts and ends separately. Propagate completed children without consuming a following top-level message. Count keys and values with a phase flag to avoid overflowing twice the map size. Unknown or reserved markers must never be treated as an empty value.
- [ ] Keep integer semantics exact. Decode signed values into INTEGER. Represent uint64 above MaxInt with a separate Unsigned event holding two nonnegative 32-bit halves. Retain extension type codes and payload bytes. Design float access as raw bit events pending a reviewed conversion path. Mark unsupported tags explicitly in the first milestone.
- [ ] Read a header into temporary cursor state with a bounded big-endian kernel. Binary.TakeU16BE exists. Check four- and eight-byte live counts before decoding, even when array capacity is larger. Use a maximum depth of 32, 65,536 items, 64 KiB per payload and 1 MiB per top-level value. Reject declared oversize before waiting for data. A scalar needs a complete contiguous token in this first API. On NeedMore retain cursor, parser state and item so callers can compact and append. Finish distinguishes clean End from Truncated. Malformed and limit errors require resetting at a known frame boundary.
- [ ] Event payloads borrow only the source interval. Keep retained data via Arena.Keep before reusing storage. Validate string UTF-8. Write the shortest integer or length header after preflighting the whole token. No partial write on NoSpace.

## Gates

- [ ] Round-trip `82 A1 61 92 01 FF A1 62 C4 01 00` as a two-entry map containing [1, −1] and one binary zero. Split before every byte and compare exact cursor state on retry. Test 127/128, −32/−33, empty strings versus bin, reserved C1 and uint64 maximum.
- [ ] Run independent encodings with both compiler builds and heap disabled. Defer schema binding, timestamp conversion, unbounded storage and application extension registries.

## 075 · msgpack · binary interchange client

Interoperate with a second implementation.

Compare the existing map fixture against an independent MessagePack implementation in both directions. Require binary zero to remain binary and negative one to remain signed. Split at each header boundary and truncate the last byte. Catch a decoder that reports completion before the binary payload. Retain exact wire expectations only for the selected encoding profile.

**Oberon Patterns.** Assess trial cursor with this consumer. Use caller-selected limits for growth and separate portable fixture checks from provider and platform checks.
