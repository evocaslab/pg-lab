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
