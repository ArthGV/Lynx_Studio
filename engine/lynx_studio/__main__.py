"""One request as JSON on stdin, one reply as JSON on stdout: `python -m lynx_studio`."""

import json
import sys

from lynx_studio.preview import Request, preview


def main() -> None:
    request = Request(**json.load(sys.stdin.buffer))
    sys.stdout.buffer.write(json.dumps(preview(request), ensure_ascii=False).encode())


if __name__ == "__main__":
    main()
