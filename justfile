# List all recipes
[private]
default:
    just --list

# The gate: the three checks AGENTS.md wants before a change lands
[group('quality')]
q-check:
    tests/test.sh
    ./pg-lab run all
    uvx prek run --all-files

# Static security scan with ommascan (built-in rules), fails on a high finding. Needs ommascan installed.
[group('quality')]
q-scan:
    ommascan scan static . --fail-on high
