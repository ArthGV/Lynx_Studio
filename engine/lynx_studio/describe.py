"""Describe a value as plain data the app can draw, marking what changed from an earlier value.

Simple values become `{"type", "text"}` cells. Two cells are equal when both match,
which is also when Lynx saves them identically.
"""

from collections import Counter
from collections.abc import Callable, Iterator
from enum import StrEnum
from typing import Any

from lynx.types import Array, Boolean, Graph, Map, Table, Text, Void
from lynx.types.base_type import Type
from lynx.utils.keys import value_from_key

from lynx_studio.summary import column_type, summarise

ROW_LIMIT = 5000  # rows sent to the app; `total` and the saved text always cover everything

View = dict[str, Any]
Cell = dict[str, str]
Row = tuple[tuple[str, str], ...]


class Change(StrEnum):
    SAME = "same"
    ADDED = "added"
    REMOVED = "removed"
    CHANGED = "changed"


def describe(before: Type, after: Type) -> View:
    if type(before) is not type(after):
        before = after  # nothing to compare: show the new value unmarked
    describer = DESCRIBERS.get(type(after), describe_simple)
    return {"type": after.type_name(), **describer(before, after)}


def describe_simple(_before: Type, after: Type) -> View:
    return {"value": cell(after)}


def describe_table(before: Table, after: Table) -> View:
    shared = [name for name in after.columns if name in before.columns]
    if not shared:
        before = after
        shared = list(after.columns)
    removed = [name for name in before.columns if name not in after.columns]
    names = [*after.columns, *removed]

    old_rows, new_rows = table_rows(before, names), table_rows(after, names)
    compared = [names.index(name) for name in shared]

    def key(row: Row) -> Row:
        return tuple(row[i] for i in compared)

    rows = [
        {"change": change, "cells": row_cells(row, old, compared)} for change, row, old in diff(old_rows, new_rows, key)
    ]
    return {
        "total": len(new_rows),
        "hidden": max(0, len(rows) - ROW_LIMIT),
        "columns": [describe_column(name, before, after) for name in names],
        "rows": rows[:ROW_LIMIT],
    }


def describe_column(name: str, before: Table, after: Table) -> View:
    if name not in after.columns:
        change, values = Change.REMOVED, before.columns[name]
    else:
        change = Change.SAME if name in before.columns else Change.ADDED
        values = after.columns[name]
    return {"name": name, "type": column_type(values), "change": change, "summary": summarise(values)}


def describe_array(before: Array, after: Array) -> View:
    old: list[Row] = [(cell_key(item),) for item in before.value]
    new: list[Row] = [(cell_key(item),) for item in after.value]
    items = [{"change": change, "cells": row_cells(row, was, [0])} for change, row, was in diff(old, new, tuple)]
    return {"total": len(new), "hidden": max(0, len(items) - ROW_LIMIT), "items": items[:ROW_LIMIT]}


def describe_graph(before: Graph, after: Graph) -> View:
    nodes = [{"id": node, **marks} for node, marks in compare(before.nodes, after.nodes)]
    edges = [{"from": ends[0], "to": ends[1], **marks} for ends, marks in compare(before.edges, after.edges)]
    return {"nodes": nodes, "edges": edges}


def describe_map(before: Map, after: Map) -> View:
    return {"entries": describe_entries(children(before) or {}, children(after) or {})}


def describe_entries(before: dict[str, Type], after: dict[str, Type]) -> list[View]:
    entries = []
    for key, marks in compare(before, after):
        value = after[key] if key in after else before[key]
        inner = children(value)
        if inner is None:
            entries.append({"key": key, **marks, "entries": None})
            continue
        # A branch marks its own entries; the branch itself is only ever new or gone.
        old = inner if key not in after else children(before[key]) or {} if key in before else {}
        whole = marks["change"] if marks["change"] in (Change.ADDED, Change.REMOVED) else Change.SAME
        nested = describe_entries(old, inner)
        entries.append({"key": key, "value": cell(value), "old": None, "change": whole, "entries": nested})
    return entries


def children(value: Type) -> dict[str, Type] | None:
    """What a map draws as a branch: nested maps, and lists that hold more than simple values."""
    if isinstance(value, Map):
        return {cell(value_from_key(raw))["text"]: item for raw, item in value.value.items()}
    if isinstance(value, Array) and any(isinstance(item, (Map, Array)) for item in value.value):
        return {str(i): item for i, item in enumerate(value.value)}
    return None


DESCRIBERS: dict[type[Type], Callable[[Any, Any], View]] = {
    Table: describe_table,
    Array: describe_array,
    Graph: describe_graph,
    Map: describe_map,
}


def compare[K](before: dict[K, Type], after: dict[K, Type]) -> Iterator[tuple[K, View]]:
    """Every key of both sides, with its value, its old text when it changed, and the change."""
    for key, value in after.items():
        old = None
        change = Change.SAME
        if key not in before:
            change = Change.ADDED
        elif cell(before[key]) != cell(value):
            change, old = Change.CHANGED, cell(before[key])["text"]
        yield key, {"value": cell(value), "old": old, "change": change}
    for key, value in before.items():
        if key not in after:
            yield key, {"value": cell(value), "old": None, "change": Change.REMOVED}


def diff(before: list[Row], after: list[Row], key: Callable[[Row], Row]) -> Iterator[tuple[Change, Row, Row | None]]:
    """Pair up rows in linear time, yielding (change, row, old row when it changed)."""
    old_keys, new_keys = [key(row) for row in before], [key(row) for row in after]
    missing = Counter(old_keys) - Counter(new_keys)
    if missing and len(before) == len(after):
        # Same number of rows: read it as edits made in place.
        for old, new, old_key, new_key in zip(before, after, old_keys, new_keys, strict=True):
            yield (Change.SAME, new, None) if old_key == new_key else (Change.CHANGED, new, old)
        return

    extra = Counter(new_keys) - Counter(old_keys)
    is_removed = mark_last(old_keys, missing)
    is_added = mark_last(new_keys, extra)
    position = 0
    for row, added in zip(after, is_added, strict=True):
        while position < len(before) and is_removed[position]:
            yield Change.REMOVED, before[position], None
            position += 1
        if not added:
            position += 1
        yield Change.ADDED if added else Change.SAME, row, None
    for old, removed in zip(before[position:], is_removed[position:], strict=True):
        if removed:
            yield Change.REMOVED, old, None


def mark_last(keys: list[Row], counts: Counter[Row]) -> list[bool]:
    """Flag the last `counts[key]` occurrences of each key."""
    left = counts.copy()
    flags = []
    for key in reversed(keys):
        flags.append(left[key] > 0)
        left[key] -= 1
    return flags[::-1]


def table_rows(table: Table, names: list[str]) -> list[Row]:
    blank = cell_key(Void())
    columns = [
        [cell_key(value) for value in table.columns[name]] if name in table.columns else [blank] * table.nrows
        for name in names
    ]
    return list(zip(*columns, strict=True))


def row_cells(row: Row, old: Row | None, compared: list[int]) -> list[dict[str, str | None]]:
    return [
        {"type": kind, "text": text, "old": old[i][1] if old and i in compared and old[i] != row[i] else None}
        for i, (kind, text) in enumerate(row)
    ]


def cell(value: Type) -> Cell:
    kind, text = cell_key(value)
    return {"type": kind, "text": text}


def cell_key(value: Type) -> tuple[str, str]:
    if isinstance(value, Text):
        return value.type_name(), value.value
    if isinstance(value, Boolean):
        return value.type_name(), "true" if value.value else "false"
    return value.type_name(), str(value)
