.PHONY: setup check check-engine check-app language contract build run

PYTHON = engine/.venv/bin/python

setup:
	uv venv --python 3.13 engine/.venv
	uv pip install -p engine/.venv -e "engine[dev]"

check: check-engine check-app

check-engine:
	cd engine && .venv/bin/ruff check . && .venv/bin/ruff format --check .
	cd engine && .venv/bin/mypy lynx_studio
	cd engine && .venv/bin/python -m pytest -q

check-app:
	cd app && swift test

# Refresh the editor's syntax after moving to a new Lynx version.
language:
	$(PYTHON) -m lynx_studio.language

# Rewrite the replies the app is tested against, after an intended change.
contract:
	cd engine && UPDATE_CONTRACT=1 .venv/bin/python -m pytest -q tests/test_contract.py

build:
	scripts/build-app.sh

run: build
	open "build/Lynx Studio.app"
