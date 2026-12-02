# Issue #261 — init

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/261 |
| Branch | `docs/261-make-readme-short-landing-page` |
| Owner | kbajpai |
| Updated | 2026-12-01 |

## Where this stands

Branch `docs/261-make-readme-short-landing-page` cut off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7`. Nothing is open; the next step is `/codeo:plan`, run in this issue's own container. #259 is in flight on `fix/259-doctor-s-containers-check-cannot`; it may touch the README's `containers` and Troubleshooting text, which this issue moves, so `/codeo:plan` should check the overlap.

## Questions

None.

## Outcome

| | |
|---|---|
| Issue | https://github.com/kbajpai/codeo/issues/261 — Make the README a short landing page and move Troubleshooting and Configuration to docs/ |
| State | open · labels `documentation`, `priority: medium` |
| Branch | `docs/261-make-readme-short-landing-page` off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7` |
| Board | Ready → In progress |

**Problem.** The README is 794 lines with 13 sections, and several paragraphs run over 1,000 characters. Make it a short, attractive landing page: a tagline and badges, a Mermaid diagram of the six steps, one install command and a 6-line quick start, and links into `docs/`. Troubleshooting and Configuration move to `docs/`, with collapsible sections for long lists. Every inbound anchor keeps working, the new `codeo update` output from #260 is shown, and nothing about behaviour changes.

**Acceptance criteria** — verbatim from the issue, unchecked:
- [ ] The README is under about 200 lines.
- [ ] Every link and anchor the repo and its docs use still resolves, checked by a link check.
- [ ] The diagram renders on GitHub.
- [ ] The moved sections are complete under `docs/`.

**Out of scope.** Rewriting the content of the moved docs.

**Open at intake.** None. (Which README sections stay and what the diagram shows is `/codeo:plan`'s design. #260's `update` output has not landed yet; the README should show whatever `codeo update` prints when this ships.)

## Log

- 2026-12-01 — initialized: branch `docs/261-make-readme-short-landing-page` off `main` at `91240f96ec673f35331f3c3a67d016e929b3f1b7` · cost: unavailable
