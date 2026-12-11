# {{PROJECT_NAME}}

<!-- One paragraph: what this project is, who it is for and what state it is in. -->

## Run it

| Command | What it does |
|---|---|
| `make check` | Lint and typecheck: before every commit |
| `make test` | Unit and integration tests: before every pull request |
| `make e2e` | End-to-end tests |
| `make services-up` / `make services-down` | Start and stop what the app depends on locally |
| `make dev` | Run the app for development |
| `make help` | Every other target |

Configuration: copy `.env.example` to `.env` and fill it in.

## How work happens here

- Rules and the issue lifecycle, for people and AI agents alike: [CLAUDE.md](CLAUDE.md).
- Every change starts from an issue and lands through a pull request:
  [issues](https://github.com/{{GITHUB_REPO}}/issues).
- Architecture decisions: `docs/architecture/`. Project hub: `docs/hub/`. Each exists when the
  pack that owns it is installed.
- Reporting a vulnerability: [SECURITY.md](SECURITY.md).
