# pg-lab brand

A light kit: [brand/brand.yaml](brand/brand.yaml) holds the name, the tagline, the colour and the letters of the mark,
and [brandforge](https://github.com/evocaslab/brandforge) draws the rest into `brand/generated/`.

- Name: `pg-lab`, lower case, with the hyphen.
- Tagline: Watch PostgreSQL fail, then fix it.
- Colour: `#1F6F5C`. Letters of the mark: `pg`.

To change it, edit `brand/brand.yaml`, then run `brandforge build .` and `brandforge check . --strict`, and commit
`brand/generated/`. Do not edit the generated files.

The artwork and the name are not covered by the MIT licence of the code
([brand/legal/all-rights-reserved.txt](brand/legal/all-rights-reserved.txt)). pg-lab is not affiliated with the
PostgreSQL project.
