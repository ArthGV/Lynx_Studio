"""Statistics for one table column, computed here because the app may only hold its first rows."""

from collections import Counter
from typing import Any

from lynx.types import Number, Text, Void
from lynx.types.base_type import Type

MAX_BARS = 6  # most frequent values shown
NUMBER_BINS = 4  # ranges a number column is split into
DECIMALS = 2
MIXED = "Mixed"

Bar = dict[str, str | int]


def column_type(values: list[Type]) -> str:
    """The type every filled cell shares, `Mixed` when they differ."""
    kinds = {value.type_name() for value in values if not isinstance(value, Void)}
    if not kinds:
        return Void().type_name()
    return kinds.pop() if len(kinds) == 1 else MIXED


def summarise(values: list[Type]) -> dict[str, Any]:
    filled = [value for value in values if not isinstance(value, Void)]
    facts = {"Rows": str(len(values)), "Distinct": str(len({label(value) for value in filled}))}
    if len(filled) < len(values):
        facts["Empty"] = str(len(values) - len(filled))

    numbers = [value.value for value in filled if isinstance(value, Number)]
    if numbers and len(numbers) == len(filled):
        facts |= {
            "Lowest": short(min(numbers)),
            "Highest": short(max(numbers)),
            "Average": short(sum(numbers) / len(numbers)),
        }
        bars = number_bars(numbers)
    else:
        bars = value_bars([label(value) for value in filled])
    return {"facts": [{"label": name, "value": value} for name, value in facts.items()], "bars": bars}


def number_bars(numbers: list[float]) -> list[Bar]:
    low, high = min(numbers), max(numbers)
    if low == high:
        return []
    size = (high - low) / NUMBER_BINS
    counts = Counter(min(int((number - low) / size), NUMBER_BINS - 1) for number in numbers)
    return [
        {"label": f"{short(low + i * size)} to {short(low + (i + 1) * size)}", "count": counts[i]}
        for i in range(NUMBER_BINS)
    ]


def value_bars(labels: list[str]) -> list[Bar]:
    counts = Counter(labels)
    if len(counts) == len(labels):  # every value is unique: bars would say nothing
        return []
    return [{"label": name, "count": count} for name, count in counts.most_common(MAX_BARS)]


def label(value: Type) -> str:
    return value.value if isinstance(value, Text) else str(value)


def short(number: float) -> str:
    return str(Number(round(number, DECIMALS)))
