#!/usr/bin/env bash

set -Eeuo pipefail

readonly script_name="${0##*/}"
readonly default_host="${NIXOS_HOST:-$(uname -n)}"
readonly default_target="${NIXOS_CONFIG_DIR:-$HOME/.nixos}"

repo_url=""
host="$default_host"
target="$default_target"
branch=""
install_user="${USER:-$(id -un)}"
git_name="${GIT_AUTHOR_NAME:-}"
git_email="${GIT_AUTHOR_EMAIL:-}"
update_user=false
update_git_name=false
update_git_email=false
hardware_config=""
assume_yes=false
update_checkout=false
check_only=false

usage() {
  cat <<EOF
用法：
  $script_name --repo <Git 仓库地址> [选项]
  $script_name [选项]  # 已在仓库中执行时可省略 --repo

选项：
  --repo <URL>       Git 仓库地址
  --host <名称>      要安装的 NixOS host，默认：$default_host
  --branch <名称>    克隆指定分支
  --target <路径>    配置安装目录，默认：$default_target
  --user <用户名>    写入 host 的主用户，默认：$install_user
  --git-name <名称>  写入 Git 提交者名称；默认读取 Git 全局配置
  --git-email <邮箱> 写入 Git 提交者邮箱；默认读取 Git 全局配置
  --hardware-config <路径> 使用指定的本机硬件配置；已有 host 硬件配置默认保留
  --update           对已存在的 Git 仓库执行 git pull --ff-only
  --check-only       只克隆/更新并检查配置，不修改 /etc/nixos，不切换系统
  -y, --yes          不询问确认，直接执行
  -h, --help         显示帮助

已有 installer.nix 时保留本机配置，仅更新显式指定的用户和 Git 字段。

示例：
  $script_name --repo https://github.com/Kycer/MyNixos.git
  $script_name --repo git@github.com:Kycer/MyNixos.git --host cloudbox --yes
EOF
}

die() {
  printf '错误：%s\n' "$*" >&2
  exit 1
}

info() {
  printf '==> %s\n' "$*"
}

confirm() {
  local reply

  if "$assume_yes"; then
    return 0
  fi

  read -r -p "$1 [y/N] " reply
  [[ "$reply" == "y" || "$reply" == "Y" ]]
}

