# MessagePack: what remains

- [ ] Compare the text of the specification with the library once more, line by line, also the timestamp type.
- [ ] Check on Linux x86-64. 1.0.0 was checked on macOS arm64.
- [ ] STOPGAP: the path steps, `Quote` and the sentences of `Explain` are copies of those in `@oberon/cbor` and `@oberon/json`. They belong
      in one package.
- [ ] A file of many messages, as `CBOR.Sequence` has for CBOR.
- [ ] A readable text form of a message for logs, as `Diagnose` of `CBOR.Document`.
- [ ] A form with sorted keys, if a protocol that signs messages needs it.
- [ ] Say that `src` and `dst` of a writer are the same array: today this is only forbidden in the comment.
