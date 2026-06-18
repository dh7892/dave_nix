{ pkgs }:

pkgs.vimUtils.buildVimPlugin {
  pname = "venv-select";
  version = "2025-06-16";
  src = pkgs.fetchFromGitHub {
    owner = "linux-cultist";
    repo = "venv-selector.nvim";
    rev = "cc4bb3975de8835291f9bb45889e96c6b2795fc4";
    sha256 = "sha256-+GRJuvsO4nf+RczyDOojfUc+nfsM9JIENUv43fEZPYU=";
  };
}
