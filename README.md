# dotgithub

This repository contains reusable `.github` directory files and automation scripts for use across Premise Health projects. It is designed to help teams quickly set up best-practice GitHub workflows, templates, and team directories.



## Contents

- `.github/` — Example directory for copying into other projects, including:
  - `workflows/` — GitHub Actions workflows (**TODO: add example workflows**)
  - `ISSUE_TEMPLATE/` — Issue templates (**TODO: add templates**)
  - `PULL_REQUEST_TEMPLATE.md` — Pull request template (**TODO: add template**)
  - `CODEOWNERS`, `FUNDING.yml`, `dependabot.yml`, etc. (**TODO: add these files**)
  - `copilot-instructions.md` — Copilot/AI usage and prompt instructions (**TODO: generate this file**)
  - `code-style.md` — Project code style and conventions (**TODO: generate this file**)
- `premise-members.md` — Auto-generated directory of key developers, IT, and security contacts, with roles and emails, for use by humans and AI (Copilot) in project collaboration, code review, and escalation.
- `scripts/premise-members.ps1` — PowerShell script to generate/update `premise-members.md` from Microsoft 365 directory data.
- `.gitignore` — Ignores generated and local files.

## PowerShell Dependencies

To run the `premise-members.ps1` script, you need:

- PowerShell 7+ (recommended)
- The Microsoft.Graph PowerShell module

Install the module (if not already):

```powershell
Install-Module Microsoft.Graph -Scope CurrentUser
```

You must have permission to read users from your Microsoft 365/Azure AD tenant. The script will prompt for authentication if needed.

## Usage

1. **Copy** the `.github` directory or any templates you need into your project.
2. **Run** the `scripts/premise-members.ps1` script (requires Microsoft.Graph PowerShell module and appropriate permissions) to generate or update `premise-members.md`.
3. **Reference** `premise-members.md` for team contacts, code review suggestions, and escalation paths. Copilot and other AI tools can use this file for context.

## Maintenance

- Keep `premise-members.md` up to date by running the script regularly or after org changes.
- Update templates and workflows as best practices evolve.

## License

This repository is for internal use by Premise Health teams.
