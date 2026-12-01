# Third-party code in TIF

## rtxlib

- What: general-purpose GMod utility library by bladew0rks (https://github.com/bladew0rks/rtxlib), bundled unmodified
  at addon/lua/tif/vendor/rtxlib/ (upstream commit e9d5065, rtxlib.VERSION 9). Loaded first by tif_init.lua; its
  version guard means a newer copy from another addon wins and an older one never overwrites it.
- Used by TIF: rtxlib.task (background foley preload, cl_foley.lua).
- To update: copy lua/rtxlib/*.lua from a newer checkout over the vendor folder, keep it unmodified.
- The Workshop upload doesn't carry this file (addon.json ignores *.md): credit rtxlib and its MIT license on the
  Workshop page.

```
MIT License

Copyright (c) 2026 bladew0rks

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
