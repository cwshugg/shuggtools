#!/usr/bin/env bash
# Interactive tool setup: every independent change requires approval.
# Blank answers prompt again and EOF declines; failures affect the final status.
#
#   Connor Shugg


# Global settings
__shuggtool_toolsetup_nvm_version="v0.40.3"
__shuggtool_toolsetup_nvm_url="https://raw.githubusercontent.com/nvm-sh/nvm/${__shuggtool_toolsetup_nvm_version}"
__shuggtool_toolsetup_nodejs_version="24"
__shuggtool_toolsetup_ghcp_install_url="https://gh.io/copilot-install"

# AI-tooling settings
__shuggtool_toolsetup_ai_repo_urls=(
    "https://github.com/cwshugg/devbots"
    "https://github.com/cwshugg/sleuthbots"
    "https://github.com/cwshugg/botbrain"
)


# ================================= Helpers ================================== #
__shuggtool_toolsetup_print_prefix="+"

# Uniform printing function helper.
function __shuggtool_toolsetup_print_helper()
{
    local msg="$1"
    local color="$2"

    # optional argument: a prefix string
    local prefix_str="•"
    if [ $# -ge 3 ]; then
        prefix_str="$3"
    fi

    # create and print the prefix, then pad with spaces
    local prefix="${color}${prefix_str}${C_NONE} ${C_DKGRAY}${__shuggtool_toolsetup_print_prefix}${C_NONE} "
    local prefix_len=${#__shuggtool_toolsetup_print_prefix}
    prefix_len=$((prefix_len+2))
    local max_len=12

    if [ ${prefix_len} -gt ${max_len} ]; then
        max_len=$((prefix_len+1))
    fi
    printf '%b' "${prefix}"
    while [ ${prefix_len} -lt ${max_len} ]; do
        printf " "
        prefix_len=$((prefix_len+1))
    done

    # print the message
    printf '%b\n' "${msg}"
}

function __shuggtool_toolsetup_print_note()
{
    __shuggtool_toolsetup_print_helper "$1" "${C_NONE}"
}

function __shuggtool_toolsetup_print_good()
{
    __shuggtool_toolsetup_print_helper "$1" "${C_GREEN}"
}

function __shuggtool_toolsetup_print_bad()
{
    __shuggtool_toolsetup_print_helper "$1" "${C_RED}"
}

function __shuggtool_toolsetup_print_alert()
{
    __shuggtool_toolsetup_print_helper "$1" "${C_PURPLE}"
}

function __shuggtool_toolsetup_print_question()
{
    __shuggtool_toolsetup_print_helper "$1" "${C_LTRED}" "?"
}

__shuggtool_toolsetup_prompt_result=""
function __shuggtool_toolsetup_prompt()
{
    # print the question/message
    local msg="$1"
    __shuggtool_toolsetup_print_question "${msg}"

    # Read a nonblank value without losing the EOF status.
    local text=""
    __shuggtool_toolsetup_prompt_result=""
    while [ -z "${text}" ]; do
        echo -en "${C_DKGRAY}>${C_NONE} ${C_YELLOW}"
        if ! IFS= read -r text; then
            echo -en "${C_NONE}"
            return 1
        fi
        echo -en "${C_NONE}"
    done

    __shuggtool_toolsetup_prompt_result="${text}"
}

# Adapt the shared helper's 1=yes, 0=no return convention for conditionals.
function __shuggtool_toolsetup_confirm()
{
    local result=0
    __shuggtool_prompt_yesno "$1" || result=$?
    [ "${result}" -eq 1 ]
}

# Keep independent steps running while retaining any accepted step's failure.
__shuggtool_toolsetup_status=0
function __shuggtool_toolsetup_step()
{
    local question="$1"
    shift
    if __shuggtool_toolsetup_confirm "${question}"; then
        local result=0
        "$@" || result=$?
        if [ "${result}" -ne 0 ]; then
            __shuggtool_toolsetup_print_bad "Step failed with exit code ${result}." >&2
            __shuggtool_toolsetup_status=1
        fi
    else
        __shuggtool_toolsetup_print_alert "Skipped."
    fi
}

# Ask for sudo only when an approved package installation needs it.
__shuggtool_toolsetup_has_sudo=0
function __shuggtool_toolsetup_prompt_sudo()
{
    __shuggtool_toolsetup_has_sudo=0
    if __shuggtool_toolsetup_confirm "Do you have sudo permissions?"; then
        __shuggtool_toolsetup_has_sudo=1
        return 0
    fi
    return 1
}

# Download installers to an owned directory instead of piping into a shell.
# Subshell traps leave the caller's working directory and traps unchanged.
function __shuggtool_toolsetup_download_install()
(
    set -euo pipefail
    local install_url="$1"
    local install_dir
    install_dir="$(mktemp -d)" || exit 1
    trap 'rm -rf -- "${install_dir}"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP
    curl -fsSL "${install_url}" -o "${install_dir}/install.sh" || exit $?
    bash "${install_dir}/install.sh"
)


# =================================== Vim ==================================== #
__shuggtool_toolsetup_vim_theme_name="elflord" # by default, we'll use this theme

# Function that attempts to download and install a vim theme
function __shuggtool_toolsetup_vim_theme()
(
    vim_dir=~/.vim
    theme_repo_url=https://github.com/cwshugg/dwarrowdelf
    theme_repo_dir=${vim_dir}/__shuggtool_vim_theme
    theme_name=dwarrowdelf

    # make the '.vim' directory if it doesn't already exist
    if [ ! -d "${vim_dir}" ]; then
        mkdir -p "${vim_dir}" || return
        __shuggtool_toolsetup_print_note "Created ${C_YELLOW}${vim_dir}${C_NONE}."
    else
        rm -rf "${theme_repo_dir}" || return
    fi
    trap 'rm -rf -- "${theme_repo_dir}"' EXIT

    # first, we'll attempt to clone a repository containing the theme into our
    # ~/.vim directory
    git clone "${theme_repo_url}.git" "${theme_repo_dir}" > /dev/null || return

    # check for the existence of the repo. If it failed, stop trying
    if [ ! -d "${theme_repo_dir}" ]; then
        msg="Failed to clone theme from repository: ${C_YELLOW}${theme_repo_dir}${C_NONE}."
        __shuggtool_toolsetup_print_bad "${msg}"
        return 1
    fi

    # if the 'colors' subdirectory doesn't exist in ~/.vim, make it
    vim_color_dir=${vim_dir}/colors
    if [ ! -d "${vim_color_dir}" ]; then
        mkdir -p "${vim_color_dir}" || return
    fi

    # locate the '.vim' file
    color_file=$(find "${theme_repo_dir}" -name "*.vim" | grep -v "airline" | head -n 1)
    if [ -z "${color_file}" ]; then
        msg="Failed to find theme ${C_YELLOW}.vim${C_NONE} file."
        __shuggtool_toolsetup_print_bad "${msg}"
        return 1
    fi

    # copy the color file into the vim color subdirectory, and update the
    # global color variable
    theme_dst=${vim_color_dir}/${theme_name}.vim
    cp "${color_file}" "${theme_dst}" || return
    __shuggtool_toolsetup_vim_theme_name="${theme_name}"
    __shuggtool_toolsetup_print_note "Theme repository: ${C_YELLOW}${theme_repo_url}${C_NONE}."
    __shuggtool_toolsetup_print_good "Installed ${theme_name} theme at: ${C_LTBLUE}${theme_dst}${C_NONE}."

    # look for an airline vim theme
    airline_file=$(find "${theme_repo_dir}" -name "*airline*.vim" | head -n 1)
    if [ -z "${airline_file}" ] || [ ! -f "${airline_file}" ]; then
        __shuggtool_toolsetup_print_bad "Failed to find airline theme ${C_YELLOW}.vim${C_NONE} file."
    else
        # look for the existence of the vim-airline-themes directory into which
        # we can copy the file
        airline_theme_dir=$(find "${vim_dir}" -wholename "*vim-airline-themes/*/themes" | head -n 1)
        if [ -z "${airline_theme_dir}" ] || [ ! -d "${airline_theme_dir}" ]; then
            # tell the user to first install the plugins
            msg="Failed to find airline theme directory. "
            __shuggtool_toolsetup_print_bad "${msg}"
        else
            # copy the theme file into the correct location
            dst="${airline_theme_dir}/dwarrowdelf.vim"
            if ! __shuggtool_toolsetup_confirm "Install the Vim airline theme?"; then
                return 0
            fi
            cp "${airline_file}" "${dst}" || return
            __shuggtool_toolsetup_print_good "Installed ${theme_name} airline theme at ${C_LTBLUE}${dst}${C_NONE}."
        fi
    fi

)

# Helper function that specifically sets up dependencies for GitHub Copilot in
# Vim.
function __shuggtool_toolsetup_vim_copilot()
{
    # check for NodeJS install and return early
    node_bin="$(which node 2> /dev/null)"
    if [ ! -z "${node_bin}" ]; then
        __shuggtool_toolsetup_print_good "Found ${C_YELLOW}NodeJS - $(${node_bin} --version 2> /dev/null)${C_NONE}. " \
                                         "All dependencies for Copilot are met."
        return 0
    fi

    # Install NodeJS only within the independently approved dependency step.
    __shuggtool_toolsetup_print_note "Installing NodeJS..."
    if [ ! -f "${HOME}/.nvm/nvm.sh" ]; then
        if ! __shuggtool_toolsetup_confirm "Install nvm for NodeJS?"; then
            __shuggtool_toolsetup_print_alert "Skipping NodeJS; nvm is unavailable."
            return 0
        fi
        __shuggtool_toolsetup_download_install "${__shuggtool_toolsetup_nvm_url}/install.sh" || return
    fi
    \. "${HOME}/.nvm/nvm.sh" || return
    nvm install "${__shuggtool_toolsetup_nodejs_version}" || return

    # check the NodeJS version and log it
    node_bin="$(which node 2> /dev/null)"
    if [ -z "${node_bin}" ]; then
        __shuggtool_toolsetup_print_bad "Failed to install NodeJS."
        return 1
    fi

    __shuggtool_toolsetup_print_good "Successfully installed ${C_YELLOW}NodeJS $(${node_bin} --version 2> /dev/null)${C_NONE}."
    return 0
}

# Helper function used to load any plugins I've created or use.
function __shuggtool_toolsetup_vim_plugins()
(
    # set up the source and destination for plugin files
    vim_plugin_src=${sthome}/vim/shuggtools
    vim_plugin_dst=~/.vim/shuggtools
    if [ ! -d "${vim_plugin_dst}" ]; then
        mkdir -p "${vim_plugin_dst}" || return
    fi
    rm -rf "${vim_plugin_dst:?}"/* "${vim_plugin_dst}/.git" || return

    # if the Vundle-based directory exists, delete it
    vundle_plugin_dir=~/.vim/bundle/shuggtools
    if [ -d "${vundle_plugin_dir}" ]; then
        rm -rf "${vundle_plugin_dir}" || return
    fi

    # copy all plugin files to the destination
    __shuggtool_toolsetup_print_note "Installing my local plugins..."
    cp -r "${vim_plugin_src}"/* "${vim_plugin_dst}/" || return

    # initialize an empty git repository in this destination directory, and
    # make a single commit. This is required by Vundle; when you point it at a
    # file-local directory containing a plugin, it expects a git repository to
    # be initialized for it
    (
        cd "${vim_plugin_dst}" || exit 1
        git init -q &&
        git add . &&
        git commit -m "LOCAL PLUGIN INSTALL"
    ) > /dev/null || return

    # print out the result
    pcount=0
    for f in "${vim_plugin_dst}"/plugin/*.vim; do
        fname="$(basename "${f}")"
        __shuggtool_toolsetup_print_good "${STAB_TREE2}installed ${C_GREEN}${fname}${C_NONE}."
        pcount=$((pcount+1))
    done
    __shuggtool_toolsetup_print_good "${STAB_TREE1}installed ${pcount} plugin(s) from ${C_LTBLUE}${vim_plugin_src}${C_NONE}."
)

# Helper function that installs vundle, a vim plugin manager.
function __shuggtool_toolsetup_vim_vundle()
{
    vundle_url="https://github.com/VundleVim/Vundle.vim"
    vundle_dst=~/.vim/bundle
    vundle_name=Vundle.vim

    # make the directory if it doesn't exist
    if [ ! -d "${vundle_dst}" ]; then
        mkdir -p "${vundle_dst}" || return
    fi

    # clone the git repo into the correct directory (delete and re-clone if
    # necessary)
    vundle_dir=${vundle_dst}/${vundle_name}
    if [ -d "${vundle_dir}" ]; then
        rm -rf "${vundle_dir}" || return
    fi
    git clone "${vundle_url}" "${vundle_dir}" > /dev/null || return

    # check that the directory has been filled up with files from vundle
    if [ ! -z "$(ls "${vundle_dir}")" ]; then
        __shuggtool_toolsetup_print_good "Installed vundle to ${C_LTBLUE}${vundle_dir}${C_NONE}."
    else
        __shuggtool_toolsetup_print_bad "Failed to install vundle."
        return 1
    fi
}

# Install the Vim configuration independently of plugin and dependency setup.
function __shuggtool_toolsetup_vim_config()
{
    local vimrc_location="${HOME}/.vimrc"
    local vimrc_source="${sthome}/vim/vimrc.vim"

    # copy the vimrc file to the correct location
    if [ ! -f "${vimrc_source}" ]; then
        __shuggtool_toolsetup_print_bad "Failed to find source vimrc at ${C_LTBLUE}${vimrc_source}${C_NONE}"
        return 1
    fi
    cp "${vimrc_source}" "${vimrc_location}" || return
    __shuggtool_toolsetup_print_good "Installed .vimrc to ${C_LTBLUE}${vimrc_location}${C_NONE}."
}

# Launch Vim only when its plugin installation is approved.
function __shuggtool_toolsetup_vim_plugin_install()
{
    vim -c "PluginInstall" -c "qa!" || return
    __shuggtool_toolsetup_print_note "Launched vim and executed ${C_YELLOW}:PluginInstall${C_NONE}."
}


# =================================== Tmux =================================== #
# Install the tmux plugin manager.
#
# https://github.com/tmux-plugins/tpm
function __shuggtool_toolsetup_tmux_plugin_manager()
{
    tpm_repo_url="https://github.com/tmux-plugins/tpm"
    tpm_dst="${HOME}/.tmux/plugins/tpm"

    # create the destination directory. If it already exists, AND the directory
    # isn't empty, return early
    if [ -d "${tpm_dst}" ] && [ ! -z "$(ls -A "${tpm_dst}")" ]; then
        __shuggtool_toolsetup_print_note "Tmux plugin manager is already installed."
        return 0
    else
        # otherwise, create the directory
        mkdir -p "${tpm_dst}" || return
    fi

    # clone the repository into the destination
    git clone "${tpm_repo_url}" "${tpm_dst}" > /dev/null 2> /dev/null
    git_result=$?

    # check the result; did it clone successfully?
    if [ ${git_result} -ne 0 ] || [ -z "$(ls -A "${tpm_dst}")" ]; then
        __shuggtool_toolsetup_print_bad "Failed to clone tmux plugin manager into ${C_LTBLUE}${tpm_dst}${C_NONE}."
        return 2
    fi

    __shuggtool_toolsetup_print_good "Installed tmux plugin manager."
    return 0
}

# Installs my tmux config file.
function __shuggtool_toolsetup_tmux()
{
    config_src=${sthome}/tmux/tmux.conf
    config_dst=~/.tmux.conf

    # check for tmux install
    tmux_bin="$(which tmux 2> /dev/null)"
    if [ -z "${tmux_bin}" ]; then
        __shuggtool_toolsetup_print_bad "Couldn't find tmux. Is it installed?"
        __shuggtool_toolsetup_print_alert "Make sure it's installed to at least version 3.0."
    else
        __shuggtool_toolsetup_print_note "Found ${C_YELLOW}$(${tmux_bin} -V)${C_NONE}."
    fi

    # install tmux config
    cp "${config_src}" "${config_dst}" || return
    __shuggtool_toolsetup_print_good "Installed config file at ${C_LTBLUE}${config_dst}${C_NONE}."

}


# =================================== GDB ==================================== #
# Helper function used to load any plugins I've created or use.
function __shuggtool_toolsetup_gdb()
{
    # in the shuggtools home directory there's a 'gdb/' directory containing
    # my .gdbinit file. We'll locate it and copy it over.
    gdbinit_src=${sthome}/gdb/.gdbinit
    gdbinit_dest=~/.gdbinit

    cp "${gdbinit_src}" "${gdbinit_dest}" || return
    __shuggtool_toolsetup_print_good "Installed GDB init file to ${C_LTBLUE}${gdbinit_dest}${C_NONE}."
}


# ============================ Bat (Colored Cat) ============================= #
# Forks and installs the 'bat' utility to replace the standard 'cat'.
function __shuggtool_toolsetup_cat()
{
    repo_url="https://github.com/sharkdp/bat"

    # look for 'bat' or 'batcat'
    binary="$(which bat 2> /dev/null)"
    binary2="$(which batcat 2> /dev/null)"
    if [ ! -z "${binary}" ] || [ ! -z "${binary2}" ]; then
        __shuggtool_toolsetup_print_good "Already installed. Try running ${C_YELLOW}bat${C_NONE} or ${C_YELLOW}batcat${C_NONE}."
        return
    fi

    # determine if we have user permissions
    if __shuggtool_toolsetup_prompt_sudo; then
        __shuggtool_toolsetup_print_note "Installing ${C_YELLOW}bat${C_NONE} via apt-get."
        sudo apt install bat
        return
    fi

    # if we don't have sudo permissions, tell the user how to install it
    __shuggtool_toolsetup_print_bad "Since you don't have ${C_RED}sudo${C_NONE} permissions," \
            "you'll need to install ${C_YELLOW}bat${C_NONE} manually."
    __shuggtool_toolsetup_print_bad "Head to ${C_LTBLUE}${repo_url}${C_NONE} and download a release or build it from source."
}


# =================================== Git ==================================== #
# Installs my git config settings.
function __shuggtool_toolsetup_git()
{
    local git_config_src="${sthome}/git/.gitconfig"
    local git_config_dsts=("${HOME}/.gitconfig")

    # are we on WSL? If that's the case, we also want to adjust the
    # `.gitconfig` that lives on the Windows filesystem
    local is_wsl=0
    local windows_username=""
    if [ ! -z "$(__shuggtool_wsl_detect)" ]; then
        is_wsl=1
        windows_username="$(__shuggtool_wsl_get_windows_username)"
        git_config_dsts+=("/mnt/c/Users/${windows_username}/.gitconfig")
    fi

    local git_config_dst git_config_src_real path_is_windows
    local windows_dst_name windows_dst_path git_config_name git_config_email
    local result=0
    # Configure each destination and its identity independently.
    for git_config_dst in "${git_config_dsts[@]}"; do
        if ! __shuggtool_toolsetup_confirm "Set up Git includes in ${git_config_dst}?"; then
            __shuggtool_toolsetup_print_alert "Skipping Git includes."
        else
            if [ ! -f "${git_config_src}" ]; then
                __shuggtool_toolsetup_print_bad "Failed to find source ${git_config_src}." >&2
                result=1
                continue
            fi
            if ! git_config_src_real="$(realpath "${git_config_src}")"; then
                result=1
                continue
            fi
            # Windows Git needs a Windows-local copy of the included file.
            if [ "${is_wsl}" -ne 0 ]; then
                path_is_windows=0
                __shuggtool_wsl_path_is_windows "${git_config_dst}" || path_is_windows=$?
                if [ "${path_is_windows}" -ne 0 ]; then
                    windows_dst_name=".gitconfig.$(whoami 2> /dev/null)"
                    windows_dst_path="/mnt/c/Users/${windows_username}/${windows_dst_name}"
                    if ! cp "${git_config_src}" "${windows_dst_path}"; then
                        result=1
                        continue
                    fi
                    git_config_src_real="C:/Users/${windows_username}/${windows_dst_name}"
                fi
            fi

            # Append an include without replacing the user's existing settings.
            if ! grep -q "\[include\]" "${git_config_dst}" 2> /dev/null ||
               ! grep -q "path[[:space:]]*=[[:space:]]*${git_config_src_real}[[:space:]]*" "${git_config_dst}" 2> /dev/null; then
                if ! printf '[include]\n    path = %s\n' "${git_config_src_real}" >> "${git_config_dst}"; then
                    result=1
                    continue
                fi
                __shuggtool_toolsetup_print_good "Added Git include to ${C_LTBLUE}${git_config_dst}${C_NONE}."
            fi
        fi

        # Identity setup is optional even when the include step was declined.
        if grep -q "\[user\]" "${git_config_dst}" 2> /dev/null; then
            continue
        fi
        if ! __shuggtool_toolsetup_confirm "Set up Git username and email in ${git_config_dst}?"; then
            continue
        fi

        # Do not write a partial identity if input ends during either question.
        if ! __shuggtool_toolsetup_prompt "What username would you like to use for your git config?"; then
            continue
        fi
        git_config_name="${__shuggtool_toolsetup_prompt_result}"
        if ! __shuggtool_toolsetup_prompt "What email would you like to use for your git config?"; then
            continue
        fi
        git_config_email="${__shuggtool_toolsetup_prompt_result}"
        if ! printf '[user]\n    name = "%s"\n    email = "%s"\n' \
                "${git_config_name}" "${git_config_email}" >> "${git_config_dst}"; then
            result=1
        fi
    done

    return "${result}"
}


# ================================= Wezterm ================================== #
# Installs my wezterm configurations.
function __shuggtool_toolsetup_wezterm()
{
    wez_config_src=${sthome}/wezterm/wezterm.lua
    wez_config_dst=~/.wezterm.lua

    # if wezterm isn't installed, skip this
    wez_bin="$(which wezterm 2> /dev/null)"
    if [ -z "${wez_bin}" ]; then
        __shuggtool_toolsetup_print_note "Wezterm doesn't appear to be installed. Skipping configuration."
        return
    fi

    # copy config file into the correct spot
    if [ ! -f "${wez_config_src}" ]; then
        __shuggtool_toolsetup_print_bad "Failed to find source ${C_LTBLUE}$(basename ${wez_config_src})${C_NONE}."
        return 1
    else
        cp "${wez_config_src}" "${wez_config_dst}" || return
        __shuggtool_toolsetup_print_good "Installed config to ${C_LTBLUE}${wez_config_dst}${C_NONE}."
    fi
}


# ============================== GitHub Copilot ============================== #
# Helper function that specifically sets up dependencies for the GitHub Copilot
# CLI.
function __shuggtool_toolsetup_ghcp_cli()
{
    # Download and run only after the main step's approval.
    __shuggtool_toolsetup_print_note "Installing GitHub Copilot CLI..."
    __shuggtool_toolsetup_download_install "${__shuggtool_toolsetup_ghcp_install_url}" || return

    # check the copilot version and log it
    ghcp_bin="$(which copilot 2> /dev/null)"
    if [ -z "${ghcp_bin}" ]; then
        msg="Could not find GitHub Copilot CLI after installation."
        msg="${msg} You may need to add it to your PATH, source your .bashrc file, or open a new terminal."
        __shuggtool_toolsetup_print_bad "${msg}"
        return 1
    fi
    __shuggtool_toolsetup_print_good "Successfully installed ${C_YELLOW}GitHub Copilot CLI${C_NONE}."

    return 0
}


# ================================ AI Tooling ================================ #
# Install one standalone repository in an owned temporary clone.
# Subshell-scoped cleanup also runs on clone/installer failure and signals.
function __shuggtool_toolsetup_ai()
(
    set -euo pipefail
    local repo_url="$1"
    local clone_root result=0
    clone_root="$(mktemp -d)" || exit 1
    trap 'rm -rf -- "${clone_root}"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP

    __shuggtool_toolsetup_print_note "Cloning ${repo_url}..."
    git clone "${repo_url}" "${clone_root}/repo" || result=$?
    if [ "${result}" -ne 0 ]; then
        __shuggtool_toolsetup_print_bad "Failed to clone ${repo_url} (exit code ${result})." >&2
        exit "${result}"
    fi

    cd "${clone_root}/repo" || exit 1
    if [ ! -f install.py ]; then
        __shuggtool_toolsetup_print_bad "Missing install.py in ${repo_url}." >&2
        exit 1
    fi
    python3 install.py || result=$?
    if [ "${result}" -ne 0 ]; then
        __shuggtool_toolsetup_print_bad "${repo_url} installer failed with exit code ${result}." >&2
        exit "${result}"
    fi
    __shuggtool_toolsetup_print_good "Successfully installed ${repo_url}."
)


# ================================== Ragtag ================================== #
# Clones and installs the ragtag CLI tool.
__shuggtool_toolsetup_ragtag_repo_url="https://github.com/cwshugg/ragtag.git"
__shuggtool_toolsetup_ragtag_clone_dir="${HOME}/.ragtag-repo"

function __shuggtool_toolsetup_ragtag()
{
    local clone_dir="${__shuggtool_toolsetup_ragtag_clone_dir}"
    local repo_url="${__shuggtool_toolsetup_ragtag_repo_url}"

    # check if Rust/cargo is available (required to build)
    local cargo_bin
    cargo_bin="$(which cargo 2> /dev/null)"
    if [ -z "${cargo_bin}" ]; then
        __shuggtool_toolsetup_print_bad "Rust/cargo is not installed. Please install Rust first: ${C_LTBLUE}https://rustup.rs${C_NONE}"
        return 1
    fi

    # clean up any previous clone
    if [ -d "${clone_dir}" ]; then
        rm -rf "${clone_dir}"
    fi

    # clone the repo into a temporary directory
    __shuggtool_toolsetup_print_note "Cloning ragtag from ${C_LTBLUE}${repo_url}${C_NONE}..."
    mkdir -p "$(dirname "${clone_dir}")"
    git clone "${repo_url}" "${clone_dir}" > /dev/null 2> /dev/null
    if [ ! -d "${clone_dir}" ]; then
        __shuggtool_toolsetup_print_bad "Failed to clone ragtag repository."
        return 1
    fi

    # install the CLI tool via cargo install
    if [ ! -f "${clone_dir}/Cargo.toml" ]; then
        __shuggtool_toolsetup_print_bad "Could not find ${C_LTBLUE}Cargo.toml${C_NONE} in ${C_LTBLUE}${clone_dir}${C_NONE}."
        rm -rf "${clone_dir}"
        return 1
    fi

    __shuggtool_toolsetup_print_note "Installing ragtag CLI via ${C_YELLOW}cargo install${C_NONE}..."
    if ! cargo install --path "${clone_dir}" --quiet 2> /dev/null; then
        __shuggtool_toolsetup_print_bad "Failed to install ragtag CLI."
        rm -rf "${clone_dir}"
        return 1
    fi

    # clean up the temporary clone
    rm -rf "${clone_dir}"

    __shuggtool_toolsetup_print_good "Installed ragtag CLI via ${C_YELLOW}cargo install${C_NONE}."
    return 0
}


# =================================== Main =================================== #
function __shuggtool_toolsetup()
{
    # This file is sourced by shuggtools; do not change the caller's shell flags.
    __shuggtool_toolsetup_status=0
    echo "Welcome to the tool setup script."

    __shuggtool_toolsetup_print_prefix="git"
    if ! __shuggtool_toolsetup_git; then
        __shuggtool_toolsetup_print_bad "Git config setup failed." >&2
        __shuggtool_toolsetup_status=1
    fi
    echo ""

    __shuggtool_toolsetup_print_prefix="vim"
    __shuggtool_toolsetup_step "Install the Vim configuration (.vimrc)?" __shuggtool_toolsetup_vim_config
    __shuggtool_toolsetup_step "Install local Vim plugins?" __shuggtool_toolsetup_vim_plugins
    __shuggtool_toolsetup_step "Install the Vundle Vim plugin manager?" __shuggtool_toolsetup_vim_vundle
    __shuggtool_toolsetup_step "Install NodeJS dependencies for Vim Copilot?" __shuggtool_toolsetup_vim_copilot
    __shuggtool_toolsetup_step "Run Vim :PluginInstall?" __shuggtool_toolsetup_vim_plugin_install
    __shuggtool_toolsetup_step "Install the Vim theme?" __shuggtool_toolsetup_vim_theme
    echo ""

    __shuggtool_toolsetup_print_prefix="tmux"
    __shuggtool_toolsetup_step "Install the tmux configuration?" __shuggtool_toolsetup_tmux
    __shuggtool_toolsetup_step "Install the tmux plugin manager?" __shuggtool_toolsetup_tmux_plugin_manager
    echo ""

    __shuggtool_toolsetup_print_prefix="gdb"
    __shuggtool_toolsetup_step "Install the GDB configuration?" __shuggtool_toolsetup_gdb
    echo ""

    __shuggtool_toolsetup_print_prefix="cat"
    __shuggtool_toolsetup_step "Install bat (colored cat)?" __shuggtool_toolsetup_cat
    echo ""

    __shuggtool_toolsetup_print_prefix="wezterm"
    __shuggtool_toolsetup_step "Install the WezTerm configuration?" __shuggtool_toolsetup_wezterm
    echo ""

    __shuggtool_toolsetup_print_prefix="ghcp-cli"
    __shuggtool_toolsetup_step "Install GitHub Copilot CLI?" __shuggtool_toolsetup_ghcp_cli
    echo ""

    local repo_url repo_name
    for repo_url in "${__shuggtool_toolsetup_ai_repo_urls[@]}"; do
        repo_name="${repo_url##*/}"
        __shuggtool_toolsetup_print_prefix="${repo_name}"
        __shuggtool_toolsetup_step "Install ${repo_name} from ${repo_url}?" __shuggtool_toolsetup_ai "${repo_url}"
    done
    echo ""

    __shuggtool_toolsetup_print_prefix="ragtag"
    __shuggtool_toolsetup_step "Install the ragtag CLI?" __shuggtool_toolsetup_ragtag
    echo ""

    if [ "${__shuggtool_toolsetup_status}" -ne 0 ]; then
        __shuggtool_toolsetup_print_bad "Setup finished with failed steps." >&2
    else
        echo "Setup complete. Source your bashrc file if needed."
    fi
    return "${__shuggtool_toolsetup_status}"
}

__shuggtool_toolsetup "$@"

