"""Run a live script and report its result, without touching the project.

The reply holds what to draw (`view`), whether applying would change the file
(`changed`), what `>>` printed, the text to save (`output`) and any error.
"""

import contextlib
import io
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from lynx.core import files
from lynx.core.lexer import tokenize
from lynx.errors.errors import LynxError
from lynx.main import run
from lynx.runtime.environment import Environment
from lynx.types.base_type import Type
from lynx.types.simple_type import Text

from lynx_studio.describe import describe


@dataclass(frozen=True)
class Request:
    file: str  # the open data file, relative to the working folder
    name: str  # the variable that holds its data
    source: str  # the whole program, `read` line included


def preview(request: Request) -> dict[str, Any]:
    printed = io.StringIO()
    try:
        refuse_write(request.source)
        before = files.read(request.file)
        with contextlib.redirect_stdout(printed):
            after = run_script(request)
    except LynxError as error:
        return reply(printed=printed.getvalue(), error=error)

    suffix = Path(request.file).suffix
    view = describe(before, after)
    try:
        output = to_text(after, suffix)
    except LynxError as error:
        return reply(view=view, changed=True, printed=printed.getvalue(), error=error)
    changed = output != to_text(before, suffix)
    return reply(view=view, changed=changed, printed=printed.getvalue(), output=output)


def refuse_write(source: str) -> None:
    """A live script reruns while it is being typed, so it must never save a file."""
    for token in tokenize(source):
        if token.type == "WRITE":
            raise LynxError("'write' is not available here, use Apply to save", token.line)


def run_script(request: Request) -> Type:
    env = Environment()
    run(request.source, env)
    result = env.get(request.name)
    if not isinstance(result, Type):
        raise LynxError(f"'{request.name}' must hold data, not a function")
    return result


def to_text(value: Type, suffix: str) -> str:
    """The exact text Lynx would save. Lynx only writes to files, so let it write a temporary one."""
    with tempfile.TemporaryDirectory() as folder:
        path = Path(folder) / f"result{suffix}"
        files.write(value, Text(str(path)))
        return path.read_bytes().decode("utf-8")


def reply(
    view: dict[str, Any] | None = None,
    changed: bool = False,
    printed: str = "",
    output: str | None = None,
    error: LynxError | None = None,
) -> dict[str, Any]:
    return {
        "view": view,
        "changed": changed,
        "printed": printed,
        "output": output,
        "error": error and {"kind": error.kind, "line": error.line, "message": error.message},
    }
