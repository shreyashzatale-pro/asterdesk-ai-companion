# Publish this source to GitHub

1. Unzip the source archive. Open the extracted AsterDesk-GitHub folder, which contains README.md and Install.command.
2. Review the included MIT LICENSE, docs/LICENSING.md, privacy notes and validation limitations.
3. In GitHub, create an empty repository named `asterdesk-ai-companion`. Select Public for an open-source release. Do not auto-create a README if pushing this tree with Git.
4. In Terminal, change to the extracted folder and run:

```bash
git init
git add .
git commit -m "Initial AsterDesk 5.4 source release"
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/asterdesk-ai-companion.git
git push -u origin main
```

Replace YOUR_USERNAME with your own GitHub account. Authenticate using GitHub's normal sign-in workflow. Do not put a personal access token into the remote URL, files, or chat.

You can instead use GitHub's **Add file → Upload files** and drag the contents of the extracted folder, preserving subfolders. Command-line Git is preferred because it includes hidden configuration files and preserves executable bits. Upload source files, not the outer archive. Check the repository's Actions tab for portable test results.

The SDKs, AI model weights, APK signing keys, app preferences, personal conversations and generated binaries must not be committed.

## One-step publishing with GitHub CLI

If GitHub CLI (`gh`) is installed, authenticate using `gh auth login`, then run the following from the extracted source directory instead of manually creating a repository:

```bash
git init -b main
git add .
git commit -m "Initial AsterDesk 5.4 MIT-licensed release"
gh repo create asterdesk-ai-companion --public --source=. --remote=origin --push
```

If this repository name already exists, stop and review that repository rather than overwriting it. The commands require a configured Git author and an authenticated GitHub account.
