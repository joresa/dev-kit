# Contributing to dev-kit

Thanks for helping. This repository **is** the kit: what you change here is what projects
receive, so the rules below are the same ones the kit asks of the projects it is installed in.

## Before you start

- **Issue first.** Every change starts from an issue, so the problem and its acceptance criteria
  are agreed before code is written. Comment on the issue you want to take; open one if none fits.
- Read [docs/PACK_AUTHORING.md](docs/PACK_AUTHORING.md) before adding or changing a pack, and
  [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) before changing `bin/kit`.

## What you need

bash 4 or newer, git, jq and Node 18 or newer. shellcheck is optional locally, but CI always runs
it, so install it if you touch a shell script. macOS ships bash 3.2:
`brew install bash jq shellcheck coreutils`.

## Making the change

- **One issue, one branch, one pull request.** Name the branch `<type>/<issue>-<slug>`, for
  example `fix/8-bash-version-guard`, and write `Closes #<issue>` in the pull request.
- **Nothing private.** This repository is public: no product names, people, emails, hostnames,
  domains, GitHub Project, field or option IDs, issue or ADR numbers from another project, and no
  incident stories. Explain a rule with one line of *why* instead of the story behind it.
- **Stack-neutral** outside `stack-*` packs: packs call `make check`, `make test` and `make e2e`,
  never a framework, so one pack works for every stack.
- **No dependencies in the tooling.** `bin/kit` uses bash 4, git and jq. Pack scripts use bash or
  the Node standard library, so a project can run them without installing anything.
- **Tests.** Add a test to `tests/run.sh` for every `bin/kit` behaviour you change, and a
  `node:test` suite for every pack script.
- **Version and changelog.** If a project receives something different after your change, bump
  `VERSION` and add a `CHANGELOG.md` entry. A change to this repository only (its CI, its docs for
  contributors) needs neither.

- **Changelog headings.** Add your version as a new heading above the last one, marked
  `unreleased`. Never edit the heading below it: `tests/run.sh` fails when a version is missing.

## Before you open the pull request

1. Run `bash tests/run.sh`. It must pass. CI runs it on Linux and macOS, and both must be green
   before a pull request can be merged.
2. Review your own branch diff (`git diff main...HEAD`), with `/code-review` or another reviewer if
   you have one, and write the result in the pull request: each finding, and whether you fixed it
   or why you left it. A recorded review is what lets the maintainer trust the parts they skim.
3. Fill in the pull request template.

## What happens next

- **Your first CI run waits for the maintainer.** GitHub holds workflow runs from a first-time
  contributor until the maintainer approves them, so a pull request showing no checks for a while
  is normal.
- **CI does not run on a pull request with merge conflicts.** Rebase on `main` and the run starts.
  The branch must also be up to date with `main` before it can be merged.
- **The private-term scan is partial on forks.** `tests/run.sh` always scans for emails and GitHub
  Project IDs. The maintainer's list of extra private terms comes from a repository secret, and
  GitHub does not pass secrets to pull requests from forks, so that part does not run there. The
  maintainer reads the diff of every fork pull request for private terms before merging.
- Pull requests are squash-merged, so the pull request title becomes the commit message: write it
  as `<type>: <what changed>`.

## Making a release (maintainer)

Projects that run `make kit-update` get the latest release, so a change reaches them only when it
is released. Both steps work from a browser.

1. Merge a pull request that replaces `unreleased` with the date in `CHANGELOG.md`.
2. On GitHub, open **Releases → Draft a new release**, create the tag `v` + the content of
   `VERSION` (for example `v0.12.0`) on `main`, paste that version's changelog notes and publish.
