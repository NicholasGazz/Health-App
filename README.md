# Cairn

An iPhone app that shows Apple Health data more clearly, finds small and long trends, and explains each number against published guidelines. It is a personal project, not a medical device, and not connected with Apple.

- Health data stays on the phone. There is no account, server or tracking.
- Everything in this repository uses made-up sample data. **Never commit an Apple Health export, a backup or a screenshot of real readings.**

| Folder | What is in it |
|---|---|
| `App` | The app, its widget, and tests that need an iPhone simulator |
| `Packages/HealthCore` | All calculations, guidelines and explanations, with their tests |
| `phase0` | A small app that tests whether your signer keeps Apple Health access |
| `docs` | [Installing](docs/INSTALL.md), [methods](docs/phase1/methods.md), [guidelines](docs/phase1/guidelines.md) and [coverage](docs/phase1/coverage.md) |

GitHub builds the app on a Mac each time the code changes, but only while this repository is public.
