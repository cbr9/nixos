{ pkgs, ... }:
{
  programs.bottom = {
    enable = true;
    package = pkgs.bottom;
    settings = {
      flags = {
        color = "gruvbox";
        mem_as_value = true;
        enable_gpu_memory = true;
        network.use_bytes = true;
        memory.cache_memory = true;
        get_threads = true;
      };
    };
  };
}