while (($# > 0)); do
  case "$1" in
    --repo)
      (($# >= 2)) || die "--repo 缺少参数"
      repo_url="$2"
      shift 2
      ;;
    --host)
      (($# >= 2)) || die "--host 缺少参数"
      host="$2"
      shift 2
      ;;
    --branch)
      (($# >= 2)) || die "--branch 缺少参数"
      branch="$2"
      shift 2
      ;;
    --target)
      (($# >= 2)) || die "--target 缺少参数"
      target="$2"
      shift 2
      ;;
    --user)
      (($# >= 2)) || die "--user 缺少参数"
      install_user="$2"
      update_user=true
      shift 2
      ;;
    --git-name)
      (($# >= 2)) || die "--git-name 缺少参数"
      git_name="$2"
      update_git_name=true
      shift 2
      ;;
    --git-email)
      (($# >= 2)) || die "--git-email 缺少参数"
      git_email="$2"
      update_git_email=true
      shift 2
      ;;
    --hardware-config)
      (($# >= 2)) || die "--hardware-config 缺少参数"
      [[ -n "$2" ]] || die "--hardware-config 路径不能为空"
      hardware_config="$2"
      shift 2
      ;;
    --update)
      update_checkout=true
      shift
      ;;
    --check-only)
      check_only=true
      shift
      ;;
    -y | --yes)
      assume_yes=true
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      die "未知参数：$1"
      ;;
  esac
done

[[ "$EUID" -ne 0 ]] || die "请使用普通用户运行脚本；需要权限时脚本会调用 sudo"
[[ "$install_user" =~ ^[a-z_][a-z0-9_-]*$ ]] || die "用户名格式无效：$install_user"
[[ "$host" =~ ^[a-zA-Z0-9_-]+$ ]] || die "host 名称格式无效：$host"

target="${target/#\~/$HOME}"
[[ "$target" == /* ]] || die "--target 必须是绝对路径"

for command_name in nix sudo; do
  command -v "$command_name" >/dev/null || die "找不到命令：$command_name"
done

export NIX_CONFIG=$'experimental-features = nix-command flakes\n'"${NIX_CONFIG:-}"

if command -v git >/dev/null; then
  git_command=(git)
else
  info "系统未安装 Git，将通过 nix shell 临时使用 Git"
  git_command=(nix shell nixpkgs#git --command git)
fi

run_git() {
  "${git_command[@]}" "$@"
}

if ! "$update_git_name" && [[ -z "$git_name" ]]; then
  git_name="$(run_git config --global --get user.name 2>/dev/null || true)"
fi
if ! "$update_git_email" && [[ -z "$git_email" ]]; then
  git_email="$(run_git config --global --get user.email 2>/dev/null || true)"
fi

nix_string() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  value="${value//\$\{/\\\$\{}"
  value="${value//$'\n'/\\n}"
  value="${value//$'\r'/\\r}"
  value="${value//$'\t'/\\t}"
  printf '"%s"' "$value"
}

nix_optional_string() {
  if [[ -n "$1" ]]; then
    nix_string "$1"
  else
    printf 'null'
  fi
}

script_dir=""
script_source="${BASH_SOURCE[0]-}"
if [[ -n "$script_source" ]]; then
  script_dir="$(cd -- "$(dirname -- "$script_source")" && pwd)"
fi

if [[ ! -e "$target" ]]; then
  if [[ -z "$repo_url" && -n "$script_dir" && -d "$script_dir/.git" ]]; then
    repo_url="$(run_git -C "$script_dir" remote get-url origin 2>/dev/null || true)"
  fi

  [[ -n "$repo_url" ]] || die "目标目录不存在，请通过 --repo 指定 Git 仓库"

  clone_args=(clone --recurse-submodules)
  if [[ -n "$branch" ]]; then
    clone_args+=(--branch "$branch")
  fi
  clone_args+=(-- "$repo_url" "$target")

  info "克隆配置到 $target"
  run_git "${clone_args[@]}"
elif [[ ! -d "$target/.git" ]]; then
  die "目标已存在但不是 Git 仓库：$target"
elif "$update_checkout"; then
  hardware_before_update="$target/hosts/$host/hardware-configuration.nix"
  hardware_update_backup=""
  if [[ -f "$hardware_before_update" ]]; then
    hardware_update_backup="$(mktemp)"
    cp -- "$hardware_before_update" "$hardware_update_backup"
  fi

  restore_hardware_after_update() {
    if [[ -n "$hardware_update_backup" ]]; then
      if [[ ! -e "$hardware_before_update" ]]; then
        cp -- "$hardware_update_backup" "$hardware_before_update" || {
          info "硬件配置备份保留在：$hardware_update_backup"
          return 1
        }
      fi
      rm -- "$hardware_update_backup"
      hardware_update_backup=""
    fi
  }

  trap restore_hardware_after_update EXIT
  info "更新现有配置"
  run_git -C "$target" pull --ff-only
  restore_hardware_after_update
  trap - EXIT
else
  info "使用现有配置：$target"
fi

info "初始化并同步 Git submodule"
run_git -C "$target" submodule sync --recursive
run_git -C "$target" submodule update --init --recursive

host_file="$target/hosts/$host/default.nix"
[[ -f "$host_file" ]] || die "找不到 host 配置：$host_file"

# Capture the machine's hardware before replacing /etc/nixos with the checkout.
hardware_module="$target/hosts/$host/hardware-configuration.nix"
if [[ -z "$hardware_config" && -f "$hardware_module" ]]; then
  [[ -s "$hardware_module" ]] || die "本机硬件配置为空：$hardware_module"
  info "保留现有本机硬件配置：$hardware_module"
else
  if [[ -n "$hardware_config" ]]; then
    hardware_config="${hardware_config/#\~/$HOME}"
    [[ -r "$hardware_config" && -s "$hardware_config" ]] ||
      die "指定的硬件配置不存在、不可读或为空：$hardware_config"
  elif [[ -r /etc/nixos/hardware-configuration.nix && -s /etc/nixos/hardware-configuration.nix ]]; then
    hardware_config=/etc/nixos/hardware-configuration.nix
  else
    command -v nixos-generate-config >/dev/null ||
      die "找不到本机硬件配置或 nixos-generate-config；请通过 --hardware-config 指定配置"
  fi

  hardware_module_tmp="$(mktemp "$target/hosts/$host/.hardware-configuration.nix.XXXXXX")"
  trap 'rm -f -- "$hardware_module_tmp"' EXIT
  if [[ -n "$hardware_config" ]]; then
    info "复制本机硬件配置：$hardware_config"
    cp -- "$hardware_config" "$hardware_module_tmp"
  else
    info "生成当前已安装系统的硬件配置"
    # The installer user owns the temporary file. Only hardware detection needs root.
    # shellcheck disable=SC2024
    sudo nixos-generate-config --show-hardware-config >"$hardware_module_tmp"
  fi
  [[ -s "$hardware_module_tmp" ]] || die "生成的硬件配置为空"
  mv -- "$hardware_module_tmp" "$hardware_module"
  trap - EXIT
fi

installer_module="$target/hosts/$host/installer.nix"
if [[ ! -e "$installer_module" ]] || "$update_user" || "$update_git_name" || "$update_git_email"; then
  installer_module_tmp="$(mktemp "$target/hosts/$host/.installer.nix.XXXXXX")"
  trap 'rm -f -- "$installer_module_tmp"' EXIT

  if [[ ! -e "$installer_module" ]]; then
    info "为 $host 创建本机配置：$install_user"
    cat >"$installer_module_tmp" <<EOF
{
  my.user = {
    name = $(nix_string "$install_user");
    git = {
      name = $(nix_optional_string "$git_name");
      email = $(nix_optional_string "$git_email");
    };
  };

  # 可选。取消注释并填写全部组网参数，密钥文件内容为 ET_NETWORK_SECRET=...
  # my.features.easytier = {
  #   ipv4 = "10.10.0.2/24";
  #   network_name = "my-network";
  #   network_secret_file = "/etc/easytier/secret";
  #   peers = [ "udp://example.com:11010" ];
  # };
}
EOF
  else
    # Match only the identity block generated by this installer (including
    # older versions). Never regenerate the rest of a machine-local module.
    info "仅更新指定的本机用户或 Git 身份字段"
    new_user="" new_name="" new_email=""
    "$update_user" && new_user=$(nix_string "$install_user")
    "$update_git_name" && new_name=$(nix_optional_string "$git_name")
    "$update_git_email" && new_email=$(nix_optional_string "$git_email")
    new_user="$new_user" new_name="$new_name" new_email="$new_email" \
    awk '
      /^  my[.]user = \{$/ { user = 1 }
      /^  };$/ { user = 0 }
      user && /^    git = \{$/ { git = 1 }
      /^    };$/ { git = 0 }
      user && /^    name = "[a-z_][a-z0-9_-]*";$/ && ENVIRON["new_user"] {
        $0 = "    name = " ENVIRON["new_user"] ";"
        users++
      }
      user && git && /^      name = ("([^"\\]|\\.)*"|null);$/ && ENVIRON["new_name"] {
        $0 = "      name = " ENVIRON["new_name"] ";"
        names++
      }
      user && git && /^      email = ("([^"\\]|\\.)*"|null);$/ && ENVIRON["new_email"] {
        $0 = "      email = " ENVIRON["new_email"] ";"
        emails++
      }
      { print }
      END {
        if ((ENVIRON["new_user"] && users != 1) ||
            (ENVIRON["new_name"] && names != 1) ||
            (ENVIRON["new_email"] && emails != 1)) exit 1
      }
    ' "$installer_module" >"$installer_module_tmp" ||
      die "无法安全更新自定义身份配置，请在 $installer_module 中修改，原文件已保留"
  fi

  mv -- "$installer_module_tmp" "$installer_module"
  trap - EXIT
else
  info "保留已有本机配置：$installer_module"
fi

export NIXOS_HOST="$host"
export NIXOS_FLAKE="$target"

run_just() {
  nix shell nixpkgs#just --command \
    just --justfile "$target/justfile" "$@"
}

info "检查 flake"
run_just check

if "$check_only"; then
  info "检查完成；未修改 /etc/nixos，也未切换系统"
  exit 0
fi

confirm "将备份现有 /etc/nixos、建立软链接并切换到 $host，是否继续？" ||
  die "用户取消"

sudo -v

resolved_etc_nixos="$(readlink -f /etc/nixos 2>/dev/null || true)"
resolved_target="$(readlink -f "$target")"

if [[ "$resolved_etc_nixos" != "$resolved_target" ]]; then
  if sudo test -e /etc/nixos || sudo test -L /etc/nixos; then
    backup_path="/etc/nixos.before-flake.$(date +%Y%m%d-%H%M%S)"
    info "备份 /etc/nixos 到 $backup_path"
    sudo mv -- /etc/nixos "$backup_path"
  fi

  info "建立 /etc/nixos -> $target"
  sudo ln -s -- "$target" /etc/nixos
else
  info "/etc/nixos 已指向 $target"
fi

info "构建并切换 NixOS"
run_just switch

printf '\n安装完成。\n'
printf '重新登录后，可以使用：\n'
printf '  j switch\n'
printf '  just -g switch\n'
