.PHONY: setup test simulate start clean

setup:
	python3 -m venv .venv && .venv/bin/pip install -r requirements-dev.txt

test:
	.venv/bin/python -m pytest

simulate:
	.venv/bin/python scripts/simulate.py

start:
	func start

clean:
	rm -rf .venv out .pytest_cache
