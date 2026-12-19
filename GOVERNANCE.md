# Governance

Toque is a small project with one owner. This page says who decides what, so contributors know what to
expect.

## Roles

- **Owner** (@jotage0410). Sets the direction and the [roadmap](ROADMAP.md), has the final word on any
  decision, holds the release keys (Apple Developer ID, Sparkle) and publishes releases.
- **Maintainers.** Review and merge pull requests, triage issues and keep CI green. Listed in
  [CODEOWNERS](.github/CODEOWNERS) for the areas they look after. Today the owner is the only maintainer.
- **Contributors.** Everyone who opens an issue, reviews, writes code, docs or themes. No permission
  needed: see [CONTRIBUTING.md](CONTRIBUTING.md).

## How decisions are made

- **Small changes** (fixes, docs, a widget option, a theme) are decided in the pull request. One
  maintainer's approval and a green CI are enough to merge.
- **Larger changes** (a file format, a new kind of extension, anything in the roadmap's open decisions,
  removing a feature people use) start as an issue labelled `rfc`: the problem, the proposal, the
  alternatives. Anyone can comment; after at least a week, the owner decides and writes the decision and
  the reason in the issue.
- **Disagreements** are settled by discussion first. If there is no agreement, the owner decides.
- **Releases** are cut by the owner ([releasing](docs/releasing.md)).
- **Security reports** are handled privately by the owner and the maintainers ([SECURITY.md](SECURITY.md)).

## Becoming a maintainer

Maintainers are invited, usually after several months of steady, careful contributions: good pull
requests, helpful reviews, patient answers in issues. A maintainer proposes the name, the owner decides.
New maintainers start with triage rights and get write access after a few months. Signing keys stay
with the owner.

Maintainers who are inactive for six months move to an emeritus list and can come back at any time.

## Conduct

Everyone follows the [Code of Conduct](CODE_OF_CONDUCT.md). Maintainers enforce it; the owner handles
reports about maintainers.

## Changing this document

Through a pull request labelled `rfc`, decided by the owner.
