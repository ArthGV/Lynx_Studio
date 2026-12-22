# 1. A repo separate from Lynx

The Studio and the language change at different speeds and need different tools. The Studio depends on Lynx
like any other user of it, pinned to one commit by URL, because the name `lynx` on PyPI belongs to someone else's package.

Consequence: moving to a newer Lynx is a deliberate change, checked by the contract and syntax tests.
