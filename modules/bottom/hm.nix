{ pkgs, ... }:
{
  programs.bottom = {
    enable = true;
    package = pkgs.unstable.bottom;
    settings = {
      flags = {
        color = "gruvbox";
        mem_as_value = true;
        enable_gpu_memory = true;
        network_use_bytes = true;
        enable_cache_memory = true;
        get_threads = true;
      };
    };
  };
}
