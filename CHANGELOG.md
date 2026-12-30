# Changelog

## 1.0.0

First release.

- `MsgPack.Document` reads, builds and changes whole messages: values by path, any kind of key, timestamps and other extensions,
  errors with the place and the reason, files, and many messages one after the other. What a change does not touch keeps its bytes.
- `MsgPack` goes through a message event by event without a heap, however the input is cut, and writes the shortest form.
- Limits on size, depth and number of values hold before the announced data arrives.
