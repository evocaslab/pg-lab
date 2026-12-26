# Contributing

This is a hobby project without guaranteed answer times.

**A lesson did not show what it claims?** Open an issue with the whole output, your operating system and the output of
`docker version`.

**A change:** run `tests/test.sh`, the lesson you touched (`./pg-lab run <number>`) and `uvx prek run --all-files`
([uv](https://docs.astral.sh/uv/) provides `uvx`), then open a pull request. The rules for code and for a new lesson are
in [AGENTS.md](AGENTS.md); they hold for people too.

**An idea for a lesson** is welcome as an issue first. A good one is a failure that developers meet, that shows itself
within a minute on a laptop, and that has a fix a script can check.
