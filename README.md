# @oberon/msgpack

[MessagePack](https://msgpack.org), a small binary form of data like JSON: read, change and build whole messages, or go through
MessagePack event by event without a heap. For Oberon-07z.

```oberon
MODULE Main;
IMPORT D := MsgPack.Document, C := IO.Console, Strings := Text;

PROCEDURE Say(s: STRING);
VAR ignored: INTEGER;
BEGIN ignored := C.PrintLine(s)
END Say;

PROCEDURE main(): INTEGER;
VAR b: D.Builder; data: BYTES; doc, scores, score: D.Value; err: D.Error; status, i, n: INTEGER;
BEGIN
  D.BeginMap(b);
    D.PutText(b, "name", "Ada");
    D.AddKey(b, "scores"); D.BeginArray(b); D.AddInt(b, 7); D.AddInt(b, 40); D.EndArray(b);
    D.PutTimestamp(b, "seen", 1767139200, 0);
  D.EndMap(b);
  status := D.Finish(b, data, err);                  (* data is what you send *)

  IF status = D.Ok THEN status := D.Parse(data, doc, err) END;
  IF status # D.Ok THEN Say(D.Explain(err))
  ELSE
    Say(D.TextOr(doc, "name", "nobody"));
    status := D.SetInt(doc, "scores[0]", 8);
    IF status = D.Ok THEN status := D.Get(doc, "scores", scores) END;
    IF status # D.Ok THEN Say("scores: " + D.Describe(status))
    ELSE
      i := 0;
      WHILE D.Next(scores, i, score) DO
        IF D.GetInt(score, "", n) = D.Ok THEN Say(D.Path(score) + " = " + Strings.FromInt(n)) END
      END
    END
  END
RETURN status END main;
END Main.
```

Run it as shown below and it prints:

```text
Ada
scores[0] = 8
scores[1] = 40
```

## Getting started

The commands below use a Unix shell. Gritpack shows you the [Oberon](https://oberonlang.org) compiler licence and asks you to accept it.

```sh
curl -fsSL https://get.gritpack.org/install/gritpack | sh
export PATH="$HOME/.frogfish/gritpack/bin:$PATH"
gritpack install oberon
oberon new demo
cd demo
gritpack add @oberon/msgpack 1.0.0
gritpack add @oberon/stdlib 1.0.0
```

Then put the program above in `src/main.ob` and run it with `oberon run`. You need Oberon 1.2.0 or later.

## Which module

| You have | Use |
|---|---|
| A whole message, as `BYTES` or in a file, to read, change or build | `MsgPack.Document` |
| Data that comes in pieces, or no heap | `MsgPack` |

**To find a value by its key you need `MsgPack.Document`, and so a heap.** Without a heap you go through the events yourself:
[an example](#event-by-event-without-a-heap) finds the key `port` in a map.

## Reading

`Parse` reads one message, and `ParseNext` one of many. Then each kind of value has a call that reads it by its path:

| Call | Reads | Other statuses than `Missing`, `WrongType` and `InvalidPath` |
|---|---|---|
| `GetInt(doc, path, n)` | An integer, however it was written | `Overflow` over 9223372036854775807 |
| `GetUInt64(doc, path, u)` | An integer from 0 to 18446744073709551615 | `Overflow` below 0 |
| `GetNumber(doc, path, x)` | A float or an integer | `Overflow` for an integer that a REAL would round |
| `GetReal(doc, path, x)` | Only a float of 32 or 64 bits, bit for bit | |
| `GetBool(doc, path, b)` | True or false | |
| `GetText(doc, path, s)` | A text | `InvalidUTF8`, see [below](#texts-that-are-not-utf-8) |
| `GetBytes(doc, path, data)` | A byte string | |
| `GetTimestamp(doc, path, seconds, nanos)` | A moment: seconds since 1970, and the nanoseconds after them | |
| `GetExtension(doc, path, type, data)` | Any other extension | |
| `Get(doc, path, value)` | A value of any kind, with all that is in it | |
| `GetSource(doc, path, data)` | Its bytes, exactly as they came | |

**Many senders write 1.0 as the integer 1.** So take `GetNumber` for a number that can have a fraction. With `GetReal` it is a `WrongType`.

Only `Ok` changes the variable. `IntOr`, `NumberOr`, `RealOr`, `BoolOr` and `TextOr` give the value, or your default for every other status, also
for a path that is not written correctly. `Get` and the calls in the table tell the difference.

`Next` walks through an array or a map in the order of the input. `Count` says how many there are, `Kind` what a value is, and `Key`
its key:

```oberon
  i := 0;
  WHILE D.Next(user, i, item) DO Say(D.Key(item) + " is " + D.KindName(D.Kind(item))) END;
```

A path is one step after the other: `name`, `users[0].name`. A dot stands only before a text key that is not the first step, never
before `[` or `{`. MessagePack has more kinds of keys than JSON:

| Step | Goes to |
|---|---|
| `name`, `"a key"`, `'a key'` | The value of a text key. `Quote` writes it. |
| `[0]` | A place in an array, from 0. |
| `{3}`, `{-2}` | The value of an integer key. `Label` writes it. |
| `{=c3}` | The value of any other key, by its bytes: here true. |
| `a.b[2]{3}.c` | All together: in `a` the key `b`, there the third item, there the key 3, and there `c`. |

A key with anything but letters, digits, `-` and `_` stands in quotes:

- **In double quotes** a `\` begins an escape, as in JSON: `"a\"b\\c"` is the key `a"b\c`, and `"\u00e9"` is `é`.
- **In single quotes** every character stands for itself, also `\`: `'a"b\c'` is the same key. A `'` cannot be in it.

In a STRING of Oberon, `"` and `\` need a `\` themselves, so single quotes are shorter there: `D.Get(doc, "'a.example'.port", v)`.

`Path` gives the path of any value, and `Get` finds that value again by it.

- `Missing` means that nothing is there: no such key, or no such place in an array.
- `WrongType` means that a step does not fit: a key where an array is, or a place where a map is.
- Below a null there is nothing, so a path through it is `Missing`. The null itself is a `WrongType` for `GetInt` and the others.

What `Parse` accepts:

- Numbers and lengths may be written longer than they need to be, as every reader has to accept.
- A key that is there twice is always refused, however differently it is written, also `0.0` beside `-0.0`. Otherwise
  two programs could read two different values from the same message.
- An integer and a float are different kinds, and `1` and `1.0` are two keys. `1.5` in 32 bits and in 64 is one.
- An array or a map can be a key. Two maps are the same key if they have the same pairs, in any order.
- An extension of type -1 is a timestamp, and has 4, 8 or 12 bytes. One of another length, or with a second of nanoseconds or more, is
  `Syntax`, and the whole message is refused.
- Nothing may follow the message.

## Texts that are not UTF-8

Before 2013 MessagePack had no byte strings, and some senders still write bytes as a text. `Parse` refuses them with `InvalidUTF8`.
Set `rawText` in the `Limits` of `ParseWithin` to accept them. Then `GetText` gives `InvalidUTF8` for such a text, and `GetRawText` gives
the bytes of every text.

## Many messages, one after the other

`ParseNext` reads the message at a place and moves the place behind it. If the data ends too early, `err.cut` is TRUE: more can
still come. It is `TooLarge` as soon as it promises more than the limits allow: a text that is too long, more items than `entries`, or so many
that they cannot fit in `bytes`, with one byte for each. So nobody waits for a message that will be refused.

```oberon
MODULE Main;
(* Messages one after the other, in pieces that end anywhere. *)
IMPORT D := MsgPack.Document, C := IO.Console, Text;

PROCEDURE Say(s: STRING);
VAR ignored: INTEGER;
BEGIN ignored := C.PrintLine(s)
END Say;

(* Handle every message of data that is whole, from the place at on. FALSE if the data is damaged or a message is too large. *)
PROCEDURE Handle(data: BYTES; VAR at: INTEGER): BOOLEAN;
VAR doc: D.Value; err: D.Error; status: INTEGER;
BEGIN
  status := D.Ok;
  WHILE (status = D.Ok) & (at < LEN(data)) DO
    status := D.ParseNext(data, at, doc, err);
    IF status = D.Ok THEN Say("message " + Text.FromInt(D.IntOr(doc, "id", 0))) END
  END;
  IF (status # D.Ok) & ~err.cut THEN Say(D.Explain(err)) END
RETURN (status = D.Ok) OR err.cut                    (* cut: wait for more *)
END Handle;

PROCEDURE main(): INTEGER;
VAR b: D.Builder; sent, message, data, none: BYTES; err: D.Error; at, i: INTEGER; piece: ARRAY 1 OF BYTE; good: BOOLEAN;
BEGIN
  FOR i := 1 TO 3 DO
    D.BeginMap(b); D.PutInt(b, "id", i); D.PutText(b, "text", "hello"); D.EndMap(b);
    ASSERT(D.Finish(b, message, err) = D.Ok); sent := sent + message
  END;

  at := 0; good := TRUE; i := 0;
  WHILE good & (i < LEN(sent)) DO                    (* one byte at a time, as if they came from a network *)
    piece[0] := sent[i]; INC(i); data := data + BYTES(piece);
    good := Handle(data, at);
    IF at = LEN(data) THEN data := none; at := 0 END (* forget what was handled *)
  END;
  IF good & (at < LEN(data)) THEN Say("the last message is cut"); good := FALSE END
RETURN ORD(~good) END main;
END Main.
```

It prints `message 1` to `message 3`. Each call reads the message from its beginning. For large messages in small pieces, wait until more has
come before you call again, or take module `MsgPack`, which goes on where it was.

## Building

A `Builder` takes the document call by call: `PutInt`, `PutText` and so on for a text key and its value in a map, `AddInt`,
`AddText` and so on in an array, `AddLabel` for an integer key and `AddKeyValue` for one of any kind. Nobody has to know before how many
items follow. `Finish` gives the bytes, and `FinishValue` a `Value`.

- The calls give no status. The Builder keeps the first mistake and ignores what follows, and `Finish` names it:
  `call 4, in x: a key belongs only in a map`. The number counts your calls from 1.
- Every number and length is written in its shortest form, and a float in 32 bits if they hold exactly the same value.
- The keys stay in the order of your calls.
- `AddTimestamp` and `PutTimestamp` write a moment in the shortest of its three forms. `AddExtension` and `PutExtension` write your own
  types, 0 to 127.
- There is no limit on depth or size. A document deeper than 100 needs `ParseWithin` to be read again.

## Changing

`Set`, `SetInt`, `SetText` and so on put a value at a path, and `Remove` takes one away.

- **`Set` makes what is missing on the way.** A typing mistake in a path makes a new key, without an error. It gives `Missing`
  where it can make nothing: after the end of an array.
- A Value never changes: what you took from the document before is as it was.
- All that you did not change keeps its bytes and its place. A new key comes last.
- Each call copies and reads the whole document. To fill a large one, take a Builder.

`Format` gives the shortest form of any value. **After `Parse` these can be other bytes than came in, and a signature over the old bytes
no longer fits.** `GetSource` gives the bytes as they came.

## Files

```oberon
MODULE Main;
IMPORT D := MsgPack.Document, C := IO.Console;

PROCEDURE main(): INTEGER;
VAR doc: D.Value; err: D.Error; status, ignored: INTEGER;
BEGIN
  status := D.LoadFile("user.msgpack", doc, err);
  IF status = D.FileMissing THEN status := D.Ok END;            (* begin with an empty document *)
  IF status # D.Ok THEN ignored := C.PrintLine(D.Explain(err))
  ELSE
    status := D.SetInt(doc, "logins", D.IntOr(doc, "logins", 0) + 1);
    IF status # D.Ok THEN ignored := C.PrintLine("logins: " + D.Describe(status))
    ELSE
      status := D.SaveFile("user.msgpack", doc, err);
      IF status # D.Ok THEN ignored := C.PrintLine(D.Explain(err)) END
    END
  END
RETURN status END main;
END Main.
```

`SaveFile` writes the shortest form, as `Format` gives it. It makes a new file and gives it the name of the old one when it is whole. So another program sees the old file or
the new one, and a failure leaves the old one. It also means:

- The new file can be read and written only by its owner (mode 0600), whatever the rights of the old one were. A read-only
  file is replaced too.
- It belongs to whoever runs the program.
- If the path is a symbolic link, the link is replaced by the file, and what it pointed to stays as it was. A second name
  of the old file, a hard link, keeps the old content.
- A program that is killed in between can leave a temporary file beside it.

## Limits of a document

| Limit | Default | Without it |
|---|---|---|
| `bytes` | 16 MiB | One message can take all the memory. |
| `depth` | 100 | Nothing breaks: memory is the only end. It refuses what no honest sender writes. |
| `entries` | 2,000,000 values and keys | A small message can take much memory: an empty array is one byte. |

`ParseWithin`, `ParseNextWithin` and `LoadFileWithin` take your own, and none has a highest value. Whoever raises them takes over what they
protect. With a limit of 2 GiB or more for `bytes`, the index of every document has numbers of 8 bytes and not of 4.

A length in the input is only a promise. No memory is taken for it before the bytes are there.

## Event by event, without a heap

Module `MsgPack` gives one event for each number, text, array or map, and allocates nothing.

```oberon
MODULE Main;
(* Find the key "port" in a map that comes in pieces, without a heap. *)
IMPORT M := MsgPack, Bytes;

TYPE
  Search = RECORD
    reader: M.Reader;
    matched: INTEGER;                               (* so many bytes of the key are as wanted, or -1 *)
    here, found, whole: BOOLEAN; value: INTEGER
  END;

(* Take the next piece. FALSE if the message is damaged, too large, or cut. *)
PROCEDURE Feed(VAR s: Search; piece: ARRAY OF BYTE; count: INTEGER; final: BOOLEAN): BOOLEAN;
VAR e: M.Event; rest: Bytes.Range; status, i: INTEGER; name: ARRAY 4 OF BYTE;
BEGIN
  ASSERT(Bytes.Copy("port"::bytes, 0, 4, name, 0)); rest.start := 0; rest.count := count;
  REPEAT
    status := M.Next(s.reader, piece, rest, final, e);
    IF status = M.Ready THEN
      IF (e.depth = 1) & e.key THEN                 (* a key of the outer map, or a piece of it *)
        IF e.before = 0 THEN IF (e.kind = M.String) & (M.Length(e) = 4) THEN s.matched := 0 ELSE s.matched := -1 END END;
        FOR i := 0 TO e.payload.count - 1 DO
          IF s.matched >= 0 THEN IF piece[e.payload.start + i] = name[s.matched] THEN INC(s.matched) ELSE s.matched := -1 END END
        END;
        s.here := s.matched = 4
      ELSIF (e.depth = 1) & s.here THEN s.found := M.AsInt(e, s.value); s.here := FALSE
      END;
      s.whole := e.complete
    END
  UNTIL status # M.Ready
RETURN (status = M.NeedMore) OR (status = M.End)
END Feed;

PROCEDURE main(): INTEGER;
VAR s: Search; limits: M.Limits; data: ARRAY 64 OF BYTE; piece: ARRAY 3 OF BYTE; text: Bytes.Range; used, at, n, status: INTEGER; good: BOOLEAN;
BEGIN
  (* {"host": "a.example", "port": 8080} *)
  used := 0; text.start := 0;
  status := M.WriteMap(data, used, 2);
  text.count := 4; IF status = M.Ok THEN status := M.WriteText(data, used, "host"::bytes, text) END;
  text.count := 9; IF status = M.Ok THEN status := M.WriteText(data, used, "a.example"::bytes, text) END;
  text.count := 4; IF status = M.Ok THEN status := M.WriteText(data, used, "port"::bytes, text) END;
  IF status = M.Ok THEN status := M.WriteInt(data, used, 8080) END;
  ASSERT(status = M.Ok);

  M.Defaults(limits); good := M.Reset(s.reader, limits); at := 0;
  WHILE good & (at < used) DO                       (* three bytes at a time, as if they came from a network *)
    n := used - at; IF n > LEN(piece) THEN n := LEN(piece) END;
    ASSERT(Bytes.Copy(data, at, n, piece, 0)); INC(at, n); good := Feed(s, piece, n, at = used)
  END;
  ASSERT(good & s.whole & s.found & (s.value = 8080))
RETURN 0 END main;
END Main.
```

It prints nothing; its exit status is 0. You can build it with `oberon build . --heap none`.

`Next` reads from `rest`, a range of your array, and moves it forward. The input can be cut anywhere, also inside a number or a character.

- **`Ready`**: there is an event. `payload` says where the bytes of a text, a byte string or an extension are in your array. They are
  right until you overwrite them.
- A long text comes in several events of the same kind, one for each piece of the input. `before` says how many bytes came earlier, `last`
  that no more follow, and `Length` how many there are in all. So nobody has to keep room for it.
- **`NeedMore`**: all of `rest` was used. Call again with the bytes that follow. You need not keep the old ones.
- **`End`**: the input ended after a whole message. It comes only if `final` is TRUE.
- The end of an array or map has no event of its own: `closed` says how many of them end with this one, and `complete` that
  the message does.
- **`TooLarge`** comes as soon as the message cannot fit in `root` any more, with one byte for each item that was announced.
- A message that breaks two rules at once is always refused, but which of the two statuses you get can depend on where the input was cut.
- After a mistake the reader is of no use until the next `Reset`. `ErrorAt` says where the mistake is.
- With a range outside the array, `InvalidRange`, nothing has changed and you can go on.
- `AsInt`, `AsUInt64`, `AsReal` and `AsBool` give the value of an event. A timestamp is in `seconds` and `nanos`.
- Nobody looks for keys that are there twice. `MsgPack.Document` does.

What a reader accepts is in its `Limits`. `Defaults` sets 32 levels, 65,536 values, 64 KiB for one text and 1 MiB for a message. Set the
fields to change that. Only the depth has a maximum, 256. Two things can be in `policy`: `Sequence` accepts many messages, one after the
other, and `RawText` accepts texts that are not UTF-8.

Each `Write*` call appends at `used`, always the shortest form. If it does not succeed, nothing was written.

- `WriteArray` and `WriteMap` write only the beginning, with the number of items or pairs. What belongs into it comes with the next
  calls, and nobody counts it.
- `WriteHead` and `WriteExtensionHead` write the beginning of contents that you do not have in one piece. `WriteRaw` appends them.
- The source must be another array than the destination.

## Every status

`Describe(status)` and `Explain(err)` of `MsgPack.Document` give a sentence for these. `Explain` says where, too.

| `MsgPack.Document` | Meaning |
|---|---|
| `Ok` | It worked. |
| `Missing` | There is no value at that path. |
| `WrongType` | There is a value at that path, but of another kind. |
| `InvalidPath` | The path is not written correctly. |
| `Syntax` | This is not MessagePack, or it ends too early (`err.cut`). |
| `Duplicate` | A map has the same key twice, perhaps written in two ways. |
| `InvalidUTF8` | A text is not UTF-8. |
| `Overflow` | The variable cannot hold the number. |
| `TooLarge` | The input is over one of the limits, or promises to be. |
| `InvalidRange` | A limit is below 1, or the position is outside the data. |
| `NoSpace` | There is not enough memory to read the file. |
| `FileMissing` | There is no such file. |
| `CannotRead` | The file cannot be read. `Explain` says why. |
| `CannotWrite` | The file cannot be written. The old one is as it was. |
| `InvalidState` | The calls do not fit together, or nothing was read into the Value. |
| `InvalidValue` | MessagePack has no room for this extension type, these nanoseconds, or something so long. |

Module `MsgPack` says more exactly what is wrong. A name that is in both tables is the same status with the same number, and no number
means two things.

| `MsgPack` | Meaning |
|---|---|
| `Ok`, `Ready` | It worked; there is an event. |
| `End` | The input ended after a whole message. |
| `NeedMore` | The input ends inside a message, and more can come. |
| `Truncated` | The input ends inside a message, and no more will come. |
| `Malformed` | This is not MessagePack. |
| `TooLarge` | A text, or the whole message, is over its limit, or will be. |
| `TooDeep` | More levels than `depth`. |
| `TooMany` | More values than `items`, or an array or map that announces more. |
| `InvalidUTF8` | A text is not UTF-8. |
| `Trailing` | Bytes follow the message. |
| `NoSpace` | The array is too small for what should be written. |
| `InvalidValue` | The format has no room for this number. |
| `InvalidRange` | `used` or a range is outside the array. |
| `InvalidState` | The reader was not reset, or it failed before. |

## If you know `@oberon/cbor`

What both formats have is here under the same name, and the same status and kind have the same number. These things are different:

| | `@oberon/cbor` | `@oberon/msgpack` |
|---|---|---|
| `NeedMore` | You keep the bytes that are left, and add more after them | All bytes were taken. Give only the new ones |
| A long text in the event reader | One event, when all of it is there | One event for each piece that comes: see `before` and `last` |
| `ParseNext` with a message that promises more than the limits | `Syntax` with `err.cut` until the bytes are there | `TooLarge` at once |
| Order of the keys in `Format`, `Finish` and `SaveFile` | Sorted, the deterministic form | As they came, or as you added them |
| `Set` and `Remove` | Write the document in the deterministic form | Leave the bytes of all the rest as they are |
| Texts that are not UTF-8 | Always refused | `rawText` and `RawText` accept them |
| Integers over 9223372036854775807 | `GetBig` | `GetUInt64`, and the `UInt64` calls that write |
| A number that can be an integer or a float | `GetNumber` | `GetNumber`, and `NumberOr` with a default |
| Floats in the event module | `AsDoubleBits`, `WriteDoubleBits` | `AsReal`, `WriteReal` |
| `WriteHead` | Every kind, with a UINT64 | `String` and `ByteString`, for a text that you write in pieces |
| `depth` of a Reader | At most 64, or your own stack | At most 256 |

There are no tags, simple values, bignums, undefined or lengths that are not known before, as MessagePack does not have them. There are also no
modules like `CBOR.Sequence` and `CBOR.Diag`.

## What it does not do

- It does not turn records into messages or back. You name each field.
- It does not read past an extension of type -1 that is no valid timestamp. A sender with its own type -1 cannot be read.
- It does not make a canonical form: `Format` keeps the order of the keys.
- It has no calls for a file of many messages. Read the file and take `ParseNext`.
- It does not turn a timestamp into a date.
- It does not show a message as text.
- It does not know the types of other extensions, also not those that the specification keeps for itself. You get the type and the bytes.

## What was checked

Tested on macOS arm64 with Oberon 1.2.0 and 1.4.0, and on Linux x86-64 with 1.2.0. [LIMITS.md](LIMITS.md) gives the reason for every fixed number.

`tests/oracle` has a second codec, which shares no code with the library. It was written from knowledge of the format, without the text of the
specification at hand, and so was the library. A mistake that both make would not be noticed. It says what
1,697 stored messages mean: every first byte, every number at a boundary in every width, and random messages, whole and damaged.
`tests/differential` compares the two on new random messages each time that you give it another number to begin with.

67 mistakes were put into the code on purpose, one at a time, and a test noticed each of them.

## Running the tests

The package holds only the library. Its tests are in the repository.

```sh
git clone https://github.com/frogfishio/oberon-msgpack.git
cd oberon-msgpack
gritpack sync
oberon run --release --member tests/core
oberon run --release --member tests/document
oberon run --release --member tests/readme
```

They print nothing. Exit status 0 means that every test passed. `tests/document` writes a file `msgpack-test.bin` in the folder where you
run it.

To compare the library with the second codec on new messages, take any number instead of 7:

```sh
cp tests/oracle/src/Codec.ob tests/oracle/src/Samples.ob tests/oracle/src/Twister.ob tests/differential/src/
oberon run --release --member tests/differential -- 7
```

It stops at the first difference. Otherwise it prints how often each status came, and its exit status is 0.

## Licence

MIT, see [LICENSE](LICENSE).
