# Security

## Report a problem

Use [private vulnerability reporting](https://github.com/harshaanNihal/lazynotch/security/advisories/new). Do not open a public issue or pull request for a security problem.

Say what an attacker can do, the steps to reproduce it, your macOS version and the commit you built. Do not include real tokens, private paths or session content.

This is a small open source project, so there is no promised response time.

## Supported versions

Only the latest version on the `planner` branch is supported. There is no self-update: pull and build again. There is no update check unless you switch on **Tell me about new versions**, which only asks GitHub for the latest release number.

## In scope

- Agent permission requests: anything that approves or answers one without you, or shows you something different from what you are approving, including a wrong risk label.
- The local Unix socket the app owns, and who can use it.
- The hook scripts, and the installers that write hooks into agents' config files.
- Credentials: Keychain logins and API keys used by opt-in features (such as Claude live quota and Devin Cloud), and the Codex login file read for Codex live quota.
- Data leaving your Mac that [the privacy page](https://harshaannihal.github.io/lazynotch/docs/privacy.html) does not list, or before you turned the feature on.

## Out of scope

- What a program already running as your user can do by design, such as sending signals or calling lazyNotch's tools while **Agent tools** is on. Report it if it can approve a request or reach a credential.
- Problems in the agents themselves (Claude Code, Codex, Devin). Report those to their makers.
