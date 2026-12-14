# dotfiles

Personal configuration files managed with **GNU Stow**.

## Requirements

- Bash, OpenSSH, GNU Stow, and awk
- Git 2.37+
- Neovim 0.12+ (optional)
- Node.js and `npx` for Markdown Preview (optional)
- ripgrep (`rg`) for Telescope text search (optional)
- GitHub CLI (`gh`) for HTTPS authentication (`gh auth login -p https && gh auth setup-git`)
- Bitwarden SSH Agent (optional, for SSH authentication and remote agent forwarding via `~/.bitwarden-ssh-agent.sock`)

## Bootstrap

1. **Install GNU Stow**
   ```sh
   # macOS
   brew install stow

   # Debian/Ubuntu
   sudo apt install stow
   ```

2. **Clone and Install**
   ```sh
   git clone https://github.com/zouzonghua/dotfiles.git ~/personal/dotfiles
   cd ~/personal/dotfiles
   make dry-run  # Check conflicts without changing HOME
   make install  # Fail safely on conflicts
   ```

Installation fails safely when a managed path conflicts. Resolve the reported path explicitly, then rerun the command.

## Usage

```sh
make dry-run
make install
make tmux
make test
make uninstall
```

## Documentation

- For module mapping and architecture details, refer to [AGENTS.md](./AGENTS.md).
- For Neovim shortcuts and usage, refer to [nvim/README.md](./nvim/README.md).
