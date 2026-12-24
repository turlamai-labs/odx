# odx — ODX diagnostic database reading in pure Racket

**English** · [中文](README.zh-CN.md)

`odx` is the family ODX package: the diagnostic database format layer
(ISO 22901 ODX 2.x) shared by the family's ECU tools — the workbench
and the flasher — so both read vehicle diagnostic descriptions the same
way.

Currently shipped:

- **`odx` (single entry)** — `read-odx` / `read-odx-bytes` walk the
  honest subset: `DIAG-LAYER-CONTAINER` with `BASE-VARIANTS` /
  `ECU-VARIANTS`, each layer's `DIAG-COMMS` / `DIAG-SERVICE` entries
  (short name, request/response refs, semantic), and the `REQUESTS` /
  `RESPONSES` definitions with their `PARAMS` (semantic, byte
  position, bit length; `CODED-CONST` answers its fixed value,
  `VALUE`/`RESERVED` params stay dynamic).
- **The encoding face** — `odx-service-request` lays out a service's
  static request bytes (coded constants big-endian across their byte
  spans; dynamic params answer `0x00` placeholders and report their
  byte positions, so a console can highlight what to fill).
  `odx-layer-services*` lists a layer's services for UIs and agents.
- **Unread accounting** — everything else in the file (COMPARAM-SPEC,
  data dictionaries, state charts, functional classes) is counted with
  a first sample on the db: never silently dropped.

Neutral surface rules (the family discipline):

- Errors raise `exn:fail:contract?` argument errors at the package
  boundary; products wrap them into their own stable keys.
- No product, UI, or transport concepts live here — only the format.

## Install

```sh
raco pkg install git+https://github.com/turlamai-labs/odx.git
```

## License

AGPL-3.0 (see [LICENSE](LICENSE)).
