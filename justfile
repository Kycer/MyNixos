set default-list
set shell := ["bash", "-euo", "pipefail", "-c"]

host := env("NIXOS_HOST", `uname -n`)
flake := env("NIXOS_FLAKE", home_directory() / ".nixos")

# 暂存本地改动、拉取远程配置，再恢复本地改动。
pull:
    #!/usr/bin/env bash
    set -Eeuo pipefail

    repo="{{ flake }}"
    nvim_repo="$repo/home/programs/nvim/config"
    stashed=false
    hardware_files=()
    hardware_backups=()

    if ((EUID == 0)); then
      echo "错误：请使用配置仓库所属的普通用户运行 pull。" >&2
      exit 1
    fi

    git -C "$repo" rev-parse --is-inside-work-tree >/dev/null

    if git -C "$nvim_repo" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
      if [[ -n "$(git -C "$nvim_repo" status --porcelain --untracked-files=normal)" ]]; then
        echo "错误：nvim 子模块存在未提交改动；请先提交或暂存，再运行 pull。" >&2
        exit 1
      fi

      pinned="$(git -C "$repo" rev-parse HEAD:home/programs/nvim/config 2>/dev/null || true)"
      checked_out="$(git -C "$nvim_repo" rev-parse HEAD)"
      if [[ -n "$pinned" && "$checked_out" != "$pinned" ]]; then
        echo "错误：nvim 子模块提交尚未记录到 MyNixos；请先提交 submodule 指针。" >&2
        exit 1
      fi
    fi

    restore_stash() {
      if [[ "$stashed" == true ]]; then
        stashed=false
        echo "==> 恢复拉取前的本地改动"
        git -C "$repo" stash pop --index
      fi
    }

    restore_hardware() {
      local index
      for index in "${!hardware_files[@]}"; do
        if [[ ! -e "${hardware_files[$index]}" ]]; then
          cp -- "${hardware_backups[$index]}" "${hardware_files[$index]}" || {
            echo "错误：硬件配置备份保留在 ${hardware_backups[$index]}" >&2
            return 1
          }
        fi
        rm -- "${hardware_backups[$index]}"
      done
      hardware_files=()
      hardware_backups=()
    }

    restore_on_exit() {
      local status=$?
      restore_stash || status=$?
      restore_hardware || status=$?
      exit "$status"
    }

    trap restore_on_exit EXIT

    # The first pull that stops tracking these files can delete them.
    # Keep backups outside the checkout so stash cannot capture them.
    for hardware_file in "$repo"/hosts/*/hardware-configuration.nix; do
      [[ -f "$hardware_file" ]] || continue
      hardware_backup="$(mktemp)"
      cp -- "$hardware_file" "$hardware_backup"
      hardware_files+=("$hardware_file")
      hardware_backups+=("$hardware_backup")
    done

    if [[ -n "$(git -C "$repo" status --porcelain --untracked-files=normal)" ]]; then
      echo "==> 暂存本地改动"
      git -C "$repo" stash push --include-untracked \
        --message "just pull: temporary local changes"
      stashed=true
    fi

    echo "==> 拉取远程配置"
    git -C "$repo" pull --ff-only

    echo "==> 同步子模块到当前配置固定的提交"
    git -C "$repo" submodule sync --recursive
    git -C "$repo" submodule update --init --recursive

    restore_stash
    restore_hardware
    trap - EXIT

# 将 nvim 切换到 main 并快进；之后需在 MyNixos 提交 submodule 指针。
nvim-pull:
    #!/usr/bin/env bash
    set -Eeuo pipefail

    repo="{{ flake }}"
    nvim_repo="$repo/home/programs/nvim/config"

    if ((EUID == 0)); then
      echo "错误：请使用配置仓库所属的普通用户运行 nvim-pull。" >&2
      exit 1
    fi

    git -C "$repo" submodule sync --recursive
    git -C "$repo" submodule update --init --recursive -- home/programs/nvim/config

    if [[ -n "$(git -C "$nvim_repo" status --porcelain --untracked-files=normal)" ]]; then
      echo "错误：nvim 仓库存在未提交改动，请先提交或暂存。" >&2
      exit 1
    fi

    branch="$(git -C "$nvim_repo" symbolic-ref --quiet --short HEAD || true)"
    if [[ -z "$branch" ]]; then
      head="$(git -C "$nvim_repo" rev-parse HEAD)"
      if git -C "$nvim_repo" show-ref --verify --quiet refs/heads/main; then
        main="$(git -C "$nvim_repo" rev-parse main)"
        if git -C "$nvim_repo" merge-base --is-ancestor "$head" "$main"; then
          git -C "$nvim_repo" switch main
        elif git -C "$nvim_repo" merge-base --is-ancestor "$main" "$head"; then
          git -C "$nvim_repo" branch --force main "$head"
          git -C "$nvim_repo" switch main
        else
          echo "错误：分离的 HEAD 与本地 main 已分叉，请在 nvim 仓库中手动处理。" >&2
          exit 1
        fi
      else
        git -C "$nvim_repo" switch --create main
      fi
    elif [[ "$branch" != "main" ]]; then
      echo "错误：nvim 当前位于分支 $branch；请先切换或合并到 main。" >&2
      exit 1
    fi

    git -C "$nvim_repo" pull --ff-only origin main
    echo
    echo "nvim 已更新。请检查后在 MyNixos 中记录新的 submodule 提交："
    echo "  git -C \"$repo\" add home/programs/nvim/config"
    echo "  git -C \"$repo\" commit -m 'chore(nvim): update config'"

# 同时查看 MyNixos 与独立 nvim 仓库的状态。
nvim-status:
    @git -C "{{ flake }}" status --short
    @git -C "{{ flake }}/home/programs/nvim/config" status --short --branch

# 只检查所选主机，不要求本地存在其他主机的硬件配置。
check:
    nix eval --raw "path:{{ flake }}#nixosConfigurations.{{ host }}.config.system.build.toplevel.drvPath"
    @echo

# 用临时硬件配置测试共享模块，不需要主机本地文件。
check-modules:
    nix build --no-link "path:{{ flake }}#checks.x86_64-linux.modules"

# 检查全部主机及模块测试，需要所有主机的硬件配置。
check-all:
    nix flake check "path:{{ flake }}"

# 构建当前主机配置，但不激活。
build:
    sudo nixos-rebuild build --flake "path:{{ flake }}#{{ host }}"

# 构建并立即激活当前主机配置。
switch:
    sudo nixos-rebuild switch --flake "path:{{ flake }}#{{ host }}"

# 临时激活配置，重启后恢复原来的启动配置。
test:
    sudo nixos-rebuild test --flake "path:{{ flake }}#{{ host }}"

# 构建配置，并设置为下次启动时使用。
boot:
    sudo nixos-rebuild boot --flake "path:{{ flake }}#{{ host }}"

# 更新 flake.lock；切换系统前应先检查更新内容并运行 check。
update:
    nix flake update --flake "path:{{ flake }}"

# 在当前项目创建可组合的开发环境，例如：j dev-init rust node。
dev-init +$languages:
    bash "{{ flake }}/scripts/dev-init.sh" "{{ flake }}" "$languages"

# 查看 NixOS 系统历史版本。
generations:
    sudo nix-env --profile /nix/var/nix/profiles/system --list-generations

# 回滚并激活上一个系统版本。
rollback:
    sudo nixos-rebuild switch --rollback

# 清理未被引用的 store 路径，包括退出 nix-shell -p 后留下的软件包。
clean-shell:
    sudo nix-collect-garbage

# 清理未被引用的路径，以及超过指定时间的历史版本。
gc age="30d":
    nix-collect-garbage --delete-older-than "{{ age }}"
    sudo nix-collect-garbage --delete-older-than "{{ age }}"

# 只删除指定目录中由 nix-build 生成的 result 软链接。
clean-results directory=".":
    find "{{ directory }}" -maxdepth 1 -type l -name 'result*' -lname '/nix/store/*' -print -delete

# 对 Nix store 中相同的文件进行去重。
optimise:
    sudo nix store optimise

# 查看 EasyTier 服务状态。
et-status:
    systemctl status easytier-main.service

# 查看 EasyTier 节点、延迟及丢包率。
et-peer:
    easytier-cli peer

# 查看 EasyTier 路由。
et-route:
    easytier-cli route

# 查看 EasyTier 本机节点信息。
et-node:
    easytier-cli node

# 查看 EasyTier 代理连接及传输协议。
et-proxy:
    easytier-cli proxy

# 跟踪 EasyTier 服务日志。
et-log:
    sudo journalctl -fu easytier-main.service

# 重启 EasyTier 并重新加载密钥文件。
et-restart:
    sudo systemctl restart easytier-main.service
