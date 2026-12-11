# Lar Awake

The product spec is `docs/SPEC.md`; keep it in step with behaviour changes.

- Lightness comes first: native AppKit, no Dock icon (`LSUIElement`), nothing running while it's off. Every new
  dependency or framework needs a reason in the PR.
- Brand: part of the Lar family. The mark, colours and app icons come from `lar-brand` (`tools/build.mjs`);
  never draw brand assets by hand here.
- This repo is public: nothing secret, no signing material, no personal paths.
- Conventional commits (scopes: `app`, `helper`, `ci`, `icon`, `docs`). Never push `main`; the user merges every PR.
