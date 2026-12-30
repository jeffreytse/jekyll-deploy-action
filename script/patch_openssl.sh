#!/bin/bash

# OpenSSL 3.6 broke Ruby's OpenSSL bindings, see: https://github.com/ruby/openssl/issues/949
# By using the openssl gem, we can pick up the fixes without needing to upgrade Ruby.

# Find the Gemfile directory by emulating `bundle init` behavior.
# Resolve to an absolute path first: `dirname .` returns `.` forever.
find_gemfile_dir() {
  local dir
  dir="$(cd "${JEKYLL_SRC}" && pwd -P)" || return 1
  while [[ "${dir}" != "/" ]] && [[ ! -f "${dir}/Gemfile" ]]; do
    dir="$(dirname "${dir}")"
  done
  [[ -f "${dir}/Gemfile" ]] && echo "${dir}"
}

GEMFILE_DIR="$(find_gemfile_dir)"
OPENSSL_PATCHED=false

pre_patch_openssl() {
  [[ -n "${GEMFILE_DIR}" ]] || return 0

  # Skip if the Gemfile already declares the openssl gem
  if grep -Eq "^[[:space:]]*gem[[:space:]]+['\"]openssl['\"]" "${GEMFILE_DIR}/Gemfile"; then
    echo "Gemfile already declares the openssl gem, skip patching"
    return 0
  fi

  echo "Adding openssl gem to Gemfile to fix compatibility with OpenSSL 3.6+"
  cp "${GEMFILE_DIR}/Gemfile" "${GEMFILE_DIR}/Gemfile.jda-bak"
  if [[ -f "${GEMFILE_DIR}/Gemfile.lock" ]]; then
    cp "${GEMFILE_DIR}/Gemfile.lock" "${GEMFILE_DIR}/Gemfile.lock.jda-bak"
  else
    # Marker: no lockfile existed, so drop the one bundler creates
    : > "${GEMFILE_DIR}/Gemfile.lock.jda-none"
  fi
  printf "\ngem 'openssl', '~> 3.3'\n" >> "${GEMFILE_DIR}/Gemfile"
  OPENSSL_PATCHED=true
}

post_patch_openssl() {
  ${OPENSSL_PATCHED} || return 0

  echo "Restoring original Gemfile"
  mv -f "${GEMFILE_DIR}/Gemfile.jda-bak" "${GEMFILE_DIR}/Gemfile"
  if [[ -f "${GEMFILE_DIR}/Gemfile.lock.jda-bak" ]]; then
    mv -f "${GEMFILE_DIR}/Gemfile.lock.jda-bak" "${GEMFILE_DIR}/Gemfile.lock"
  elif [[ -f "${GEMFILE_DIR}/Gemfile.lock.jda-none" ]]; then
    rm -f "${GEMFILE_DIR}/Gemfile.lock" "${GEMFILE_DIR}/Gemfile.lock.jda-none"
  fi
  OPENSSL_PATCHED=false
}
