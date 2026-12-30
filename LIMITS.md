# Limits

What a user can set, and what it is for, is in the README under "Limits of a document" and "Event by event". This page gives the
reason for each number that stands in the code.

## fixed-by-the-standard
- Value: 2, 4, 8, 9, 15, 18, 24, 31, 127, 128, 874, 896, 897, 999999999, 1150, 2048, 2147483648, 4294967295, 8388608, 4294967296, 17179869184,
  9223372036854775807, 9223372036854775808.0
- Why: the specification of MessagePack and the size of a byte or an INTEGER fix them: up to where a length or a number stands in the
  first byte, where it begins to need one, two, four or eight bytes more, how a timestamp divides its bits, which types an extension
  can have, how binary32 and binary64 are laid out, how digits are written, and the least and largest number that fits. With any other number the result is
  wrong. The longest head, of a timestamp, has 18 bytes, and a character of UTF-8 has at most 4.
- At the limit: a writer gives `InvalidValue` for a length, a type or nanoseconds that the format has no room for. A reader gives
  `Malformed`, and a document `Syntax`, for a timestamp with more nanoseconds. Input can have nothing else that is over these numbers.

## defaults-of-a-document
- Value: 16777216, 100, 2000000
- Why: `Defaults` of `MsgPack.Document` protects a program that reads input from strangers. Without `bytes` one message could take
  all the memory. Without `entries` a small message could: an empty array has one byte, and its place in the index has 16. `depth`
  protects nothing in this library; it refuses what no honest sender writes. Every call `...Within` takes your own numbers, and none
  has a maximum. They are the same as those of the packages for JSON and CBOR.
- At the limit: `Parse`, `LoadFile` and the others give `TooLarge`, and `Explain` says which limit it was.

## defaults-of-a-reader
- Value: 32, 65536, 1048576
- Why: `Defaults` of module `MsgPack` is meant for small programs that read input from strangers: 32 levels, 65,536 values, 65,536
  bytes for a text, 1 MiB for a message. Without them a message that never ends would never be refused. You can set each of them, up
  to the largest INTEGER; only `depth` ends at 256.
- At the limit: `Next` gives `TooDeep`, `TooMany` or `TooLarge`, and `ErrorAt` says where.

## depth-inside-a-reader
- Value: 256
- Why: a Reader works without a heap, so its room for open arrays and maps is an array of fixed length inside it, 2 KB. A longer one
  would make every Reader larger, also for input that is three levels deep. `MsgPack.Document` takes any depth.
- At the limit: `Reset` refuses a larger `depth`, and input that is deeper than your `depth` gives `TooDeep`.

## levels-of-a-builder
- Value: 256, 128
- Why: a Builder counts the items of each open array or map. The innermost 256 counts are in the record; when they are full, 128 of
  them move to a value of type BYTES that grows.
- At the limit: nothing happens. The depth of a document that is built has no limit but the memory.

## blocks-for-copying
- Value: 512, 1024
- Why: bytes are gathered in an array and added to a value of type BYTES or STRING a block at a time, because adding them one by
  one copies the whole value each time.
- At the limit: nothing happens. The block is handed over and the next one begins.

## length-of-a-name
- Value: 200
- Why: `Explain` puts names of files, paths and keys into its sentence, and those can come from a stranger. Without this a log
  could get a line of a megabyte.
- At the limit: the name is cut after 200 characters and `...` follows. The Error itself has the whole name.
